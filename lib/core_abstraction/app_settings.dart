import 'connection_session.dart';
import 'dns_resolver.dart';
import 'home_tile_config.dart';
import 'tun_application_routing.dart';

/// Тема оформления — `system` следует настройке ОС, см. [AppSettings].
enum AppThemeMode { system, light, dark }

/// Язык интерфейса — `system` следует локали ОС, см. [AppSettings].
enum AppLanguage { system, ru, en }

/// Фон главного экрана подключения (за карточкой Off/Proxy/TUN).
/// `simpleGradient`/`colorBends`/`galaxy` — шейдерные фоны, см.
/// ROADMAP.md, "Фон — шейдерные эффекты". `customVideo` — свой видеофайл
/// юзера (путь к копии — `AppSettings.customVideoPath`), см.
/// `video_background.dart`. `customImage` — статичная картинка пользователя,
/// всегда кадрируется по `BoxFit.cover` под доступное окно.
enum HomeBackground {
  none,
  globe,
  simpleGradient,
  colorBends,
  galaxy,
  customVideo,
  customImage,
}

/// Способ проверки пинга сервера — как в Happ: через локальный
/// прокси-порт xray (реальная задержка "как будет ощущаться"), напрямую по
/// TCP до `address:port` сервера (без ядра), или ICMP-эхо.
///
/// `viaProxy` — HTTP GET через временный xray-инбаунд ("via Proxy GET"),
/// `viaProxyHead` — то же, но HTTP HEAD ("via Proxy HEAD"): как в Happ,
/// HEAD обычно чуть быстрее GET, потому что тело ответа не читается.
enum PingMode { viaProxy, viaProxyHead, tcp, icmp }

/// Стиль замера "via Proxy" — как в Happ. Берётся лучший результат из
/// двух выполненных запросов:
///
/// - `double` — запросы отправляются в рамках одной сессии ядра с
///   отключённым Keep-Alive. Второй запрос выполняется быстрее за счёт
///   кэширования DNS.
/// - `keepalive` — запросы отправляются в рамках одной сессии ядра и
///   одного инстанса транспорта. Второй запрос замеряет чистую скорость
///   ответа через уже установленное TLS-соединение.
enum ViaProxyPingStyle { double, keepalive }

/// Как показывать результат пинга в списке серверов — как в Happ:
/// цветной иконкой-индикатором или числом в миллисекундах.
enum PingResultDisplay { icon, number }

/// Цвет иконок пинга/статуса в списке серверов — цветные (зелёный/жёлтый/
/// красный по скорости) или монохромные, в цвет основного текста.
enum IconColorStyle { colored, mono }

/// Стиль иконок приложения.
enum IconStyle { system, material, cupertino, fluent, custom }

/// Стиль окна приложения.
enum WindowStyle { system, native, custom, iphone, compact, tablet, wide }

/// Источник пинга — локально или через удалённый endpoint.
/// `local` — пинг с текущей машины.
/// `remote:<server_id>` — пинг через указанный сервер VPN (требует поддержки
/// на стороне endpoint'а, например, через API).
enum PingSource { local, remote }

extension PingSourceParsing on String {
  PingSource toPingSource() {
    if (startsWith('remote:')) return PingSource.remote;
    return PingSource.local;
  }

  String get remoteServerId {
    if (startsWith('remote:')) return substring(7);
    return '';
  }
}

/// Какое ядро отвечает за TUN-адаптер/маршруты — не то же самое, что
/// протокольное ядро (VLESS/Hysteria2 всегда говорит xray, см.
/// `lib/engines/singbox/tun_bridge_engine.dart`). Пока единственный
/// вариант — sing-box, но точка расширения сделана явной специально: enum,
/// а не хардкод, чтобы второй вариант добавлялся без переписывания
/// контроллера подключения.
enum TunCoreType { singBox }

/// Уровень привилегий автозапуска при входе в Windows — см. ROADMAP.md,
/// трек 24. `standard` — обычный реестровый `HKCU\...\Run` (не требует
/// прав администратора). `elevated` — Windows не даёт элевейтить процесс,
/// запущенный из `Run`, без интерактивного UAC на каждый вход, поэтому это
/// отдельный механизм — Scheduled Task с "Run with highest privileges" (см.
/// `windows_autostart.dart`), нужен для автозапуска в TUN-режиме
/// (`AppSettings.autoConnectMode`), раз TUN сам требует прав администратора.
enum AppAutoStartPrivilege { none, standard, elevated }

/// Подробность логов ядер. Значения общие для xray и sing-box, хотя называют
/// они их по-разному — маппинг в [CoreLogLevel.singBoxName]/[xrayName].
///
/// `debug` осмысленно держать под рукой, а не только в исходниках: почти вся
/// диагностика TUN-режима (что с чем не соединилось, куда ушёл резолв, сколько
/// жило соединение) видна только на нём, а на `warn` ядро про обычный трафик
/// молчит вовсе. Платой идёт объём — счёт идёт на сотни килобайт за минуты.
enum CoreLogLevel { error, warn, info, debug }

extension CoreLogLevelNames on CoreLogLevel {
  String get singBoxName => name;

  /// xray называет этот уровень `warning`, остальные совпадают.
  String get xrayName => this == CoreLogLevel.warn ? 'warning' : name;
}

const _defaultPingTestUrl = 'https://www.gstatic.com/generate_204';

/// DNS по умолчанию для TUN-режима. Обращение к нему идёт по IP (резолвить
/// сам резолвер было бы замкнутым кругом), а DoT поверх этого держится на том,
/// что сертификат `dns.google` выписан в том числе на 8.8.8.8 — у
/// произвольного провайдера так может и не быть, см.
/// `singbox_config_mapper.dart`.
const defaultTunDnsServer = '8.8.8.8';

/// URL по умолчанию для geoip/geosite — см. `lib/engines/geo_assets.dart` и
/// ROADMAP.md, трек 20. Продублировано тут (а не импортировано оттуда) —
/// `app_settings.dart` часть `core_abstraction/`, не должна тянуть зависимость
/// на `lib/engines/`.
const defaultGeoipUrl =
    'https://github.com/Loyalsoldier/v2ray-rules-dat/releases/latest/download/geoip.dat';
const defaultGeositeUrl =
    'https://github.com/Loyalsoldier/v2ray-rules-dat/releases/latest/download/geosite.dat';

const defaultServerPanelWidth = 260.0;

/// Build-time public update origin. Never read an executable publisher from
/// imported settings; changing it requires a new application build.
const defaultUpdateRepository = String.fromEnvironment(
  'NN4K_UPDATE_REPOSITORY',
  defaultValue: 'maksoon4k/nn4kvpn',
);

/// Настройки приложения — отдельно от [CoreConfig] (серверы/подписки):
/// это предпочтения интерфейса и поведения, не часть профиля, которым можно
/// было бы поделиться. Хранятся в своём файле, см. `app_settings_storage.dart`.
class AppSettings {
  final AppThemeMode themeMode;
  final AppLanguage language;
  final HomeBackground homeBackground;

  /// Пресет акцентного цвета интерфейса (`lib/features/settings/
  /// theme_customization.dart`) — id из [accentThemePresets] или
  /// `graphite` (дефолт, фирменная нейтральная палитра без акцента).
  final String accentPreset;

  /// Свой акцентный цвет в hex (`#RRGGBB` или `#AARRGGBB`). Непустое
  /// значение перекрывает [accentPreset]. Пустая строка — "не задан".
  final String customAccentColor;

  /// Путь к сохранённой копии пользовательской темы токенов (CSS-подобный
  /// JSON с цветами интерфейса, см. `theme_tokens_storage.dart`).
  /// `null` — пользовательская тема не задана.
  final String? customThemePath;

  /// Список имён сохранённых кастомных тем для быстрого выбора в селекторе режима темы.
  final List<String> customThemeNames;

  /// Стиль иконок приложения.
  final IconStyle iconStyle;

  /// Стиль окна приложения.
  final WindowStyle windowStyle;

  final PingMode pingMode;
  final String pingTestUrl;

  /// Стиль замера для режимов "via Proxy" — см. [ViaProxyPingStyle].
  final ViaProxyPingStyle pingViaProxyStyle;

  /// Отображение результата пинга в списке серверов — см.
  /// [PingResultDisplay].
  final PingResultDisplay pingResultDisplay;

  /// Цвет иконок пинга/статуса — см. [IconColorStyle].
  final IconColorStyle iconColorStyle;

  /// Источник пинга — локально или через удалённый endpoint.
  final PingSource pingSource;

  /// ID сервера для удалённого пинга (если pingSource == PingSource.remote).
  final String pingRemoteServerId;

  final bool pingAllOnStartup;
  final bool autoGroupSubscriptions;
  final bool showSubscriptionFolders;
  final double serverPanelWidth;
  final AppAutoStartPrivilege autoStartPrivilege;

  /// Показывать окно при автозапуске — `false` (дефолт) означает окно
  /// остаётся скрытым, приложение доступно только через трей (см.
  /// ROADMAP.md, трек 24). Актуально только при `autoStartPrivilege !=
  /// none` — сам по себе флаг ни на что не влияет.
  final bool autoStartShowWindow;

  /// Автоматически подключаться к последнему выбранному серверу
  /// (`lastSelectedServerId`, трек 9) после запуска — не привязано к
  /// автозапуску: работает и при обычном ручном запуске приложения.
  final bool autoConnectOnStartup;

  /// Режим для автоподключения — `tun` реально используется, только если
  /// `autoStartPrivilege == elevated` (TUN требует прав администратора);
  /// UI (`settings_page.dart`) ограничивает выбор соответственно, а
  /// `connection_screen.dart` дополнительно подстраховывается на рантайме
  /// (`isRunningElevated()`), откатываясь на `proxy`, если элевейтед-задача
  /// автозапуска почему-то не сработала.
  final ConnectionMode autoConnectMode;

  /// Системные Windows-уведомления при подключении/отключении/ошибке (см.
  /// ROADMAP.md, трек 25) — `true` по умолчанию, это и есть сама фича, не
  /// скрытая опция; тумблер даёт отключить, если мешают.
  final bool showNotifications;

  final TunCoreType tunCoreType;
  final TunApplicationRouting tunApplicationRouting;

  /// Апстрим-резолвер TUN-режима. В Proxy-режиме не используется намеренно:
  /// там xray домены вообще не резолвит, а отдаёт их серверу, который и
  /// резолвит на своей стороне — настройка «DNS для прокси» была бы ручкой,
  /// которая ни на что не влияет.
  final String tunDnsServer;

  /// Optional, measured backup from the same DNS provider. Empty for legacy
  /// single-resolver settings. Both addresses continue to use verified DoT.
  final String tunDnsSecondaryServer;

  /// Кастомный DNS-сервер для TUN-режима (вводится вручную, если нужно переопределить).
  /// Пустая строка — использовать автоматически определённый/системный.
  final String tunCustomDnsServer;
  final CoreLogLevel coreLogLevel;

  /// Enabled protocols for the connection.
  final List<String> enabledProtocols;

  /// Кастомные ссылки на `geoip.dat`/`geosite.dat` — см. ROADMAP.md, трек 20.
  /// По умолчанию — тот же апстрим, что раньше неявно ехал внутри
  /// `Xray-windows-64.zip`.
  final String geoipUrl;
  final String geositeUrl;

  /// Id последнего выбранного сервера (`ServerLeaf.id`) — предпочтение этой
  /// машины, не часть Magic JSON-профиля, которым можно поделиться (см.
  /// ROADMAP.md, трек 9). Восстанавливается на старте, но только если id ещё
  /// существует в текущем дереве — сервер могли удалить из подписки между
  /// запусками.
  final String? lastSelectedServerId;

  /// Путь к скопированному видеофайлу для `HomeBackground.customVideo` —
  /// абсолютный путь внутри аппдаты (`video_background_storage.dart`), не
  /// оригинальный путь, который выбрал юзер (тот может быть на съёмном
  /// диске/временной папке и исчезнуть). `null`, если файл ещё не выбран —
  /// тогда `customVideo` в UI ведёт себя как `none`.
  final String? customVideoPath;

  /// Путь к копии пользовательской картинки для [HomeBackground.customImage].
  final String? customImagePath;

  /// Первый запуск показывает онбординг (`lib/features/onboarding/`) вместо
  /// `ConnectionScreen` — см. `main.dart`. Дефолт этого поля НАРОЧНО разный
  /// между конструктором (`false`) и `fromJson` (`true`, см. ниже): если
  /// одинаково завести `false` и там, и там, все уже существующие установки
  /// (settings.json уже на диске у пользователей версии 1.1.0) увидят
  /// онбординг из ниоткуда при обновлении — конструктор используется только
  /// когда файла ещё вовсе не было (реально первый запуск), а `fromJson` —
  /// когда файл есть, но поля в нём нет (апгрейд с версии до онбординга).
  final bool onboardingCompleted;

  /// Id активного пресета роутинга (`CoreConfig.routingPresets`) — локальное
  /// предпочтение машины, как [lastSelectedServerId], не часть Magic JSON
  /// профиля. `null` — специальный пресет "Роутинг сервера": каждый сервер
  /// использует свой `ServerLeaf.routingRules` как раньше (дефолт,
  /// воспроизводит поведение до реворка роутинга на пресеты).
  final String? activeRoutingPresetId;

  /// Раскладка плиток главного экрана (`HomeTileGrid`,
  /// `lib/features/connection/home_tiles/`) — порядок в списке = порядок в
  /// сетке (flow-раскладка, без явных col/row координат). Дефолт
  /// [defaultHomeTiles] воспроизводит вид до появления кастомизации 1:1.
  final List<HomeTileConfig> homeTiles;

  final bool checkForUpdatesOnStartup;
  final bool autoInstallUpdates;

  /// Открывать YouTube внутри приложения (встроенный вебвью) вместо
  /// системного браузера. `true` по умолчанию — как в Happ.
  final bool youtubeInApp;

  /// Включить скрытые пасхалки и экспериментальные фичи.
  final bool enableEasterEggs;

  const AppSettings({
    this.themeMode = AppThemeMode.dark,
    this.language = AppLanguage.system,
    this.homeBackground = HomeBackground.galaxy,
    this.accentPreset = 'graphite',
    this.customAccentColor = '',
    this.customThemePath,
    this.customThemeNames = const [],
    this.iconStyle = IconStyle.system,
    this.windowStyle = WindowStyle.custom,
    this.pingMode = PingMode.viaProxy,
    this.pingTestUrl = _defaultPingTestUrl,
    this.pingViaProxyStyle = ViaProxyPingStyle.double,
    this.pingResultDisplay = PingResultDisplay.icon,
    this.iconColorStyle = IconColorStyle.colored,
    this.pingSource = PingSource.local,
    this.pingRemoteServerId = '',
    this.pingAllOnStartup = false,
    this.autoGroupSubscriptions = false,
    this.showSubscriptionFolders = false,
    this.serverPanelWidth = defaultServerPanelWidth,
    this.autoStartPrivilege = AppAutoStartPrivilege.none,
    this.autoStartShowWindow = false,
    this.autoConnectOnStartup = false,
    this.autoConnectMode = ConnectionMode.proxy,
    this.showNotifications = true,
    this.tunCoreType = TunCoreType.singBox,
    this.tunApplicationRouting = const TunApplicationRouting(),
    this.tunDnsServer = defaultTunDnsServer,
    this.tunDnsSecondaryServer = '',
    this.tunCustomDnsServer = '',
    this.enabledProtocols = const ['vless', 'hysteria2', 'grpc', 'xhttp'],
    this.coreLogLevel = CoreLogLevel.warn,
    this.geoipUrl = defaultGeoipUrl,
    this.geositeUrl = defaultGeositeUrl,
    this.lastSelectedServerId,
    this.customVideoPath,
    this.customImagePath,
    this.onboardingCompleted = false,
    this.activeRoutingPresetId,
    this.homeTiles = defaultHomeTiles,
    this.checkForUpdatesOnStartup = true,
    this.autoInstallUpdates = false,
    this.youtubeInApp = true,
    this.enableEasterEggs = true,
  });

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    themeMode: _enumFromJson(
      AppThemeMode.values,
      json['themeMode'],
      AppThemeMode.dark,
    ),
    language: _enumFromJson(
      AppLanguage.values,
      json['language'],
      AppLanguage.system,
    ),
    homeBackground: _enumFromJson(
      HomeBackground.values,
      json['homeBackground'],
      HomeBackground.galaxy,
    ),
    accentPreset: json['accentPreset'] as String? ?? 'graphite',
    customAccentColor: json['customAccentColor'] as String? ?? '',
    customThemePath: json['customThemePath'] as String?,
    customThemeNames: (json['customThemeNames'] as List?)?.cast<String>() ?? [],
    iconStyle: _enumFromJson(
      IconStyle.values,
      json['iconStyle'],
      IconStyle.system,
    ),
    windowStyle: _enumFromJson(
      WindowStyle.values,
      json['windowStyle'],
      WindowStyle.custom,
    ),
    pingMode: _enumFromJson(
      PingMode.values,
      json['pingMode'],
      PingMode.viaProxy,
    ),
    pingTestUrl: json['pingTestUrl'] as String? ?? _defaultPingTestUrl,
    pingViaProxyStyle: _enumFromJson(
      ViaProxyPingStyle.values,
      json['pingViaProxyStyle'],
      ViaProxyPingStyle.double,
    ),
    pingResultDisplay: _enumFromJson(
      PingResultDisplay.values,
      json['pingResultDisplay'],
      PingResultDisplay.icon,
    ),
    iconColorStyle: _enumFromJson(
      IconColorStyle.values,
      json['iconColorStyle'],
      IconColorStyle.colored,
    ),
    pingSource: _enumFromJson(
      PingSource.values,
      json['pingSource'],
      PingSource.local,
    ),
    pingRemoteServerId: json['pingRemoteServerId'] as String? ?? '',
    pingAllOnStartup: json['pingAllOnStartup'] as bool? ?? false,
    autoGroupSubscriptions: json['autoGroupSubscriptions'] as bool? ?? false,
    showSubscriptionFolders: json['showSubscriptionFolders'] == true,
    serverPanelWidth:
        (json['serverPanelWidth'] as num?)?.toDouble() ??
        defaultServerPanelWidth,
    autoStartPrivilege: json['autoStartPrivilege'] != null
        ? _enumFromJson(
            AppAutoStartPrivilege.values,
            json['autoStartPrivilege'],
            AppAutoStartPrivilege.none,
          )
        // Апгрейд с версии до этого трека — старое булево поле означало
        // именно обычный (non-elevated) автозапуск, elevated тогда не
        // существовал вовсе.
        : ((json['autoStartOnBoot'] as bool?) == true
              ? AppAutoStartPrivilege.standard
              : AppAutoStartPrivilege.none),
    autoStartShowWindow: json['autoStartShowWindow'] as bool? ?? false,
    autoConnectOnStartup: json['autoConnectOnStartup'] as bool? ?? false,
    autoConnectMode: _enumFromJson(
      ConnectionMode.values,
      json['autoConnectMode'],
      ConnectionMode.proxy,
    ),
    showNotifications: json['showNotifications'] as bool? ?? true,
    tunCoreType: _enumFromJson(
      TunCoreType.values,
      json['tunCoreType'],
      TunCoreType.singBox,
    ),
    tunDnsServer: json['tunDnsServer'] as String? ?? defaultTunDnsServer,
    tunApplicationRouting: TunApplicationRouting.restore(
      json['tunApplicationRouting'],
    ),
    tunDnsSecondaryServer: _restoredDnsBackup(json),
    coreLogLevel: _enumFromJson(
      CoreLogLevel.values,
      json['coreLogLevel'],
      CoreLogLevel.warn,
    ),
    geoipUrl: json['geoipUrl'] as String? ?? defaultGeoipUrl,
    geositeUrl: json['geositeUrl'] as String? ?? defaultGeositeUrl,
    lastSelectedServerId: json['lastSelectedServerId'] as String?,
    customVideoPath: json['customVideoPath'] as String?,
    customImagePath: json['customImagePath'] as String?,
    // ?? true, не ?? false — см. комментарий у поля: отсутствие ключа тут
    // значит "апгрейд с версии, где онбординга не было", а не "первый
    // запуск" (тот идёт через конструктор напрямую, когда файла нет вовсе).
    onboardingCompleted: json['onboardingCompleted'] as bool? ?? true,
    activeRoutingPresetId: json['activeRoutingPresetId'] as String?,
    homeTiles: json['homeTiles'] == null
        ? defaultHomeTiles
        : (json['homeTiles'] as List)
              .map((t) => HomeTileConfig.fromJson(t as Map<String, dynamic>))
              .toList(),
    // Legacy updateRepository/token fields are deliberately ignored. Public
    // updates are pinned by the build, not configurable through this JSON.
    checkForUpdatesOnStartup: json['checkForUpdatesOnStartup'] as bool? ?? true,
    // A saved opt-in is valid only for the publisher the user approved. In
    // older releases that identity was updateRepository; it is no longer an
    // editable setting. A different build-time publisher requires new consent.
    autoInstallUpdates:
        json['autoInstallUpdates'] == true && _updateConsentMatches(json),
    youtubeInApp: json['youtubeInApp'] as bool? ?? true,
    enableEasterEggs: json['enableEasterEggs'] as bool? ?? true,
  );

  Map<String, dynamic> toJson() => {
    'themeMode': themeMode.name,
    'accentPreset': accentPreset,
    'customAccentColor': customAccentColor,
    if (customThemePath != null) 'customThemePath': customThemePath,
    'language': language.name,
    'homeBackground': homeBackground.name,
    'pingMode': pingMode.name,
    'pingTestUrl': pingTestUrl,
    'pingViaProxyStyle': pingViaProxyStyle.name,
    'pingResultDisplay': pingResultDisplay.name,
    'iconColorStyle': iconColorStyle.name,
    'pingSource': pingSource.name,
    'pingRemoteServerId': pingRemoteServerId,
    'pingAllOnStartup': pingAllOnStartup,
    'autoGroupSubscriptions': autoGroupSubscriptions,
    'showSubscriptionFolders': showSubscriptionFolders,
    'serverPanelWidth': serverPanelWidth,
    'autoStartPrivilege': autoStartPrivilege.name,
    'autoStartShowWindow': autoStartShowWindow,
    'autoConnectOnStartup': autoConnectOnStartup,
    'autoConnectMode': autoConnectMode.name,
    'showNotifications': showNotifications,
    'tunCoreType': tunCoreType.name,
    'tunApplicationRouting': tunApplicationRouting.toJson(),
    'tunDnsServer': tunDnsServer,
    if (tunDnsSecondaryServer.isNotEmpty)
      'tunDnsSecondaryServer': tunDnsSecondaryServer,
    if (tunCustomDnsServer.isNotEmpty) 'tunCustomDnsServer': tunCustomDnsServer,
    'coreLogLevel': coreLogLevel.name,
    'geoipUrl': geoipUrl,
    'geositeUrl': geositeUrl,
    if (lastSelectedServerId != null)
      'lastSelectedServerId': lastSelectedServerId,
    if (customVideoPath != null) 'customVideoPath': customVideoPath,
    if (customImagePath != null) 'customImagePath': customImagePath,
    'onboardingCompleted': onboardingCompleted,
    if (activeRoutingPresetId != null)
      'activeRoutingPresetId': activeRoutingPresetId,
    'homeTiles': homeTiles.map((t) => t.toJson()).toList(),
    'checkForUpdatesOnStartup': checkForUpdatesOnStartup,
    'autoInstallUpdates': autoInstallUpdates,
    'autoInstallUpdateOrigin': defaultUpdateRepository,
    'youtubeInApp': youtubeInApp,
    'enableEasterEggs': enableEasterEggs,
    'customThemeNames': customThemeNames,
    'iconStyle': iconStyle.name,
    'windowStyle': windowStyle.name,
    'enabledProtocols': enabledProtocols,
  };

  AppSettings copyWith({
    AppThemeMode? themeMode,
    AppLanguage? language,
    HomeBackground? homeBackground,
    String? accentPreset,
    String? customAccentColor,
    String? customThemePath,
    bool clearCustomThemePath = false,
    List<String>? customThemeNames,
    IconStyle? iconStyle,
    WindowStyle? windowStyle,
    PingMode? pingMode,
    String? pingTestUrl,
    ViaProxyPingStyle? pingViaProxyStyle,
    PingResultDisplay? pingResultDisplay,
    IconColorStyle? iconColorStyle,
    bool? pingAllOnStartup,
    PingSource? pingSource,
    String? pingRemoteServerId,
    bool? autoGroupSubscriptions,
    bool? showSubscriptionFolders,
    double? serverPanelWidth,
    AppAutoStartPrivilege? autoStartPrivilege,
    bool? autoStartShowWindow,
    bool? autoConnectOnStartup,
    ConnectionMode? autoConnectMode,
    bool? showNotifications,
    TunCoreType? tunCoreType,
    TunApplicationRouting? tunApplicationRouting,
    String? tunDnsServer,
    String? tunDnsSecondaryServer,
    String? tunCustomDnsServer,
    List<String>? enabledProtocols,
    CoreLogLevel? coreLogLevel,
    String? geoipUrl,
    String? geositeUrl,
    String? lastSelectedServerId,
    String? customVideoPath,
    String? customImagePath,
    bool clearCustomVideoPath = false,
    bool clearCustomImagePath = false,
    bool? onboardingCompleted,
    String? activeRoutingPresetId,
    bool clearActiveRoutingPresetId = false,
    List<HomeTileConfig>? homeTiles,
    bool? checkForUpdatesOnStartup,
    bool? autoInstallUpdates,
    bool? youtubeInApp,
    bool? enableEasterEggs,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      language: language ?? this.language,
      homeBackground: homeBackground ?? this.homeBackground,
      accentPreset: accentPreset ?? this.accentPreset,
      customAccentColor: customAccentColor ?? this.customAccentColor,
      customThemePath: clearCustomThemePath
          ? null
          : customThemePath ?? this.customThemePath,
      customThemeNames: customThemeNames ?? this.customThemeNames,
      iconStyle: iconStyle ?? this.iconStyle,
      windowStyle: windowStyle ?? this.windowStyle,
      pingMode: pingMode ?? this.pingMode,
      pingTestUrl: pingTestUrl ?? this.pingTestUrl,
      pingViaProxyStyle: pingViaProxyStyle ?? this.pingViaProxyStyle,
      pingResultDisplay: pingResultDisplay ?? this.pingResultDisplay,
      iconColorStyle: iconColorStyle ?? this.iconColorStyle,
      pingSource: pingSource ?? this.pingSource,
      pingRemoteServerId: pingRemoteServerId ?? this.pingRemoteServerId,
      pingAllOnStartup: pingAllOnStartup ?? this.pingAllOnStartup,
      autoGroupSubscriptions:
          autoGroupSubscriptions ?? this.autoGroupSubscriptions,
      showSubscriptionFolders:
          showSubscriptionFolders ?? this.showSubscriptionFolders,
      serverPanelWidth: serverPanelWidth ?? this.serverPanelWidth,
      autoStartPrivilege: autoStartPrivilege ?? this.autoStartPrivilege,
      autoStartShowWindow: autoStartShowWindow ?? this.autoStartShowWindow,
      autoConnectOnStartup: autoConnectOnStartup ?? this.autoConnectOnStartup,
      autoConnectMode: autoConnectMode ?? this.autoConnectMode,
      showNotifications: showNotifications ?? this.showNotifications,
      tunCoreType: tunCoreType ?? this.tunCoreType,
      tunApplicationRouting:
          tunApplicationRouting ?? this.tunApplicationRouting,
      tunDnsServer: tunDnsServer ?? this.tunDnsServer,
      tunDnsSecondaryServer:
          tunDnsSecondaryServer ??
          (tunDnsServer != null && tunDnsServer != this.tunDnsServer
              ? ''
              : this.tunDnsSecondaryServer),
      tunCustomDnsServer: tunCustomDnsServer ?? this.tunCustomDnsServer,
      enabledProtocols: enabledProtocols ?? this.enabledProtocols,
      coreLogLevel: coreLogLevel ?? this.coreLogLevel,
      geoipUrl: geoipUrl ?? this.geoipUrl,
      geositeUrl: geositeUrl ?? this.geositeUrl,
      lastSelectedServerId: lastSelectedServerId ?? this.lastSelectedServerId,
      customVideoPath: clearCustomVideoPath
          ? null
          : (customVideoPath ?? this.customVideoPath),
      customImagePath: clearCustomImagePath
          ? null
          : (customImagePath ?? this.customImagePath),
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      activeRoutingPresetId: clearActiveRoutingPresetId
          ? null
          : (activeRoutingPresetId ?? this.activeRoutingPresetId),
      homeTiles: homeTiles ?? this.homeTiles,
      checkForUpdatesOnStartup:
          checkForUpdatesOnStartup ?? this.checkForUpdatesOnStartup,
      autoInstallUpdates: autoInstallUpdates ?? this.autoInstallUpdates,
      youtubeInApp: youtubeInApp ?? this.youtubeInApp,
      enableEasterEggs: enableEasterEggs ?? this.enableEasterEggs,
    );
  }
}

bool _updateConsentMatches(Map<String, dynamic> json) {
  final origin = json['autoInstallUpdateOrigin'] ?? json['updateRepository'];
  return origin is String &&
      origin.trim().toLowerCase() == defaultUpdateRepository.toLowerCase();
}

String _restoredDnsBackup(Map<String, dynamic> json) {
  final primary = json['tunDnsServer'] ?? defaultTunDnsServer;
  final secondary = json['tunDnsSecondaryServer'];
  return primary is String &&
          secondary is String &&
          dnsAddressesShareProvider(primary, secondary)
      ? secondary
      : '';
}

T _enumFromJson<T extends Enum>(List<T> values, Object? raw, T fallback) {
  if (raw is! String) return fallback;
  for (final value in values) {
    if (value.name == raw) return value;
  }
  return fallback;
}
