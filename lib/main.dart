import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import 'app/app_title_bar.dart';
import 'app/connection_notifications.dart';
import 'app/deep_link.dart';
import 'app/notifications.dart';
import 'app/single_instance.dart';
import 'app/tray.dart';
import 'core_abstraction/app_settings.dart';
import 'core_abstraction/app_settings_provider.dart';
import 'features/connection/connection_screen.dart';
import 'features/onboarding/onboarding_flow.dart';
import 'features/servers/clipboard_import_hotkey.dart';
import 'features/servers/server_icon.dart';
import 'features/servers/import_subscription_sheet.dart';
import 'features/settings/settings_page.dart';
import 'features/settings/theme_customization.dart';
import 'features/updates/automatic_update_scheduler.dart';
import 'features/updates/app_update_controller.dart';
import 'l10n/app_locale.dart';
import 'widgets/port_ui/port_ui.dart';

final _navigatorKey = GlobalKey<NavigatorState>();

/// Размеры для «нетрадиционных» стилей окна.
Size _windowSizeFor(WindowStyle style) => switch (style) {
  WindowStyle.iphone => const Size(390, 780),
  WindowStyle.compact => const Size(520, 560),
  WindowStyle.tablet => const Size(768, 1024),
  WindowStyle.wide => const Size(1280, 720),
  _ => const Size(960, 620),
};

/// Применяет выбранный стиль окна: заголовок + размер.
/// [WindowStyle.custom] и «гаджетные» стили — скрытый системный заголовок и
/// наш AppTitleBar; [WindowStyle.native]/[WindowStyle.system] — рамка ОС.
Future<void> applyWindowStyle(WindowStyle style) async {
  if (!Platform.isWindows && !Platform.isMacOS) return;
  try {
    final custom = style == WindowStyle.custom ||
        style == WindowStyle.iphone ||
        style == WindowStyle.compact ||
        style == WindowStyle.tablet ||
        style == WindowStyle.wide;
    await windowManager.setTitleBarStyle(
      custom ? TitleBarStyle.hidden : TitleBarStyle.normal,
    );
    if (style == WindowStyle.iphone ||
        style == WindowStyle.compact ||
        style == WindowStyle.tablet ||
        style == WindowStyle.wide) {
      final size = _windowSizeFor(style);
      await windowManager.setMinimumSize(const Size(320, 480));
      await windowManager.setSize(size);
      await windowManager.center();
    }
  } catch (_) {
    // Платформа не поддерживает смену стиля на лету — оставляем как есть.
  }
}

void main(List<String> args) async {
  // Android-ветка ниже дёргает platform channel (см. deep_link.dart) —
  // должно случиться после ensureInitialized(), поэтому он теперь первым
  // делом, а не после разбора Windows-аргументов, как было раньше (там это
  // было не важно — extractFluxDeepLinkFromArgs/acquireSingleInstance это
  // голый dart:io, без Flutter-биндингов).
  WidgetsFlutterBinding.ensureInitialized();

  // Smoke tests use isolated APPDATA and never register URI handlers, start
  // background updates or create a second instance of an installed VPN client.
  final safeStart = args.contains('--safe-start');

  String? initialDeepLink;
  Stream<String> incomingDeepLinks = const Stream.empty();

  if (Platform.isAndroid || Platform.isMacOS) {
    // Android: одна Activity с launchMode="singleTop" (AndroidManifest.xml).
    // macOS: LSMultipleInstancesProhibited (Info.plist) — тоже один процесс.
    // Ни там, ни там нет Windows-style второго процесса/loopback-IPC, ОС
    // сама переиспользует уже запущенный процесс для повторных ссылок и
    // присылает их через platform channel (см. `deep_link.dart`), а не argv.
    initialDeepLink = await nativeInitialDeepLink();
    incomingDeepLinks = nativeDeepLinkStream;
  } else if (!safeStart) {
    // Windows передаёт зарегистрированный `flux://...` URL как аргумент
    // командной строки — как при первом запуске, так и при повторном клике по
    // ссылке, пока приложение уже открыто (тогда ОС просто стартует второй
    // процесс, который должен переслать ссылку первому и сразу выйти).
    initialDeepLink = extractFluxDeepLinkFromArgs(args);
    final instance = await acquireSingleInstance(deepLink: initialDeepLink);
    if (instance is SecondaryInstance) {
      exit(0);
    }
    incomingDeepLinks = (instance as PrimaryInstance).incomingDeepLinks;
  }
  // Автозапуск при старте передаёт этот флаг (см. `autostart.dart`), чтобы не
  // мозолить окном при входе в систему — окно остаётся скрытым, доступно
  // через иконку в трее.
  final startMinimized = args.contains('--minimized');

  // window_manager/tray_manager have no Android implementation — calling
  // them there throws MissingPluginException. Was unguarded here (unlike
  // tray.dart/deep_link.dart, which already self-guard), so on Android the
  // unhandled exception from ensureInitialized() aborted main() before
  // runApp() ever ran — black screen, nothing else wrong.
  if (Platform.isWindows || Platform.isMacOS) {
    await windowManager.ensureInitialized();
    // Регистрация flux:// в реестре нужна только на Windows — на macOS это
    // декларативно (Info.plist, CFBundleURLTypes), функция сама no-op там.
    if (!safeStart) registerFluxUriProtocolIfNeeded();
  }

  // Стартовый size — дефолт для десктопа, не трогаем. minimumSize снижен
  // против прежних 760×480, чтобы окно можно было вручную ужать до
  // мобильных пропорций и проверить адаптивную раскладку прямо на Windows
  // resize'ом — см. ROADMAP.md, трек 16.
  // Явный контейнер (вместо неявного из голого ProviderScope) — обработчики
  // кликов по иконке трея (`tray.dart`) живут вне дерева виджетов и не
  // могут получить WidgetRef, но могут читать/писать через этот же
  // контейнер.
  final container = ProviderContainer();

  // Стиль окна читается до запуска — иначе первый кадр мигнёт не тем
  // заголовком. `custom` = скрытый системный + наш AppTitleBar, остальные
  // варианты = нативная рамка ОС.
  final initialWindowStyle = container.read(appSettingsProvider).windowStyle;
  final initialSize = _windowSizeFor(initialWindowStyle);
  final windowOptions = WindowOptions(
    size: initialSize,
    minimumSize: Size(320, 480),
    center: true,
    titleBarStyle: initialWindowStyle == WindowStyle.native ||
            initialWindowStyle == WindowStyle.system
        ? TitleBarStyle.normal
        : TitleBarStyle.hidden,
  );

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: FluxApp(
        navigatorKey: _navigatorKey,
        initialDeepLink: initialDeepLink,
        incomingDeepLinks: incomingDeepLinks,
        safeStart: safeStart,
      ),
    ),
  );

  if (!Platform.isWindows && !Platform.isMacOS) return;

  // Закрытие окна (крестик/Alt+F4) сворачивает в трей вместо выхода — сам
  // перехват в `_FluxAppState.onWindowClose` (main.dart, WindowListener).
  await windowManager.setPreventClose(!safeStart);
  if (!safeStart) {
    await FluxTray(container).init();
    await initLocalNotifier();
    ConnectionNotifications(container).init();
    if (Platform.isWindows) AutomaticUpdateScheduler(container).start();
  }

  windowManager.waitUntilReadyToShow(windowOptions, () async {
    await _warmUpOverlays();
    if (startMinimized) return;
    await windowManager.show();
    await windowManager.focus();
  });
}

/// Первый показ любого PortDialog/оверлея заметно лагает (шрифты/лэйаут
/// компилируются впервые для этого поддерева виджетов) — второй и
/// последующие уже гладкие. Прогреваем это один раз здесь, пока окно ещё
/// не показано пользователю, чтобы он не видел этот лаг на реальном
/// диалоге импорта подписки.
Future<void> _warmUpOverlays() async {
  await WidgetsBinding.instance.endOfFrame;
  final context = _navigatorKey.currentContext;
  if (context == null || !context.mounted) return;

  showPortDialog(
    context: context,
    builder: (_) => const ImportSubscriptionSheet(),
  );
  await WidgetsBinding.instance.endOfFrame;
  final navigator = _navigatorKey.currentState;
  if (navigator != null && navigator.canPop()) {
    navigator.pop();
  }
}

class FluxApp extends ConsumerStatefulWidget {
  final GlobalKey<NavigatorState> navigatorKey;
  final String? initialDeepLink;
  final Stream<String> incomingDeepLinks;
  final bool safeStart;

  const FluxApp({
    super.key,
    required this.navigatorKey,
    required this.incomingDeepLinks,
    this.initialDeepLink,
    this.safeStart = false,
  });

  @override
  ConsumerState<FluxApp> createState() => _FluxAppState();
}

class _FluxAppState extends ConsumerState<FluxApp>
    with WindowListener, WidgetsBindingObserver {
  StreamSubscription<String>? _deepLinkSub;
  bool _settingsOpen = false;
  bool _openUpdatesInitially = false;
  bool _deepLinkDialogOpen = false;

  @override
  void initState() {
    super.initState();
    if (Platform.isWindows || Platform.isMacOS) windowManager.addListener(this);
    WidgetsBinding.instance.addObserver(this);
    _deepLinkSub = widget.incomingDeepLinks.listen(_handleIncomingDeepLink);
    if (widget.initialDeepLink case final link?) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _openAddDialogForDeepLink(link),
      );
    }
  }

  @override
  void dispose() {
    if (Platform.isWindows || Platform.isMacOS) {
      windowManager.removeListener(this);
    }
    WidgetsBinding.instance.removeObserver(this);
    _deepLinkSub?.cancel();
    super.dispose();
  }

  // Реагируем на смену темы/языка ОС на лету — только для
  // AppThemeMode.system/AppLanguage.system, см. build(). Без rebuild здесь
  // изменение системной темы/локали подхватилось бы только при следующей
  // перестройке дерева по другой причине.
  @override
  void didChangePlatformBrightness() => setState(() {});

  @override
  void didChangeLocales(List<Locale>? locales) => setState(() {});

  // Срабатывает только когда `windowManager.setPreventClose(true)` (см.
  // main.dart) — обычное закрытие ОС не завершает событийный цикл, вместо
  // этого прилетает сюда. Полный выход — только через пункт "Выход" в трее
  // (`tray.dart`), который сначала снимает preventClose.
  @override
  void onWindowClose() => windowManager.hide();

  Future<void> _handleIncomingDeepLink(String link) async {
    if (Platform.isWindows || Platform.isMacOS) {
      await windowManager.show();
      await windowManager.focus();
    }
    if (link.isEmpty) return;
    await _openAddDialogForDeepLink(link);
  }

  Future<void> _openAddDialogForDeepLink(String link) async {
    if (!mounted || _deepLinkDialogOpen) return;
    final parsed = parseFluxDeepLink(link);
    if (parsed == null) return;
    final context = widget.navigatorKey.currentContext;
    if (context == null || !context.mounted) return;
    _deepLinkDialogOpen = true;
    try {
      await showAddServerDialog(context, initialLink: parsed);
    } finally {
      _deepLinkDialogOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final updateAvailable =
        Platform.isWindows &&
        ref.watch(appUpdateControllerProvider).release != null;

    // Присваивается синхронно перед сборкой поддерева — PortColors/S читают
    // эти статики каждый вызов геттера, отдельный InheritedWidget не нужен
    // (см. widgets/port_ui/port_theme.dart, l10n/app_locale.dart).
    PortBrightness.current = switch (settings.themeMode) {
      AppThemeMode.light => Brightness.light,
      AppThemeMode.dark => Brightness.dark,
      AppThemeMode.system => View.of(context).platformDispatcher.platformBrightness,
    };
    
    // Стиль иконок серверов — см. ServerIconStyle (тот же паттерн, что
    // PortBrightness.current): обновляется здесь при каждой перестройке.
    ServerIconStyle.current = settings.iconStyle;

    AppLocale.effective = switch (settings.language) {
      AppLanguage.ru => AppLanguage.ru,
      AppLanguage.en => AppLanguage.en,
      AppLanguage.system =>
        View.of(context).platformDispatcher.locale.languageCode == 'ru'
            ? AppLanguage.ru
            : AppLanguage.en,
    };

    // Apply accent preset colors to PortColors. If a custom theme is active
    // and no explicit accent preset was chosen, let the theme's accent win.
    final accent = ref.watch(accentColorProvider);
    final hasCustomTheme = settings.customThemePath != null &&
        settings.customThemePath!.isNotEmpty;
    final explicitAccent = settings.customAccentColor.isNotEmpty ||
        settings.accentPreset != 'graphite';
    if (hasCustomTheme && !explicitAccent) {
      PortColors.setAccentColors(null, null);
    } else {
      PortColors.setAccentColors(
        accent.accentFor(PortBrightness.current),
        accent.accentForegroundFor(PortBrightness.current),
      );
    }

    // Стиль окна меняется сразу, без перезапуска.
    ref.listen(appSettingsProvider, (previous, next) {
      if (previous?.windowStyle != next.windowStyle) {
        unawaited(applyWindowStyle(next.windowStyle));
      }
    });

    // Watch custom theme tokens and apply them when loaded
    ref.listen<AsyncValue<Map<String, String>?>>(customThemeTokensProvider, (previous, next) {
      next.whenData((tokens) {
        PortColors.setCustomTokens(tokens);
        PortColors.notifyThemeChanged();
      });
    });
    
    // Trigger initial load if custom theme path is set
    if (hasCustomTheme) {
      ref.read(customThemeTokensProvider);
    }

    return PortApp(
      navigatorKey: widget.navigatorKey,
      title: 'NN4K',
      home: ClipboardImportHotkey(
        // Settings — не отдельный Navigator-route, а просто переключение
        // `_settingsOpen` в этом же build (см. комментарий у AppTitleBar
        // ниже) — поэтому системная кнопка/жест "назад" на Android об это
        // ничего не знали и не закрывали Settings вовсе (обычное поведение
        // WidgetsApp — попытаться вытолкнуть route, а у единственного route
        // "home" вытолкнуть нечего). PopScope перехватывает именно этот
        // случай: пока Settings открыты, не даём поп-у уйти дальше и вместо
        // этого закрываем Settings сами — на десктопе не нужно (там нет ни
        // аппаратной кнопки, ни жеста back).
        child: PopScope(
          canPop: !(Platform.isAndroid && _settingsOpen),
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) setState(() => _settingsOpen = false);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Кастомный тайтлбар (drag-area, minimize/maximize/close) имеет
              // смысл только для окна с рамкой — на Android об это спотыкались
              // (см. ROADMAP.md, трек 19, Phase 4): вместо системной шторки
              // сверху висела десктопная полоска с логотипом. SettingsPage
              // сама себе шапка с кнопкой "назад" (см. settings_page.dart),
              // так что тайтлбар не нужен и как единственный путь туда —
              // на мобильной раскладке ConnectionScreen сама даёт плавающую
              // кнопку настроек (`onOpenSettings`).
              if (!Platform.isAndroid &&
                  settings.windowStyle != WindowStyle.native &&
                  settings.windowStyle != WindowStyle.system)
                AppTitleBar(
                  settingsOpen: _settingsOpen,
                  onToggleSettings: () => setState(() {
                    _openUpdatesInitially = false;
                    _settingsOpen = !_settingsOpen;
                  }),
                  updateAvailable: updateAvailable,
                  onOpenUpdates: () => setState(() {
                    _openUpdatesInitially = true;
                    _settingsOpen = true;
                  }),
                ),
              Expanded(
                // Онбординг (первый запуск, `lib/features/onboarding/`)
                // всегда приоритетнее Settings/ConnectionScreen — и на самом
                // первом запуске, и когда юзер жмёт "Пройти настройку
                // заново" в Settings (просто сбрасывает этот флаг, никакого
                // отдельного роутинга для этого не нужно — реактивно
                // подхватится тут же). Своя внутренняя PopScope-логика шага
                // назад живёт в самом OnboardingFlow, не здесь.
                child: !settings.onboardingCompleted
                    ? const OnboardingFlow()
                    : _settingsOpen
                    ? SettingsPage(
                        key: ValueKey(_openUpdatesInitially),
                        openUpdatesInitially: _openUpdatesInitially,
                        onBack: () => setState(() => _settingsOpen = false),
                      )
                    : ConnectionScreen(
                        allowStartupActions: !widget.safeStart,
                        onOpenSettings: () =>
                            setState(() => _settingsOpen = true),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
