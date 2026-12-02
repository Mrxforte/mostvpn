import 'package:flutter_test/flutter_test.dart';
import 'package:mostvpn/connection/failover.dart';

class FakeTunnel implements TunnelAdapter {
  FakeTunnel(this.results);
  final Map<String, bool> results;
  final attempts = <String>[];
  @override
  Future<bool> connectAndVerify(Endpoint endpoint) async {
    attempts.add(endpoint.id);
    return results[endpoint.id] ?? false;
  }
  @override
  Future<void> disconnect() async {}
}

void main() {
  test('tries XHTTP first then REALITY, regardless of supplied order', () async {
    final tunnel = FakeTunnel({'x': false, 'r': true, 'a': true});
    final controller = FailoverController(tunnel);
    final chosen = await controller.connect([
      const Endpoint(id: 'a', protocol: Protocol.amneziaWg, region: 'DE'),
      const Endpoint(id: 'r', protocol: Protocol.vlessReality, region: 'NL'),
      const Endpoint(id: 'x', protocol: Protocol.vlessXhttp, region: 'FI'),
    ]);
    expect(chosen?.id, 'r');
    expect(tunnel.attempts, ['x', 'r']);
  });

  test('returns no connection when all verified tunnels fail', () async {
    final tunnel = FakeTunnel({});
    final chosen = await FailoverController(tunnel).connect([
      const Endpoint(id: 'x', protocol: Protocol.vlessXhttp, region: 'FI'),
    ]);
    expect(chosen, isNull);
  });
}
