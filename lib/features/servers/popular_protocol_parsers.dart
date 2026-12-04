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
  _ => TransportNetwork.tcp,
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
    throw const PopularLinkFormatException('Ссылка должна начинаться с vmess://');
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
      if (portNum == null) {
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
    } on FormatException catch (e) {
      throw PopularLinkFormatException('Неверный VMess JSON: $e');
    }
  }
  // Современный формат — uuid@host:port?params#name
  final uri = Uri.tryParse(raw);
  if (uri == null || uri.host.isEmpty || uri.port == 0) {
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
    throw const PopularLinkFormatException('Ссылка должна начинаться с trojan://');
  }
  final uri = Uri.tryParse(raw);
  if (uri == null || uri.userInfo.isEmpty || uri.host.isEmpty || uri.port == 0) {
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
      ? Uri.decodeComponent(body.substring(fragmentIndex + 1))
      : '';
  final withoutFragment = fragmentIndex >= 0
      ? body.substring(0, fragmentIndex)
      : body;

  String credentials;
  String host;
  int port;
  final atIndex = withoutFragment.lastIndexOf('@');
  if (atIndex < 0) {
    // Старый формат: весь userinfo зашифрован base64.
    try {
      final decoded = utf8.decode(base64.decode(base64.normalize(withoutFragment)));
      final colon = decoded.lastIndexOf(':');
      if (colon < 0) throw const PopularLinkFormatException('Неверная SS ссылка');
      credentials = decoded.substring(0, colon);
      host = decoded.substring(colon + 1);
      final portStart = host.lastIndexOf(':');
      port = int.parse(host.substring(portStart + 1));
      host = host.substring(0, portStart);
    } on FormatException {
      throw const PopularLinkFormatException('Неверная SS ссылка (base64)');
    }
  } else {
    final userInfo = withoutFragment.substring(0, atIndex);
    final hostPort = withoutFragment.substring(atIndex + 1);
    final colon = hostPort.lastIndexOf(':');
    if (colon < 0) throw const PopularLinkFormatException('Неверная SS ссылка');
    host = hostPort.substring(0, colon);
    port = int.tryParse(hostPort.substring(colon + 1)) ?? 0;
    try {
      credentials = utf8.decode(base64.decode(base64.normalize(userInfo)));
    } on FormatException {
      credentials = Uri.decodeComponent(userInfo);
    }
  }
  if (host.isEmpty || port == 0) {
    throw const PopularLinkFormatException('В SS ссылке нет хоста/порта');
  }
  final separator = credentials.indexOf(':');
  if (separator < 0) {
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

/// Диспетчер по схеме ссылки.
ParsedPopularLink? tryParsePopularLink(String link) {
  final trimmed = link.trim();
  if (trimmed.startsWith('vmess://')) return parseVmessLink(trimmed);
  if (trimmed.startsWith('trojan://')) return parseTrojanLink(trimmed);
  if (trimmed.startsWith('ss://')) return parseShadowsocksLink(trimmed);
  return null;
}
