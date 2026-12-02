/// Connection policy only. Platform VPN engines must implement TunnelAdapter.
enum Protocol { vlessXhttp, vlessReality, amneziaWg }

class Endpoint {
  const Endpoint({required this.id, required this.protocol, required this.region});
  final String id;
  final Protocol protocol;
  final String region;
}

abstract interface class TunnelAdapter {
  /// Must establish a real tunnel, then verify reachability THROUGH that tunnel.
  Future<bool> connectAndVerify(Endpoint endpoint);
  Future<void> disconnect();
}

class FailoverController {
  FailoverController(this.adapter, {this.timeout = const Duration(seconds: 8)});
  final TunnelAdapter adapter;
  final Duration timeout;
  static const priority = [
    Protocol.vlessXhttp,
    Protocol.vlessReality,
    Protocol.amneziaWg,
  ];
  bool _stopped = false;
  Endpoint? active;

  /// Caller supplies healthy, authenticated server configurations.
  /// Each candidate is tested once per cycle. A TCP handshake alone is insufficient.
  Future<Endpoint?> connect(List<Endpoint> endpoints) async {
    _stopped = false;
    final candidates = [...endpoints]..sort((a, b) =>
        priority.indexOf(a.protocol).compareTo(priority.indexOf(b.protocol)));
    for (final endpoint in candidates) {
      if (_stopped) break;
      try {
        final ok = await adapter.connectAndVerify(endpoint).timeout(timeout);
        if (_stopped) break;
        if (ok) {
          active = endpoint;
          return endpoint;
        }
      } catch (_) {
        // Failed/timeout candidate: move to the next endpoint.
      }
      await adapter.disconnect();
    }
    await adapter.disconnect();
    active = null;
    return null;
  }

  /// Invoke when sustained tunnel health checks fail. Avoid switching on
  /// a single lost packet; the platform layer decides when failure is confirmed.
  Future<Endpoint?> recover(List<Endpoint> endpoints) async {
    final previous = active;
    await adapter.disconnect();
    active = null;
    final alternatives = endpoints.where((e) => e.id != previous?.id).toList();
    final replacement = await connect(alternatives);
    if (replacement != null || _stopped || previous == null) return replacement;
    // Only retry the previous endpoint when every alternative has failed.
    return connect(endpoints.where((e) => e.id == previous.id).toList());
  }

  Future<void> stop() async {
    _stopped = true;
    active = null;
    await adapter.disconnect();
  }
}
