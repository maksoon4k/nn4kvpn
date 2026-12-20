import 'dart:convert';

import '../../core_abstraction/proxy_node.dart';
import '../../core_abstraction/server_config.dart';
import 'import_result.dart';

const _proxyProtocols = {
  'vless',
  'hysteria',
  'hysteria2',
  'vmess',
  'trojan',
  'shadowsocks',
  'socks',
  'http',
};

/// Imports the main proxy of each Xray profile. Its other outbounds can be
/// routing targets or transport helpers, so they do not become server rows.
SubscriptionImportResult parseXraySubscription(String rawJson) =>
    parseXraySubscriptionData(jsonDecode(rawJson));

SubscriptionImportResult parseXraySubscriptionData(Object? decoded) {
  final profiles = decoded is List ? decoded : [decoded];
  final servers = <ImportedServer>[];
  final skipped = <ImportSkipped>[];

  for (final (profileIndex, profile) in profiles.indexed) {
    if (profile is! Map<String, dynamic>) {
      skipped.add(
        const ImportSkipped(label: 'Xray', reason: 'Неверный профиль'),
      );
      continue;
    }
    final remarks = (profile['remarks'] ?? profile['ps'])?.toString().trim();
    final name = remarks == null || remarks.isEmpty ? 'Server' : remarks;
    final rawOutbounds = profile['outbounds'];
    final outbounds = rawOutbounds is List
        ? rawOutbounds.whereType<Map<String, dynamic>>().toList()
        : const <Map<String, dynamic>>[];
    final outbound = _primaryOutbound(outbounds, profile['routing']);
    if (outbound == null) {
      skipped.add(
        ImportSkipped(label: name, reason: 'Не найден поддерживаемый outbound'),
      );
      continue;
    }
    final protocol = outbound['protocol'];
    final tag = outbound['tag'];
    final stream = outbound['streamSettings'];
    final socket = stream is Map ? stream['sockopt'] : null;
    if (outbound['proxySettings'] is Map ||
        (socket is Map && socket['dialerProxy'] != null)) {
      skipped.add(
        ImportSkipped(
          label: name,
          reason: 'Цепочки прокси пока не поддерживаются',
        ),
      );
      continue;
    }

    final tags = {'direct': 'direct', 'block': 'block', 'proxy': 'proxy'};
    for (final route in outbounds) {
      final name = route['tag'];
      if (name is! String) continue;
      if (route['protocol'] == 'freedom') tags[name] = 'direct';
      if (route['protocol'] == 'blackhole') tags[name] = 'block';
    }
    if (tag is String) tags[tag] = 'proxy';
    final routingRules = _parseRoutingRules(profile['routing'], tags);

    for (final candidate in _expandEndpoints(outbound)) {
      try {
        final config = switch (protocol) {
          'vless' => _parseVlessOutbound(candidate),
          'hysteria' || 'hysteria2' => _parseHysteriaOutbound(candidate),
          'vmess' => _parseVmessOutbound(candidate),
          'trojan' => _parseTrojanOutbound(candidate),
          'socks' || 'http' => _parseForwardProxyOutbound(candidate),
          _ => _parseShadowsocksOutbound(candidate),
        };
        if (config.address.trim().isEmpty ||
            config.port < 1 ||
            config.port > 65535) {
          throw const FormatException('Неверный адрес или порт');
        }
        servers.add(
          ImportedServer(
            name: name,
            config: config,
            routingRules: routingRules,
            xrayProfileIndex: profileIndex,
          ),
        );
      } on FormatException catch (error) {
        skipped.add(ImportSkipped(label: name, reason: error.message));
      } on TypeError {
        skipped.add(
          ImportSkipped(label: name, reason: 'Неверные параметры $protocol'),
        );
      } on StateError {
        skipped.add(
          ImportSkipped(label: name, reason: 'Пустые параметры $protocol'),
        );
      }
    }
  }
  return SubscriptionImportResult(servers: servers, skipped: skipped);
}

Map<String, dynamic>? _primaryOutbound(
  List<Map<String, dynamic>> outbounds,
  Object? routing,
) {
  final proxies = outbounds
      .where((outbound) => _proxyProtocols.contains(outbound['protocol']))
      .toList();
  if (proxies.isEmpty) return null;
  final rules = routing is Map ? routing['rules'] : null;
  if (rules is List) {
    final referenced = rules
        .whereType<Map>()
        .map((rule) => rule['outboundTag'])
        .whereType<String>()
        .toSet();
    final routed = proxies
        .where((outbound) => referenced.contains(outbound['tag']))
        .toList();
    if (routed.length == 1) return routed.single;
  }
  return proxies.where((outbound) => outbound['tag'] == 'proxy').firstOrNull ??
      proxies.first;
}

Iterable<Map<String, dynamic>> _expandEndpoints(
  Map<String, dynamic> outbound,
) sync* {
  final key = switch (outbound['protocol']) {
    'vless' || 'vmess' => 'vnext',
    'trojan' || 'shadowsocks' || 'socks' || 'http' => 'servers',
    _ => null,
  };
  final settings = outbound['settings'];
  final endpoints = settings is Map<String, dynamic> ? settings[key] : null;
  if (endpoints is! List || endpoints.isEmpty) {
    yield outbound;
    return;
  }
  for (final endpoint in endpoints) {
    yield {
      ...outbound,
      'settings': {
        ...settings as Map<String, dynamic>,
        key!: [endpoint],
      },
    };
  }
}

VlessConfig _parseVlessOutbound(Map<String, dynamic> outbound) {
  final settings = outbound['settings'] as Map<String, dynamic>;
  final vnext = (settings['vnext'] as List).first as Map<String, dynamic>;
  final user = (vnext['users'] as List).first as Map<String, dynamic>;

  final streamSettings =
      outbound['streamSettings'] as Map<String, dynamic>? ?? const {};
  final networkParam =
      (streamSettings['method'] ?? streamSettings['network']) as String? ??
      'tcp';
  final network = switch (networkParam) {
    'tcp' || 'raw' => VlessNetwork.tcp,
    'xhttp' || 'splithttp' => VlessNetwork.xhttp,
    'ws' || 'websocket' => VlessNetwork.ws,
    'grpc' => VlessNetwork.grpc,
    _ => throw FormatException('Неподдерживаемый транспорт: $networkParam'),
  };

  final securityParam = streamSettings['security'] as String? ?? 'none';
  final security = switch (securityParam) {
    'none' => VlessSecurity.none,
    'tls' => VlessSecurity.tls,
    'reality' => VlessSecurity.reality,
    _ => throw FormatException('Неподдерживаемый security: $securityParam'),
  };

  final realitySettings =
      streamSettings['realitySettings'] as Map<String, dynamic>?;
  final tlsSettings = streamSettings['tlsSettings'] as Map<String, dynamic>?;
  // Xray accepts different casing of JSON field names, including
  // xHTTPSettings emitted by some subscription providers.
  final xhttpSettings = network == VlessNetwork.xhttp
      ? _xhttpSettings(streamSettings)
      : null;
  final xhttpExtra = xhttpSettings == null
      ? null
      : (Map<String, dynamic>.of(xhttpSettings)
          ..remove('path')
          ..remove('host')
          ..remove('mode'));

  return VlessConfig(
    address: vnext['address'] as String,
    port: vnext['port'] as int,
    uuid: user['id'] as String,
    flow: user['flow'] as String?,
    network: network,
    security: security,
    sni:
        (realitySettings?['serverName'] ?? tlsSettings?['serverName'])
            as String?,
    publicKey:
        (realitySettings?['password'] ?? realitySettings?['publicKey'])
            as String?,
    shortId: realitySettings?['shortId'] as String?,
    fingerprint:
        (realitySettings?['fingerprint'] ?? tlsSettings?['fingerprint'])
            as String?,
    xhttpPath: xhttpSettings?['path'] as String?,
    xhttpHost: xhttpSettings?['host'] as String?,
    xhttpMode: xhttpSettings?['mode'] as String?,
    xhttpExtra: xhttpExtra?.isEmpty == false ? xhttpExtra : null,
    grpcServiceName:
        (streamSettings['grpcSettings']
                as Map<String, dynamic>?)?['serviceName']
            as String?,
    wsPath:
        (streamSettings['wsSettings'] as Map<String, dynamic>?)?['path']
            as String?,
    wsHost: _wsHost(streamSettings['wsSettings']),
    wsHeaders: _wsHeaders(streamSettings['wsSettings']),
    grpcAuthority:
        (streamSettings['grpcSettings'] as Map<String, dynamic>?)?['authority']
            as String?,
    pinnedPeerCertSha256: tlsSettings?['pinnedPeerCertSha256'] as String?,
    verifyPeerCertByName: tlsSettings?['verifyPeerCertByName'] as String?,
    alpn: switch (tlsSettings?['alpn']) {
      String protocol => [protocol],
      List protocols => protocols.cast<String>(),
      _ => null,
    },
  );
}

Map<String, dynamic>? _xhttpSettings(Map<String, dynamic> streamSettings) {
  Map<String, dynamic>? splitHttp;
  for (final entry in streamSettings.entries) {
    final key = entry.key.toLowerCase();
    if (key == 'xhttpsettings' && entry.value != null) {
      return entry.value as Map<String, dynamic>;
    }
    if (key == 'splithttpsettings') {
      splitHttp = entry.value as Map<String, dynamic>?;
    }
  }
  return splitHttp;
}

Hysteria2Config _parseHysteriaOutbound(Map<String, dynamic> outbound) {
  final settings = outbound['settings'] as Map<String, dynamic>;
  final streamSettings =
      outbound['streamSettings'] as Map<String, dynamic>? ?? const {};
  final tlsSettings = streamSettings['tlsSettings'] as Map<String, dynamic>?;
  final hysteriaSettings =
      streamSettings['hysteriaSettings'] as Map<String, dynamic>? ?? const {};

  final version = hysteriaSettings['version'] ?? settings['version'];
  if (version != null && version.toString() != '2') {
    throw const FormatException('Поддерживается Hysteria 2');
  }
  return Hysteria2Config(
    address: settings['address'] as String,
    port: settings['port'] as int,
    auth:
        (hysteriaSettings['auth'] ?? settings['auth'] ?? settings['password'])
            as String,
    sni: tlsSettings?['serverName'] as String?,
    insecure: tlsSettings?['allowInsecure'] as bool? ?? false,
    pinnedPeerCertSha256: tlsSettings?['pinnedPeerCertSha256'] as String?,
    verifyPeerCertByName: tlsSettings?['verifyPeerCertByName'] as String?,
    obfsPassword: _parseSalamanderPassword(streamSettings),
  );
}

/// Salamander в подписках (проверено на живом `?format=xray` от
/// getmagix.cc) приходит как `streamSettings.finalmask.udp[].settings.password`
/// — та же актуальная схема Xray-core, что и в `xray_config_mapper.dart`
/// (`_hysteria2Outbound`), не устаревший `hysteriaSettings.obfs`.
String? _parseSalamanderPassword(Map<String, dynamic> streamSettings) {
  final finalMask = streamSettings['finalmask'] as Map<String, dynamic>?;
  final udpMasks = finalMask?['udp'] as List?;
  if (udpMasks == null) return null;
  for (final mask in udpMasks) {
    if (mask is Map && mask['type'] == 'salamander') {
      final maskSettings = mask['settings'] as Map<String, dynamic>?;
      final password = maskSettings?['password'] as String?;
      if (password != null) return password;
    }
  }
  return null;
}

/// Разбирает xray-шный блок `"routing"."rules"` (массив объектов
/// `{"type": "field", "domain": [...], "outboundTag": ...}` /
/// `{"type": "field", "ip": [...], "outboundTag": ...}`) в [RoutingRule].
/// Значения (в т.ч. `geosite:`/`geoip:`-префиксы) сохраняются как есть, без
/// интерпретации — см. ROADMAP.md, трек 3.
List<RoutingRule> _parseRoutingRules(
  Object? routing,
  Map<String, String> tags,
) {
  if (routing is! Map<String, dynamic>) return const [];
  final rulesJson = routing['rules'];
  if (rulesJson is! List) return const [];

  final rules = <RoutingRule>[];
  for (final rule in rulesJson.whereType<Map<String, dynamic>>()) {
    final outboundTag = tags[rule['outboundTag']];
    if (outboundTag == null) continue;

    final domain = rule['domain'];
    if (domain is List && domain.isNotEmpty) {
      rules.add(
        DomainRule(
          values: domain.whereType<String>().toList(),
          outboundTag: outboundTag,
        ),
      );
    }

    final ip = rule['ip'];
    if (ip is List && ip.isNotEmpty) {
      rules.add(
        IpRule(
          values: ip.whereType<String>().toList(),
          outboundTag: outboundTag,
        ),
      );
    }
  }
  return rules;
}

VmessConfig _parseVmessOutbound(Map<String, dynamic> outbound) {
  final settings = outbound['settings'] as Map<String, dynamic>? ?? const {};
  final vnextList = settings['vnext'] as List?;
  if (vnextList == null || vnextList.isEmpty) {
    throw const FormatException('Нет vnext в VMess outbound');
  }
  final vnext = vnextList.first as Map<String, dynamic>;
  final user = (vnext['users'] as List).first as Map<String, dynamic>;
  final stream =
      outbound['streamSettings'] as Map<String, dynamic>? ?? const {};
  final netParam = switch ((stream['method'] ?? stream['network'])
      ?.toString()) {
    'ws' || 'websocket' => TransportNetwork.ws,
    'grpc' => TransportNetwork.grpc,
    'h2' => TransportNetwork.h2,
    _ => TransportNetwork.tcp,
  };
  final tlsSettings = stream['tlsSettings'] as Map<String, dynamic>?;
  final wsSettings = stream['wsSettings'] as Map<String, dynamic>?;
  final grpcSettings = stream['grpcSettings'] as Map<String, dynamic>?;
  return VmessConfig(
    address: vnext['address'] as String,
    port: vnext['port'] as int,
    uuid: user['id'] as String,
    alterId: user['alterId'] as int? ?? 0,
    security: user['security'] as String? ?? 'auto',
    tls: stream['security'] == 'tls',
    network: netParam,
    wsPath: wsSettings?['path'] as String?,
    wsHost: _wsHost(wsSettings),
    wsHeaders: wsSettings?['headers'] as Map<String, dynamic>?,
    grpcServiceName: grpcSettings?['serviceName'] as String?,
    sni: tlsSettings?['serverName'] as String?,
    fingerprint: tlsSettings?['fingerprint'] as String?,
    allowInsecure: tlsSettings?['allowInsecure'] as bool? ?? false,
    alpn: switch (tlsSettings?['alpn']) {
      List list => list.cast<String>(),
      String s => [s],
      _ => null,
    },
  );
}

TrojanConfig _parseTrojanOutbound(Map<String, dynamic> outbound) {
  final settings = outbound['settings'] as Map<String, dynamic>? ?? const {};
  final servers = settings['servers'] as List?;
  if (servers == null || servers.isEmpty) {
    throw const FormatException('Нет сервера Trojan');
  }
  final server = servers.first as Map<String, dynamic>;
  final stream =
      outbound['streamSettings'] as Map<String, dynamic>? ?? const {};
  final netParam = switch ((stream['method'] ?? stream['network'])
      ?.toString()) {
    'ws' || 'websocket' => TransportNetwork.ws,
    'grpc' => TransportNetwork.grpc,
    'h2' => TransportNetwork.h2,
    _ => TransportNetwork.tcp,
  };
  final tlsSettings = stream['tlsSettings'] as Map<String, dynamic>?;
  final wsSettings = stream['wsSettings'] as Map<String, dynamic>?;
  final grpcSettings = stream['grpcSettings'] as Map<String, dynamic>?;
  return TrojanConfig(
    address: server['address'] as String,
    port: server['port'] as int,
    password: server['password'] as String,
    email: server['email'] as String?,
    tls: stream['security'] != 'none',
    network: netParam,
    wsPath: wsSettings?['path'] as String?,
    wsHost: _wsHost(wsSettings),
    wsHeaders: wsSettings?['headers'] as Map<String, dynamic>?,
    grpcServiceName: grpcSettings?['serviceName'] as String?,
    sni: tlsSettings?['serverName'] as String?,
    fingerprint: tlsSettings?['fingerprint'] as String?,
    allowInsecure: tlsSettings?['allowInsecure'] as bool? ?? false,
    alpn: switch (tlsSettings?['alpn']) {
      List list => list.cast<String>(),
      String s => [s],
      _ => null,
    },
  );
}

ShadowsocksConfig _parseShadowsocksOutbound(Map<String, dynamic> outbound) {
  final settings = outbound['settings'] as Map<String, dynamic>? ?? const {};
  final servers = settings['servers'] as List?;
  if (servers == null || servers.isEmpty) {
    throw const FormatException('Нет сервера Shadowsocks');
  }
  final server = servers.first as Map<String, dynamic>;
  return ShadowsocksConfig(
    address: server['address'] as String,
    port: server['port'] as int,
    method: server['method'] as String,
    password: server['password'] as String,
    email: server['email'] as String?,
  );
}

ForwardProxyConfig _parseForwardProxyOutbound(Map<String, dynamic> outbound) {
  final settings = outbound['settings'] as Map<String, dynamic>;
  final server = (settings['servers'] as List).first as Map<String, dynamic>;
  final users = server['users'] as List?;
  final user = users == null || users.isEmpty
      ? null
      : users.first as Map<String, dynamic>;
  final stream =
      outbound['streamSettings'] as Map<String, dynamic>? ?? const {};
  final security = stream['security'];
  final network = stream['network'] ?? stream['method'];
  if (!const {null, 'none', 'tls'}.contains(security) ||
      !const {null, 'tcp', 'raw'}.contains(network)) {
    throw const FormatException('Неподдерживаемый транспорт прокси');
  }
  final tls = stream['tlsSettings'] as Map<String, dynamic>?;
  if (tls != null && tls.keys.any((key) => key != 'serverName')) {
    throw const FormatException('Неподдерживаемые параметры TLS прокси');
  }
  return ForwardProxyConfig(
    address: server['address'] as String,
    port: server['port'] as int,
    socks: outbound['protocol'] == 'socks',
    username: user?['user'] as String?,
    password: user?['pass'] as String?,
    tls: security == 'tls',
    serverName: tls?['serverName'] as String?,
  );
}

String? _wsHost(Object? settings) {
  if (settings is! Map<String, dynamic>) return null;
  final host = settings['host'] ?? settings['Host'];
  if (host is String && host.isNotEmpty) return host;
  final headers = _wsHeaders(settings);
  for (final entry in headers?.entries ?? const <MapEntry<String, dynamic>>[]) {
    if (entry.key.toLowerCase() == 'host' && entry.value is String) {
      return entry.value as String;
    }
  }
  return null;
}

Map<String, dynamic>? _wsHeaders(Object? settings) =>
    settings is Map<String, dynamic>
    ? settings['headers'] as Map<String, dynamic>?
    : null;
