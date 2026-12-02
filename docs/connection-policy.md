# Connection policy (planned implementation)

Priority for the Russia pilot: (1) VLESS + XHTTP, (2) VLESS + REALITY, (3) AmneziaWG. This is a provisional ordering, not a guarantee. Server and ISP measurements may change it.

The Flutter UI requests a connection; a platform-specific native tunnel adapter starts an actual VPN tunnel. A successful socket connection is not enough: verify traffic and DNS through the tunnel. Recheck tunnel health during use, and after repeated failures disconnect and try another endpoint. Avoid quick oscillation by adding cooldown/backoff, a failure threshold, and per-network measurements before production.

Backend must supply multiple independent server endpoints and signed/authenticated configuration with short-lived access. Keep keys out of logs. If all options fail, report disconnected. A kill switch/always-on setting must be handled separately on each OS; failover alone cannot prevent traffic leaks.

Current code implements only candidate ordering and the adapter interface. No Flutter project scaffold, native VPN tunnel, server, health monitor, DNS verification, production failover, or Russia network test exists yet. Never display a successful VPN connection based solely on this selector.
