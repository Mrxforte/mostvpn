class VlessUri {
  static bool isPlausible(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.scheme.toLowerCase() != 'vless' || uri.host.isEmpty || !uri.hasPort || uri.port < 1 || uri.port > 65535) return false;
    return RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(uri.userInfo);
  }
}
