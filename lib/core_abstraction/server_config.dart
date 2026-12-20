/// Протокол/транспорт-специфичные параметры одного [ConnectionVariant].
/// Базовый маркер — реализации (VLESS, Hysteria2, ...) добавляются по мере
/// поддержки протоколов и знают, как себя экспортировать в конфиг
/// конкретного [CoreEngine] и (де)сериализовать в Magic JSON.
sealed class ServerConfig {
  const ServerConfig();

  /// Адрес хоста — общий для всех протоколов, единственный стабильный
  /// идентификатор физического сервера (используется, например, для
  /// сопоставления вариантов в один [ConnectionVariant]-набор и для мержа
  /// состояния при рефреше подписки, см. `merge_subscription_tree.dart`).
  String get address;

  /// Порт хоста — общий для всех протоколов, нужен, например, для TCP-пинга
  /// без запуска ядра (см. `ping_service.dart`).
  int get port;

  Map<String, dynamic> toJson();

  /// Диспетчер по полю `protocol`. Незнакомый протокол — ошибка формата, а
  /// не тихий пропуск: без него [ConnectionVariant] нечем подключаться.
  factory ServerConfig.fromJson(Map<String, dynamic> json) {
    final protocol = json['protocol'] as String?;
    return switch (protocol) {
      'vless' => VlessConfig.fromJson(json),
      'hysteria2' => Hysteria2Config.fromJson(json),
      'vmess' => VmessConfig.fromJson(json),
      'trojan' => TrojanConfig.fromJson(json),
      'shadowsocks' => ShadowsocksConfig.fromJson(json),
      'socks' || 'http' => ForwardProxyConfig.fromJson(json),
      _ => throw FormatException('Unknown ServerConfig.protocol: $protocol'),
    };
  }
}

enum VlessNetwork { tcp, xhttp, grpc, ws }

enum VlessSecurity { none, tls, reality }

/// Параметры VLESS-сервера — первый поддерживаемый протокол (см. PLAN.md,
/// "Ядро №1: xray-core").
class VlessConfig extends ServerConfig {
  @override
  final String address;
  @override
  final int port;
  final String uuid;
  final String? flow;
  final VlessNetwork network;
  final VlessSecurity security;

  // TLS / Reality
  final String? sni;
  final String? publicKey;
  final String? shortId;
  final String? fingerprint;
  final List<String>? alpn;
  final String? pinnedPeerCertSha256;
  final String? verifyPeerCertByName;

  // xhttp-транспорт
  final String? xhttpPath;
  final String? xhttpHost;
  final String? xhttpMode;
  final Map<String, dynamic>? xhttpExtra;

  // gRPC-specific fields
  final String? grpcServiceName;
  final String? grpcAuthority;

  // WebSocket-specific fields
  final String? wsPath;
  final String? wsHost;
  final Map<String, dynamic>? wsHeaders;
  final int? wsHeartbeatPeriod;

  const VlessConfig({
    required this.address,
    required this.port,
    required this.uuid,
    this.flow,
    this.network = VlessNetwork.tcp,
    this.security = VlessSecurity.none,
    this.sni,
    this.publicKey,
    this.shortId,
    this.fingerprint,
    this.alpn,
    this.pinnedPeerCertSha256,
    this.verifyPeerCertByName,
    this.xhttpPath,
    this.xhttpHost,
    this.xhttpMode,
    this.xhttpExtra,
    this.grpcServiceName,
    this.grpcAuthority,
    this.wsPath,
    this.wsHost,
    this.wsHeaders,
    this.wsHeartbeatPeriod,
  });

  String? get xhttpDownloadAddress {
    if (network != VlessNetwork.xhttp) return null;
    final settings = xhttpExtra?['extra'] ?? xhttpExtra;
    if (settings is! Map) return null;
    final download = settings['downloadSettings'];
    if (download is! Map) return null;
    final address = download['address'];
    return address is String && address.isNotEmpty ? address : null;
  }

  factory VlessConfig.fromJson(Map<String, dynamic> json) {
    return VlessConfig(
      address: json['address'] as String,
      port: json['port'] as int,
      uuid: json['uuid'] as String,
      flow: json['flow'] as String?,
      network: VlessNetwork.values.byName(json['network'] as String? ?? 'tcp'),
      security: VlessSecurity.values.byName(
        json['security'] as String? ?? 'none',
      ),
      sni: json['sni'] as String?,
      publicKey: json['publicKey'] as String?,
      shortId: json['shortId'] as String?,
      fingerprint: json['fingerprint'] as String?,
      alpn: (json['alpn'] as List?)?.cast<String>(),
      pinnedPeerCertSha256: json['pinnedPeerCertSha256'] as String?,
      verifyPeerCertByName: json['verifyPeerCertByName'] as String?,
      xhttpPath: json['xhttpPath'] as String?,
      xhttpHost: json['xhttpHost'] as String?,
      xhttpMode: json['xhttpMode'] as String?,
      xhttpExtra: json['xhttpExtra'] as Map<String, dynamic>?,
      grpcServiceName: json['grpcServiceName'] as String?,
      grpcAuthority: json['grpcAuthority'] as String?,
      wsPath: json['wsPath'] as String?,
      wsHost: json['wsHost'] as String?,
      wsHeaders: json['wsHeaders'] as Map<String, dynamic>?,
      wsHeartbeatPeriod: json['wsHeartbeatPeriod'] as int?,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    'protocol': 'vless',
    'address': address,
    'port': port,
    'uuid': uuid,
    if (flow != null) 'flow': flow,
    'network': network.name,
    'security': security.name,
    if (sni != null) 'sni': sni,
    if (publicKey != null) 'publicKey': publicKey,
    if (shortId != null) 'shortId': shortId,
    if (fingerprint != null) 'fingerprint': fingerprint,
    if (alpn != null) 'alpn': alpn,
    if (pinnedPeerCertSha256 != null)
      'pinnedPeerCertSha256': pinnedPeerCertSha256,
    if (verifyPeerCertByName != null)
      'verifyPeerCertByName': verifyPeerCertByName,
    if (xhttpPath != null) 'xhttpPath': xhttpPath,
    if (xhttpHost != null) 'xhttpHost': xhttpHost,
    if (xhttpMode != null) 'xhttpMode': xhttpMode,
    if (xhttpExtra != null) 'xhttpExtra': xhttpExtra,
    if (grpcServiceName != null) 'grpcServiceName': grpcServiceName,
    if (grpcAuthority != null) 'grpcAuthority': grpcAuthority,
    if (wsPath != null) 'wsPath': wsPath,
    if (wsHost != null) 'wsHost': wsHost,
    if (wsHeaders != null) 'wsHeaders': wsHeaders,
    if (wsHeartbeatPeriod != null) 'wsHeartbeatPeriod': wsHeartbeatPeriod,
  };
}

/// Параметры Hysteria2-сервера (xray-core называет протокол `hysteria`,
/// `version: 2` — см. `xray_config_mapper.dart`). Обфускация Salamander —
/// опциональна: `obfsPassword == null` значит "без обфускации", непустая
/// строка — включает `obfs: {type: "salamander", password: ...}`.
class Hysteria2Config extends ServerConfig {
  @override
  final String address;
  @override
  final int port;
  final String auth;
  final String? sni;
  final bool insecure;
  final String? pinnedPeerCertSha256;
  final String? verifyPeerCertByName;
  final String? obfsPassword;

  const Hysteria2Config({
    required this.address,
    required this.port,
    required this.auth,
    this.sni,
    this.insecure = false,
    this.pinnedPeerCertSha256,
    this.verifyPeerCertByName,
    this.obfsPassword,
  });

  factory Hysteria2Config.fromJson(Map<String, dynamic> json) {
    return Hysteria2Config(
      address: json['address'] as String,
      port: json['port'] as int,
      auth: json['auth'] as String,
      sni: json['sni'] as String?,
      insecure: json['insecure'] as bool? ?? false,
      pinnedPeerCertSha256: json['pinnedPeerCertSha256'] as String?,
      verifyPeerCertByName: json['verifyPeerCertByName'] as String?,
      obfsPassword: json['obfsPassword'] as String?,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    'protocol': 'hysteria2',
    'address': address,
    'port': port,
    'auth': auth,
    if (sni != null) 'sni': sni,
    if (insecure) 'insecure': insecure,
    if (pinnedPeerCertSha256 != null)
      'pinnedPeerCertSha256': pinnedPeerCertSha256,
    if (verifyPeerCertByName != null)
      'verifyPeerCertByName': verifyPeerCertByName,
    if (obfsPassword != null) 'obfsPassword': obfsPassword,
  };
}

/// Общие параметры TLS/Reality для протоколов с TCP-транспортом
/// (VMess / Trojan / VLESS). Хранятся плоскими полями, чтобы не ломать
/// обратную совместимость Magic JSON.
abstract mixin class TlsTransportMixin {
  String? get sni;
  String? get fingerprint;
  List<String>? get alpn;
  bool get allowInsecure;
  String? get pinnedPeerCertSha256;
  String? get verifyPeerCertByName;

  Map<String, dynamic> tlsToJson() => {
    if (sni != null) 'sni': sni,
    if (fingerprint != null) 'fingerprint': fingerprint,
    if (alpn != null) 'alpn': alpn,
    if (allowInsecure) 'allowInsecure': true,
    if (pinnedPeerCertSha256 != null)
      'pinnedPeerCertSha256': pinnedPeerCertSha256,
    if (verifyPeerCertByName != null)
      'verifyPeerCertByName': verifyPeerCertByName,
  };
}

enum TransportNetwork { tcp, ws, grpc, h2 }

/// VMess (xray-native). `security` — метод шифрования (`auto`, `aes-128-gcm`,
/// `chacha20-poly1305`, ...), `alterId` — для совместимости со старыми серверами.
class VmessConfig extends ServerConfig with TlsTransportMixin {
  @override
  final String address;
  @override
  final int port;
  final String uuid;
  final int alterId;
  final String security;
  final bool tls;
  final TransportNetwork network;
  final String? wsPath;
  final String? wsHost;
  final Map<String, dynamic>? wsHeaders;
  final String? grpcServiceName;
  @override
  final String? sni;
  @override
  final String? fingerprint;
  @override
  final List<String>? alpn;
  @override
  final bool allowInsecure;
  @override
  final String? pinnedPeerCertSha256;
  @override
  final String? verifyPeerCertByName;

  const VmessConfig({
    required this.address,
    required this.port,
    required this.uuid,
    this.alterId = 0,
    this.security = 'auto',
    this.tls = false,
    this.network = TransportNetwork.tcp,
    this.wsPath,
    this.wsHost,
    this.wsHeaders,
    this.grpcServiceName,
    this.sni,
    this.fingerprint,
    this.alpn,
    this.allowInsecure = false,
    this.pinnedPeerCertSha256,
    this.verifyPeerCertByName,
  });

  factory VmessConfig.fromJson(Map<String, dynamic> json) => VmessConfig(
    address: json['address'] as String,
    port: json['port'] as int,
    uuid: json['uuid'] as String,
    alterId: json['alterId'] as int? ?? 0,
    security: json['security'] as String? ?? 'auto',
    tls: json['tls'] as bool? ?? false,
    network: TransportNetwork.values.byName(
      json['network'] as String? ?? 'tcp',
    ),
    wsPath: json['wsPath'] as String?,
    wsHost: json['wsHost'] as String?,
    wsHeaders: json['wsHeaders'] as Map<String, dynamic>?,
    grpcServiceName: json['grpcServiceName'] as String?,
    sni: json['sni'] as String?,
    fingerprint: json['fingerprint'] as String?,
    alpn: (json['alpn'] as List?)?.cast<String>(),
    allowInsecure: json['allowInsecure'] as bool? ?? false,
    pinnedPeerCertSha256: json['pinnedPeerCertSha256'] as String?,
    verifyPeerCertByName: json['verifyPeerCertByName'] as String?,
  );

  @override
  Map<String, dynamic> toJson() => {
    'protocol': 'vmess',
    'address': address,
    'port': port,
    'uuid': uuid,
    'alterId': alterId,
    'security': security,
    'tls': tls,
    'network': network.name,
    if (wsPath != null) 'wsPath': wsPath,
    if (wsHost != null) 'wsHost': wsHost,
    if (wsHeaders != null) 'wsHeaders': wsHeaders,
    if (grpcServiceName != null) 'grpcServiceName': grpcServiceName,
    ...tlsToJson(),
  };
}

/// Trojan (xray-native). Один пароль, внешне HTTPS.
class TrojanConfig extends ServerConfig with TlsTransportMixin {
  @override
  final String address;
  @override
  final int port;
  final String password;
  final String? email;
  final bool tls;
  final TransportNetwork network;
  final String? wsPath;
  final String? wsHost;
  final Map<String, dynamic>? wsHeaders;
  final String? grpcServiceName;
  @override
  final String? sni;
  @override
  final String? fingerprint;
  @override
  final List<String>? alpn;
  @override
  final bool allowInsecure;
  @override
  final String? pinnedPeerCertSha256;
  @override
  final String? verifyPeerCertByName;

  const TrojanConfig({
    required this.address,
    required this.port,
    required this.password,
    this.email,
    this.tls = true,
    this.network = TransportNetwork.tcp,
    this.wsPath,
    this.wsHost,
    this.wsHeaders,
    this.grpcServiceName,
    this.sni,
    this.fingerprint,
    this.alpn,
    this.allowInsecure = false,
    this.pinnedPeerCertSha256,
    this.verifyPeerCertByName,
  });

  factory TrojanConfig.fromJson(Map<String, dynamic> json) => TrojanConfig(
    address: json['address'] as String,
    port: json['port'] as int,
    password: json['password'] as String,
    email: json['email'] as String?,
    tls: json['tls'] as bool? ?? true,
    network: TransportNetwork.values.byName(
      json['network'] as String? ?? 'tcp',
    ),
    wsPath: json['wsPath'] as String?,
    wsHost: json['wsHost'] as String?,
    wsHeaders: json['wsHeaders'] as Map<String, dynamic>?,
    grpcServiceName: json['grpcServiceName'] as String?,
    sni: json['sni'] as String?,
    fingerprint: json['fingerprint'] as String?,
    alpn: (json['alpn'] as List?)?.cast<String>(),
    allowInsecure: json['allowInsecure'] as bool? ?? false,
    pinnedPeerCertSha256: json['pinnedPeerCertSha256'] as String?,
    verifyPeerCertByName: json['verifyPeerCertByName'] as String?,
  );

  @override
  Map<String, dynamic> toJson() => {
    'protocol': 'trojan',
    'address': address,
    'port': port,
    'password': password,
    if (email != null) 'email': email,
    'tls': tls,
    'network': network.name,
    if (wsPath != null) 'wsPath': wsPath,
    if (wsHost != null) 'wsHost': wsHost,
    if (wsHeaders != null) 'wsHeaders': wsHeaders,
    if (grpcServiceName != null) 'grpcServiceName': grpcServiceName,
    ...tlsToJson(),
  };
}

/// Shadowsocks (xray-native). Без TLS, транспорт не настраивается.
class ShadowsocksConfig extends ServerConfig {
  @override
  final String address;
  @override
  final int port;
  final String method;
  final String password;
  final String? email;

  const ShadowsocksConfig({
    required this.address,
    required this.port,
    required this.method,
    required this.password,
    this.email,
  });

  factory ShadowsocksConfig.fromJson(Map<String, dynamic> json) =>
      ShadowsocksConfig(
        address: json['address'] as String,
        port: json['port'] as int,
        method: json['method'] as String,
        password: json['password'] as String,
        email: json['email'] as String?,
      );

  @override
  Map<String, dynamic> toJson() => {
    'protocol': 'shadowsocks',
    'address': address,
    'port': port,
    'method': method,
    'password': password,
    if (email != null) 'email': email,
  };
}

/// An upstream SOCKS5 or HTTP CONNECT proxy configured in Xray.
class ForwardProxyConfig extends ServerConfig {
  @override
  final String address;
  @override
  final int port;
  final bool socks;
  final String? username;
  final String? password;
  final bool tls;
  final String? serverName;

  const ForwardProxyConfig({
    required this.address,
    required this.port,
    required this.socks,
    this.username,
    this.password,
    this.tls = false,
    this.serverName,
  });

  factory ForwardProxyConfig.fromJson(Map<String, dynamic> json) =>
      ForwardProxyConfig(
        address: json['address'] as String,
        port: json['port'] as int,
        socks: json['protocol'] == 'socks',
        username: json['username'] as String?,
        password: json['password'] as String?,
        tls: json['tls'] as bool? ?? false,
        serverName: json['serverName'] as String?,
      );

  @override
  Map<String, dynamic> toJson() => {
    'protocol': socks ? 'socks' : 'http',
    'address': address,
    'port': port,
    'username': ?username,
    'password': ?password,
    if (tls) 'tls': true,
    'serverName': ?serverName,
  };
}
