import 'dart:convert';

import '../../core_abstraction/server_config.dart';

/// Результат парсинга ссылки популярного протокола.
class ParsedPopularLink {
  final String name;
  final ServerConfig config;
  const ParsedPopularLink({required this.name, required this.config});
}

class PopularLinkFormatException implements Exception {
  final String message;
  const PopularLinkFormatException(this.message);
  @override
  String toString() => message;
}

TransportNetwork _network(String? value) => switch (value?.toLowerCase()) {
  'ws' || 'websocket' => TransportNetwork.ws,
  'grpc' => TransportNetwork.grpc,
  'h2' || 'http/2' => TransportNetwork.h2,
  null || '' || 'tcp' || 'raw' => TransportNetwork.tcp,
  _ => throw const PopularLinkFormatException('Неподдерживаемый транспорт'),
};

Map<String, dynamic>? _jsonMap(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  final decoded = jsonDecode(raw);
  return decoded is Map<String, dynamic> ? decoded : null;
}

/// VMess: и base64 JSON (`vmess://eyJ2Ijoi...`), и `vmess://uuid@host:port`.
ParsedPopularLink parseVmessLink(String link) {
  final raw = link.trim();
  if (!raw.startsWith('vmess://')) {
    throw const PopularLinkFormatException(
      'Ссылка должна начинаться с vmess://',
    );
  }
  final body = raw.substring('vmess://'.length);
  // Классический формат — base64 JSON.
  if (!body.contains('@')) {
    try {
      final normalized = base64.normalize(body);
      final decoded = utf8.decode(base64.decode(normalized));
      final json = jsonDecode(decoded) as Map<String, dynamic>;
      final address = json['add'] as String? ?? json['address'] as String?;
      final port = json['port'];
      final uuid = json['id'] as String? ?? json['uuid'] as String?;
      if (address == null || port == null || uuid == null) {
        throw const PopularLinkFormatException('В VMess JSON нет add/port/id');
      }
      final portNum = port is int ? port : int.tryParse(port.toString());
      if (portNum == null || portNum < 1 || portNum > 65535) {
        throw const PopularLinkFormatException('Неверный порт VMess');
      }
      final tls = json['tls'] == 'tls' || json['tls'] == true;
      final network = _network(json['net'] as String?);
      final hostHeader = json['host'] as String?;
      final path = json['path'] as String?;
      return ParsedPopularLink(
        name: json['ps'] as String? ?? json['remarks'] as String? ?? address,
        config: VmessConfig(
          address: address,
          port: portNum,
          uuid: uuid,
          alterId: int.tryParse(json['aid']?.toString() ?? '0') ?? 0,
          security: json['scy'] as String? ?? 'auto',
          tls: tls,
          network: network,
          wsHost: network == TransportNetwork.ws ? hostHeader : null,
          wsPath: network == TransportNetwork.ws ? path : null,
          grpcServiceName: network == TransportNetwork.grpc ? path : null,
          sni: json['sni'] as String? ?? json['host'] as String?,
          allowInsecure: json['allowInsecure'] == true,
        ),
      );
    } on FormatException {
      throw const PopularLinkFormatException('Неверный VMess JSON');
    } on TypeError {
      throw const PopularLinkFormatException('Неверные параметры VMess JSON');
    }
  }
  // Современный формат — uuid@host:port?params#name
  final uri = Uri.tryParse(raw);
  if (uri == null || uri.host.isEmpty || uri.port < 1 || uri.port > 65535) {
    throw const PopularLinkFormatException('Неверная VMess ссылка');
  }
  final params = uri.queryParameters;
  final network = _network(params['type']);
  final tls = params['security'] == 'tls';
  return ParsedPopularLink(
    name: uri.fragment.isNotEmpty
        ? Uri.decodeComponent(uri.fragment)
        : uri.host,
    config: VmessConfig(
      address: uri.host,
      port: uri.port,
      uuid: uri.userInfo,
      tls: tls,
      network: network,
      wsHost: params['host'],
      wsPath: params['path'],
      grpcServiceName: params['serviceName'],
      sni: params['sni'] ?? params['host'],
      fingerprint: params['fp'],
      allowInsecure: params['allowInsecure'] == '1',
      alpn: params['alpn']?.split(',').where((e) => e.isNotEmpty).toList(),
    ),
  );
}

/// Trojan: `trojan://password@host:port?sni=...&type=ws&path=...#name`
ParsedPopularLink parseTrojanLink(String link) {
  final raw = link.trim();
  if (!raw.startsWith('trojan://')) {
    throw const PopularLinkFormatException(
      'Ссылка должна начинаться с trojan://',
    );
  }
  final uri = Uri.tryParse(raw);
  if (uri == null ||
      uri.userInfo.isEmpty ||
      uri.host.isEmpty ||
      uri.port < 1 ||
      uri.port > 65535) {
    throw const PopularLinkFormatException('Неверная Trojan ссылка');
  }
  final params = uri.queryParameters;
  final network = _network(params['type']);
  return ParsedPopularLink(
    name: uri.fragment.isNotEmpty
        ? Uri.decodeComponent(uri.fragment)
        : uri.host,
    config: TrojanConfig(
      address: uri.host,
      port: uri.port,
      password: Uri.decodeComponent(uri.userInfo),
      tls: params['security'] != 'none',
      network: network,
      sni: params['sni'] ?? params['host'],
      fingerprint: params['fp'],
      wsHost: params['host'],
      wsPath: params['path'],
      wsHeaders: _jsonMap(params['headers']),
      grpcServiceName: params['serviceName'],
      allowInsecure: params['allowInsecure'] == '1',
      alpn: params['alpn']?.split(',').where((e) => e.isNotEmpty).toList(),
    ),
  );
}

/// Shadowsocks:
/// - `ss://base64(method:password)@host:port#name`
/// - `ss://base64(method:password@host:port)#name`
/// - `ss://method:password@host:port#name` (не k basis)
ParsedPopularLink parseShadowsocksLink(String link) {
  final raw = link.trim();
  if (!raw.startsWith('ss://')) {
    throw const PopularLinkFormatException('Ссылка должна начинаться с ss://');
  }
  final body = raw.substring('ss://'.length);
  final fragmentIndex = body.indexOf('#');
  final name = fragmentIndex >= 0
      ? Uri.decodeComponent(
          Uri.parse('ss:#${body.substring(fragmentIndex + 1)}').fragment,
        )
      : '';
  final withoutFragment = fragmentIndex >= 0
      ? body.substring(0, fragmentIndex)
      : body;
  final queryIndex = withoutFragment.indexOf('?');
  if (queryIndex >= 0) {
    final params = Uri.splitQueryString(
      withoutFragment.substring(queryIndex + 1),
    );
    if (params['plugin']?.isNotEmpty == true) {
      throw const PopularLinkFormatException(
        'Плагины Shadowsocks пока не поддерживаются',
      );
    }
  }
  var authority = queryIndex < 0
      ? withoutFragment
      : withoutFragment.substring(0, queryIndex);
  if (authority.endsWith('/')) {
    authority = authority.substring(0, authority.length - 1);
  }
  if (!authority.contains('@')) {
    try {
      authority = utf8.decode(base64.decode(base64.normalize(authority)));
    } on FormatException {
      throw const PopularLinkFormatException('Неверная SS ссылка (base64)');
    }
  }
  final atIndex = authority.lastIndexOf('@');
  if (atIndex < 1) throw const PopularLinkFormatException('Неверная SS ссылка');
  final userInfo = authority.substring(0, atIndex);
  final endpoint = Uri.tryParse('ss://${authority.substring(atIndex + 1)}');
  if (endpoint == null ||
      endpoint.host.isEmpty ||
      endpoint.path.isNotEmpty ||
      endpoint.port < 1 ||
      endpoint.port > 65535) {
    throw const PopularLinkFormatException('В SS ссылке нет хоста/порта');
  }
  final host = endpoint.host;
  final port = endpoint.port;
  String credentials;
  if (userInfo.contains(':')) {
    credentials = queryIndex < 0 && !withoutFragment.contains('@')
        ? userInfo
        : Uri.decodeComponent(userInfo);
  } else {
    try {
      credentials = utf8.decode(base64.decode(base64.normalize(userInfo)));
    } on FormatException {
      credentials = Uri.decodeComponent(userInfo);
    }
  }
  final separator = credentials.indexOf(':');
  if (separator < 1 || separator == credentials.length - 1) {
    throw const PopularLinkFormatException('Нет метода и пароля SS');
  }
  return ParsedPopularLink(
    name: name.isEmpty ? host : name,
    config: ShadowsocksConfig(
      address: host,
      port: port,
      method: credentials.substring(0, separator),
      password: credentials.substring(separator + 1),
    ),
  );
}

ParsedPopularLink parseSocksLink(String link) {
  final uri = Uri.tryParse(link);
  if (uri == null ||
      !const {'socks', 'socks5'}.contains(uri.scheme) ||
      uri.host.isEmpty ||
      uri.port < 1 ||
      uri.port > 65535) {
    throw const PopularLinkFormatException('Неверная ссылка SOCKS5');
  }
  final userInfo = uri.userInfo;
  final separator = userInfo.indexOf(':');
  return ParsedPopularLink(
    name: uri.fragment.isEmpty ? uri.host : Uri.decodeComponent(uri.fragment),
    config: ForwardProxyConfig(
      address: uri.host,
      port: uri.port,
      socks: true,
      username: userInfo.isEmpty
          ? null
          : Uri.decodeComponent(
              separator < 0 ? userInfo : userInfo.substring(0, separator),
            ),
      password: separator < 0
          ? null
          : Uri.decodeComponent(userInfo.substring(separator + 1)),
    ),
  );
}

/// Диспетчер по схеме ссылки.
ParsedPopularLink? tryParsePopularLink(String link) {
  final trimmed = link.trim();
  if (trimmed.startsWith('vmess://')) return parseVmessLink(trimmed);
  if (trimmed.startsWith('trojan://')) return parseTrojanLink(trimmed);
  if (trimmed.startsWith('ss://')) return parseShadowsocksLink(trimmed);
  if (trimmed.startsWith('socks://') || trimmed.startsWith('socks5://')) {
    return parseSocksLink(trimmed);
  }
  return null;
}
