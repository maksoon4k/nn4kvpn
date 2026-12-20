import '../../core_abstraction/server_config.dart';

String serverProtocolLabel(ServerConfig config, {bool json = false}) {
  final (
    String protocol,
    String transport,
    String? security,
  ) = switch (config) {
    VlessConfig(:final network, :final security) => (
      'VLESS',
      network.name.toUpperCase(),
      security == VlessSecurity.none ? null : security.name.toUpperCase(),
    ),
    Hysteria2Config() => ('HYSTERIA2', 'QUIC', 'TLS'),
    VmessConfig(:final network, :final tls) => (
      'VMESS',
      network.name.toUpperCase(),
      tls ? 'TLS' : null,
    ),
    TrojanConfig(:final network, :final tls) => (
      'TROJAN',
      network.name.toUpperCase(),
      tls ? 'TLS' : null,
    ),
    ShadowsocksConfig() => ('SHADOWSOCKS', 'TCP', null),
    ForwardProxyConfig(:final socks, :final tls) => (
      socks ? 'SOCKS5' : 'HTTP CONNECT',
      'TCP',
      tls ? 'TLS' : null,
    ),
  };
  return [protocol, transport, ?security, if (json) 'JSON'].join(' / ');
}
