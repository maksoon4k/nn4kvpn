import 'dart:io';

import 'package:country_flags/country_flags.dart';
// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart' show CupertinoIcons;
// ignore: deprecated_member_use
import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core_abstraction/app_settings.dart';
import '../../widgets/port_ui/port_ui.dart';
import 'flag_emoji.dart';

/// Глобальный стиль иконок серверов. Ставится в main.dart из
/// `AppSettings.iconStyle` — тот же паттерн, что `PortBrightness.current`:
/// не тянет ProviderScope в низкоуровневые виджеты.
abstract final class ServerIconStyle {
  static IconStyle current = IconStyle.system;
}

/// Круглая иконка сервера:
/// 1. [iconPath] — пользовательская картинка (приоритет);
/// 2. эмодзи-флаг — картинка через `country_flags` (только в стиле system;
///    в остальных стилях показывается стилизованный глиф);
/// 3. произвольный эмодзи — в стиле `custom` показывается как есть, в
///    остальных стилях заменяется на глиф соответствующего набора.
class ServerIcon extends StatelessWidget {
  final String? icon;
  final String? iconPath;
  final double size;

  const ServerIcon({
    super.key,
    required this.icon,
    this.iconPath,
    this.size = 26,
  });

  @override
  Widget build(BuildContext context) {
    final path = iconPath;
    if (path != null && path.isNotEmpty) {
      final pixels = (size * MediaQuery.devicePixelRatioOf(context))
          .ceil()
          .clamp(1, 256);
      return ClipOval(
        child: Image(
          image: ResizeImage(
            FileImage(File(path)),
            width: pixels,
            height: pixels,
            policy: ResizeImagePolicy.fit,
          ),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _glyph(context, icon),
        ),
      );
    }
    return _glyph(context, icon);
  }

  Widget _glyph(BuildContext context, String? value) {
    final style = ServerIconStyle.current;
    final iso = isoCodeFromFlagEmoji(value);
    final hasValue = value != null && value.trim().isNotEmpty;

    // Без эмодзи всегда рисуем реальный глиф (не текстовую заглушку 🌐,
    // которая на некоторых Windows может не отрисоваться) — в дефолтном
    // стиле иконка теперь видна всегда.
    if (!hasValue) {
      return _bubble(
        Icon(
          _styledIconData(null, false, style),
          size: size * 0.62,
          color: PortColors.foreground,
        ),
      );
    }

    if (style == IconStyle.system && iso != null) {
      return CountryFlag.fromCountryCode(
        iso,
        theme: ImageTheme(shape: const Circle(), width: size, height: size),
      );
    }
    // Только в стиле `custom` показываем сырой эмодзи. В системном и
    // остальных стилях — всегда реальный глиф, чтобы иконка была видна
    // даже там, где цветные эмодзи не поддерживаются шрифтом.
    if (style == IconStyle.custom) {
      return _bubble(_CenteredGlyph(glyph: value, fontSize: size * 0.5));
    }

    final iconData = _styledIconData(value, iso != null, style);
    return _bubble(
      Icon(iconData, size: size * 0.62, color: PortColors.foreground),
    );
  }

  /// Форма и цвет плашки тоже зависят от стиля — чтобы разница была видна
  /// сразу, а не только в виде иконки внутри.
  Widget _bubble(Widget child) {
    final style = ServerIconStyle.current;
    final (radius, background, borderColor) = switch (style) {
      IconStyle.system => (size / 2, PortColors.background, PortColors.border),
      IconStyle.material => (
        size * 0.25,
        const Color(0xFF14243D),
        const Color(0xFF3B82F6),
      ),
      IconStyle.cupertino => (
        size * 0.22,
        const Color(0xFF232330),
        const Color(0xFF7DD3FC),
      ),
      IconStyle.fluent => (
        size * 0.12,
        const Color(0xFF2B2438),
        const Color(0xFFA78BFA),
      ),
      IconStyle.custom => (size / 2, PortColors.background, PortColors.accent),
    };
    return Container(
      key: const ValueKey('server-icon-bubble'),
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: background,
        border: Border.all(color: borderColor, width: 1.5),
      ),
      child: Center(child: child),
    );
  }

  IconData _styledIconData(String? value, bool isFlag, IconStyle style) {
    final kind = _glyphKind(value, isFlag);
    return switch (style) {
      IconStyle.system => switch (kind) {
        _GlyphKind.flag => Icons.outlined_flag,
        _GlyphKind.flame => Icons.local_fire_department_outlined,
        _GlyphKind.star => Icons.star_border,
        _GlyphKind.lock => Icons.lock_outline,
        _GlyphKind.game => Icons.sports_esports_outlined,
        _GlyphKind.rocket => Icons.rocket_launch_outlined,
        _ => Icons.language,
      },
      IconStyle.material => switch (kind) {
        _GlyphKind.flag => Icons.flag,
        _GlyphKind.flame => Icons.local_fire_department,
        _GlyphKind.star => Icons.star,
        _GlyphKind.lock => Icons.lock,
        _GlyphKind.game => Icons.sports_esports,
        _GlyphKind.rocket => Icons.rocket_launch,
        _ => Icons.public,
      },
      IconStyle.cupertino => switch (kind) {
        _GlyphKind.flag => CupertinoIcons.flag_fill,
        _GlyphKind.flame => CupertinoIcons.flame_fill,
        _GlyphKind.star => CupertinoIcons.star_fill,
        _GlyphKind.lock => CupertinoIcons.lock_fill,
        _GlyphKind.game => CupertinoIcons.game_controller_solid,
        _GlyphKind.rocket => CupertinoIcons.rocket_fill,
        _ => CupertinoIcons.globe,
      },
      IconStyle.fluent => switch (kind) {
        _GlyphKind.flag => LucideIcons.flag,
        _GlyphKind.flame => LucideIcons.flame,
        _GlyphKind.star => LucideIcons.star,
        _GlyphKind.lock => LucideIcons.lock,
        _GlyphKind.game => LucideIcons.gamepad2,
        _GlyphKind.rocket => LucideIcons.rocket,
        _ => LucideIcons.globe,
      },
      _ => switch (kind) {
        _GlyphKind.flag => Icons.flag,
        _GlyphKind.flame => Icons.local_fire_department,
        _GlyphKind.star => Icons.star,
        _GlyphKind.lock => Icons.lock,
        _GlyphKind.game => Icons.sports_esports,
        _GlyphKind.rocket => Icons.rocket_launch,
        _ => Icons.public,
      },
    };
  }
}

enum _GlyphKind { globe, flag, flame, star, lock, game, rocket }

_GlyphKind _glyphKind(String? value, bool isFlag) {
  if (isFlag) return _GlyphKind.flag;
  return switch (value) {
    '🔥' => _GlyphKind.flame,
    '⭐' || '🌟' => _GlyphKind.star,
    '🔒' || '🔐' => _GlyphKind.lock,
    '🎮' => _GlyphKind.game,
    '🚀' => _GlyphKind.rocket,
    _ => _GlyphKind.globe,
  };
}

/// `Alignment.center`/`textAlign` центрируют БОКС строки (ascent+descent
/// шрифта), а не реальные границы глифа. `TextHeightBehavior` убирает лидинг.
class _CenteredGlyph extends StatelessWidget {
  final String glyph;
  final double fontSize;

  const _CenteredGlyph({required this.glyph, required this.fontSize});

  @override
  Widget build(BuildContext context) {
    return Text(
      glyph,
      style: TextStyle(fontSize: fontSize, height: 1),
      textHeightBehavior: const TextHeightBehavior(
        applyHeightToFirstAscent: false,
        applyHeightToLastDescent: false,
      ),
    );
  }
}
