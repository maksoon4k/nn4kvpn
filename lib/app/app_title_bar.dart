import 'dart:io';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
// ignore: deprecated_member_use
import 'package:flutter/material.dart' show Colors, Icons;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:window_manager/window_manager.dart';

import '../core_abstraction/app_settings.dart';
import '../core_abstraction/app_settings_provider.dart';
import '../widgets/port_ui/port_ui.dart';

/// Кастомный тайтлбар вместо системного — окно создаётся как frameless
/// (см. main.dart, `TitleBarStyle.hidden`), поэтому перетаскивание и
/// свёртывание/закрытие теперь целиком на нашей стороне.
class AppTitleBar extends ConsumerStatefulWidget {
  final bool settingsOpen;
  final VoidCallback onToggleSettings;
  final bool updateAvailable;
  final VoidCallback? onOpenUpdates;

  const AppTitleBar({
    super.key,
    required this.settingsOpen,
    required this.onToggleSettings,
    this.updateAvailable = false,
    this.onOpenUpdates,
  });

  @override
  ConsumerState<AppTitleBar> createState() => _AppTitleBarState();
}

class _AppTitleBarState extends ConsumerState<AppTitleBar> with WindowListener {
  bool _maximized = false;

  @override
  void initState() {
    super.initState();
    if (!Platform.isWindows && !Platform.isMacOS) return;
    windowManager.addListener(this);
    windowManager.isMaximized().then((value) {
      if (mounted) setState(() => _maximized = value);
    });
  }

  @override
  void dispose() {
    if (Platform.isWindows || Platform.isMacOS) {
      windowManager.removeListener(this);
    }
    super.dispose();
  }

  @override
  void onWindowMaximize() => setState(() => _maximized = true);

  @override
  void onWindowUnmaximize() => setState(() => _maximized = false);

  Future<void> _toggleMaximize() async {
    if (await windowManager.isMaximized()) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWindows = defaultTargetPlatform == TargetPlatform.windows;
    final isMacOS = defaultTargetPlatform == TargetPlatform.macOS;
    final logo = Image.asset(
      'assets/icon.png',
      width: 20,
      height: 20,
      color: PortColors.foreground,
      colorBlendMode: BlendMode.srcIn,
    );

    // На macOS `TitleBarStyle.hidden` (main.dart) убирает только текст
    // заголовка — нативные traffic lights (закрыть/свернуть/развернуть)
    // остаются слева поверх окна. Рисовать там же свои лого/кнопки нельзя —
    // логотип сдвинут в центр, а свои min/max/close вообще не нужны, ими и
    // так управляют traffic lights.
    final titleRow = isMacOS
        ? Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              logo,
              const SizedBox(width: 8),
              Text('NN4K', style: PortText.small),
            ],
          )
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                logo,
                const SizedBox(width: 8),
                Text('NN4K', style: PortText.small),
              ],
            ),
          );

    // Нативный macOS-тайтлбар с traffic lights — 28pt; 40 (Windows/прочее)
    // тут был бы непропорционально толстым по сравнению с самими traffic
    // lights (те же 28pt слева, см. SizedBox(width: 70) выше).
    final windowStyle = ref.watch(appSettingsProvider).windowStyle;
    // Стиль задаёт именно обводку и кнопки окна — как просили.
    // У каждого стиля свой профиль: даже legacy `system` и `native`, которые
    // раньше выглядели одинаково, теперь различаются обводкой и кнопками.
    final radius = switch (windowStyle) {
      WindowStyle.iphone => 12.0,
      WindowStyle.compact => 6.0,
      WindowStyle.tablet => 8.0,
      WindowStyle.custom => 4.0,
      _ => 0.0,
    };
    final borderWidth = switch (windowStyle) {
      WindowStyle.iphone => 1.5,
      WindowStyle.native => 1.5,
      WindowStyle.wide => 0.0,
      _ => 1.0,
    };
    final barHeight = switch (windowStyle) {
      WindowStyle.iphone => 34.0,
      WindowStyle.compact => 32.0,
      WindowStyle.tablet => 48.0,
      WindowStyle.wide => 44.0,
      _ => (isMacOS ? 28.0 : 40.0),
    };
    final trafficLights = windowStyle == WindowStyle.iphone;
    // Каждый стиль — свой профиль кнопок: форма, ширина и обводка.
    final buttonRadius = switch (windowStyle) {
      WindowStyle.native => 6.0,
      WindowStyle.custom => 4.0,
      WindowStyle.compact => 8.0,
      WindowStyle.tablet => 12.0,
      WindowStyle.iphone => 32.0,
      _ => 0.0,
    };
    final buttonWidth = switch (windowStyle) {
      WindowStyle.compact => 30.0,
      WindowStyle.tablet => 56.0,
      WindowStyle.wide => 64.0,
      WindowStyle.iphone => 32.0,
      _ => 46.0,
    };
    final buttonBorder = switch (windowStyle) {
      WindowStyle.system => true,
      WindowStyle.native => true,
      WindowStyle.compact => true,
      WindowStyle.tablet => true,
      _ => false,
    };

    return Container(
      height: barHeight,
      decoration: BoxDecoration(
        color: PortColors.background,
        borderRadius: radius > 0
            ? BorderRadius.only(
                topLeft: Radius.circular(radius),
                topRight: Radius.circular(radius),
              )
            : null,
        border: borderWidth > 0
            ? Border(
                top: BorderSide(color: PortColors.border, width: borderWidth),
                left: BorderSide(color: PortColors.border, width: borderWidth),
                right: BorderSide(color: PortColors.border, width: borderWidth),
                bottom: BorderSide(color: PortColors.border),
              )
            : Border(bottom: BorderSide(color: PortColors.border)),
      ),
      child: Row(
        children: [
          // Ширина traffic lights в hidden-режиме — см. Apple HIG, тот же
          // отступ использует сам AppKit под системный трафлайт-кластер.
          if (isMacOS) const SizedBox(width: 70),
          if (trafficLights && isWindows) ...[
            const SizedBox(width: 8),
            _TrafficLight(
              color: const Color(0xFFFF5F57),
              label: 'Закрыть',
              onPressed: () => windowManager.close(),
            ),
            _TrafficLight(
              color: const Color(0xFFFEBC2E),
              label: 'Свернуть',
              onPressed: () => windowManager.minimize(),
            ),
            _TrafficLight(
              color: const Color(0xFF28C840),
              label: 'Развернуть',
              onPressed: () => _toggleMaximize(),
            ),
            const SizedBox(width: 8),
          ],
          // DragToMoveArea/minimize/maximize/close — окно с рамкой и
          // системными кнопками есть только на десктопе (см. main.dart,
          // `TitleBarStyle.hidden` — кастомный тайтлбар вместо системного).
          // На Android своя навигация (жест "назад"/системная панель),
          // window_manager там не зарегистрирован вообще.
          Expanded(
            child: (isWindows || isMacOS)
                ? DragToMoveArea(child: titleRow)
                : titleRow,
          ),
          if (widget.updateAvailable && widget.onOpenUpdates != null)
            Semantics(
              label: 'NN4K update',
              button: true,
              child: _TitleBarButton(
                icon: LucideIcons.download,
                iconSize: 13,
                height: barHeight,
                width: buttonWidth,
                radius: buttonRadius,
                bordered: buttonBorder,
                active: true,
                onPressed: widget.onOpenUpdates!,
              ),
            ),
          _TitleBarButton(
            icon: widget.settingsOpen ? LucideIcons.x : LucideIcons.settings,
            iconSize: 13,
            height: barHeight,
            width: buttonWidth,
            radius: buttonRadius,
            bordered: buttonBorder,
            active: widget.settingsOpen,
            onPressed: widget.onToggleSettings,
          ),
          // Свои min/max/close нужны только на Windows — на macOS это уже
          // делают нативные traffic lights (см. выше). В стиле iPhone
          // рисуем свои «трафик-лайты» слева, как в macOS/iOS.
          if (isWindows && !trafficLights) ...[
            _TitleBarButton(
              icon: LucideIcons.minus,
              height: barHeight,
              width: buttonWidth,
              radius: buttonRadius,
              bordered: buttonBorder,
              onPressed: () => windowManager.minimize(),
            ),
            _TitleBarButton(
              icon: _maximized ? LucideIcons.copy : LucideIcons.square,
              iconSize: _maximized ? 13 : 12,
              height: barHeight,
              width: buttonWidth,
              radius: buttonRadius,
              bordered: buttonBorder,
              onPressed: () => _toggleMaximize(),
            ),
            _TitleBarButton(
              icon: LucideIcons.x,
              hoverColor: const Color(0xFFEF4444),
              height: barHeight,
              width: buttonWidth,
              radius: buttonRadius,
              bordered: buttonBorder,
              onPressed: () => windowManager.close(),
            ),
          ],
        ],
      ),
    );
  }
}

/// Круглая кнопка-«трафик-лайт» для стиля окна iPhone.
class _TrafficLight extends StatefulWidget {
  final Color color;
  final String label;
  final VoidCallback onPressed;
  const _TrafficLight({
    required this.color,
    required this.label,
    required this.onPressed,
  });

  @override
  State<_TrafficLight> createState() => _TrafficLightState();
}

class _TrafficLightState extends State<_TrafficLight> {
  bool _hovered = false;
  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label,
    button: true,
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: Container(
          width: 14,
          height: 14,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            color: widget.color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.black26, width: 0.5),
          ),
          child: _hovered
              ? Icon(Icons.close, size: 8, color: Colors.black54)
              : null,
        ),
      ),
    ),
  );
}

class _TitleBarButton extends StatefulWidget {
  final IconData icon;
  final double iconSize;
  final double height;
  final double width;
  final double radius;
  final bool bordered;
  final Color? hoverColor;
  final bool active;
  final VoidCallback onPressed;

  const _TitleBarButton({
    required this.icon,
    required this.onPressed,
    this.iconSize = 14,
    this.height = 40,
    this.width = 46,
    this.radius = 0,
    this.bordered = false,
    this.hoverColor,
    this.active = false,
  });

  @override
  State<_TitleBarButton> createState() => _TitleBarButtonState();
}

class _TitleBarButtonState extends State<_TitleBarButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final background = _hovered || widget.active
        ? (widget.hoverColor ?? PortColors.accent)
        : const Color(0x00000000);
    final iconColor = _hovered && widget.hoverColor != null
        ? const Color(0xFFFFFFFF)
        : PortColors.foreground;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(widget.radius),
            border: widget.bordered
                ? Border.all(color: PortColors.border, width: 1)
                : null,
          ),
          alignment: Alignment.center,
          child: Icon(widget.icon, size: widget.iconSize, color: iconColor),
        ),
      ),
    );
  }
}
