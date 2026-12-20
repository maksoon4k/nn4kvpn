import 'package:uuid/uuid.dart';

import '../../core_abstraction/proxy_node.dart';
import '../../core_abstraction/server_config.dart';
import 'derive_server_icon.dart';
import 'import_result.dart';

const _uuid = Uuid();

/// Groups transport variants of the same named server. A shared IP or CDN
/// hostname can serve unrelated profiles and must not hide their names.
List<ServerLeaf> importedServersToLeaves(List<ImportedServer> servers) {
  final groups = <Object, List<ImportedServer>>{};
  for (final server in servers) {
    final key =
        server.xrayProfileIndex ??
        (
          server.config.address.toLowerCase(),
          _stripVariantSuffix(deriveServerIcon(server.name).name),
        );
    groups.putIfAbsent(key, () => []).add(server);
  }

  return groups.values.map((group) {
    final jsonProfile = group.first.xrayProfileIndex != null;
    final derived = deriveServerIcon(
      group.first.name,
      inferCountry: jsonProfile,
    );
    final leafName = jsonProfile
        ? derived.name
        : _stripVariantSuffix(derived.name);

    final variants = group.map((server) {
      final label = jsonProfile
          ? _jsonVariantLabel(server.config)
          : _variantLabel(server.config);
      return ConnectionVariant(
        id: _uuid.v4(),
        label: jsonProfile && group.length > 1
            ? '$label · ${server.config.address}:${server.config.port}'
            : label,
        config: server.config,
      );
    }).toList();

    return ServerLeaf(
      id: _uuid.v4(),
      name: leafName,
      icon: derived.icon ?? (jsonProfile ? '🌐' : null),
      variants: variants,
      selection: ManualVariantSelection(variants.first.id),
      // Правила роутинга берём у первого варианта — в норме одинаковые у
      // всех вариантов одного сервера (см. ROADMAP.md, трек 3).
      routingRules: group.first.routingRules,
    );
  }).toList();
}

final _variantSuffix = RegExp(
  r'\s*\((?:tcp|raw|ws|websocket|grpc|xhttp|splithttp|h2)(?:[ -]+(?:tls|reality))?\)\s*$',
  caseSensitive: false,
);

String _stripVariantSuffix(String name) =>
    name.replaceFirst(_variantSuffix, '');

String _variantLabel(ServerConfig config) => switch (config) {
  VlessConfig config => _vlessVariantLabel(config),
  Hysteria2Config config =>
    config.obfsPassword == null ? 'Hysteria2' : 'Hysteria2 Obfs',
  VmessConfig config =>
    '${switch (config.network) {
      TransportNetwork.tcp => 'VMess',
      TransportNetwork.ws => 'VMess WS',
      TransportNetwork.grpc => 'VMess gRPC',
      TransportNetwork.h2 => 'VMess H2',
    }}${config.tls ? ' TLS' : ''}',
  TrojanConfig config =>
    '${switch (config.network) {
      TransportNetwork.tcp => 'Trojan',
      TransportNetwork.ws => 'Trojan WS',
      TransportNetwork.grpc => 'Trojan gRPC',
      TransportNetwork.h2 => 'Trojan H2',
    }}${config.tls ? ' TLS' : ''}',
  ShadowsocksConfig config => 'Shadowsocks (${config.method})',
  ForwardProxyConfig config =>
    config.socks ? 'SOCKS5' : 'HTTP CONNECT${config.tls ? ' TLS' : ''}',
};

String _vlessVariantLabel(VlessConfig config) {
  final network = switch (config.network) {
    VlessNetwork.tcp => 'TCP',
    VlessNetwork.xhttp => 'XHTTP',
    VlessNetwork.grpc => 'gRPC',
    VlessNetwork.ws => 'WS',
  };
  final security = switch (config.security) {
    VlessSecurity.none => null,
    VlessSecurity.tls => 'TLS',
    VlessSecurity.reality => 'Reality',
  };
  return security == null ? network : '$network $security';
}

String _jsonVariantLabel(ServerConfig config) {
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
  return [protocol, transport, ?security, 'JSON'].join(' / ');
}
