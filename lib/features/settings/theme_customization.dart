import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' show Icons, CircularProgressIndicator;
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core_abstraction/app_settings.dart';
import '../../core_abstraction/app_settings_provider.dart';
import '../../core_abstraction/atomic_json_file.dart';
import '../../widgets/port_ui/port_ui.dart';

/// Предустановленные пресеты акцентных цветов.
/// Каждый пресет — это набор токенов `PortColors`, переопределяющий `accent`
/// и `accentForeground`. Остальные токены (background, foreground, primary,
/// secondary, muted, border и т.д.) остаются фирменными «graphite» — это
/// сохраняет единый визуальный язык приложения.
final accentThemePresets = <String, AccentPreset>{
  'graphite': const AccentPreset(
    id: 'graphite',
    name: 'Graphite (фирменный)',
    accentDark: Color(0xFF404040),
    accentLight: Color(0xFFE0E0E0),
    accentForegroundDark: Color(0xFFFAFAFA),
    accentForegroundLight: Color(0xFF171717),
  ),
  'blue': const AccentPreset(
    id: 'blue',
    name: 'Синий',
    accentDark: Color(0xFF3B82F6),
    accentLight: Color(0xFF2563EB),
    accentForegroundDark: Color(0xFFFFFFFF),
    accentForegroundLight: Color(0xFFFFFFFF),
  ),
  'emerald': const AccentPreset(
    id: 'emerald',
    name: 'Изумрудный',
    accentDark: Color(0xFF10B981),
    accentLight: Color(0xFF059669),
    accentForegroundDark: Color(0xFFFFFFFF),
    accentForegroundLight: Color(0xFFFFFFFF),
  ),
  'amber': const AccentPreset(
    id: 'amber',
    name: 'Янтарный',
    accentDark: Color(0xFFF59E0B),
    accentLight: Color(0xFFD97706),
    accentForegroundDark: Color(0xFF171717),
    accentForegroundLight: Color(0xFF171717),
  ),
  'rose': const AccentPreset(
    id: 'rose',
    name: 'Розовый',
    accentDark: Color(0xFFF43F5E),
    accentLight: Color(0xFFE11D48),
    accentForegroundDark: Color(0xFFFFFFFF),
    accentForegroundLight: Color(0xFFFFFFFF),
  ),
  'violet': const AccentPreset(
    id: 'violet',
    name: 'Фиолетовый',
    accentDark: Color(0xFF8B5CF6),
    accentLight: Color(0xFF7C3AED),
    accentForegroundDark: Color(0xFFFFFFFF),
    accentForegroundLight: Color(0xFFFFFFFF),
  ),
  'cyan': const AccentPreset(
    id: 'cyan',
    name: 'Циан',
    accentDark: Color(0xFF06B6D4),
    accentLight: Color(0xFF0891B2),
    accentForegroundDark: Color(0xFFFFFFFF),
    accentForegroundLight: Color(0xFF171717),
  ),
  'orange': const AccentPreset(
    id: 'orange',
    name: 'Оранжевый',
    accentDark: Color(0xFFF97316),
    accentLight: Color(0xFFEA580C),
    accentForegroundDark: Color(0xFFFFFFFF),
    accentForegroundLight: Color(0xFFFFFFFF),
  ),
  // Яркие «RGB»-пресеты.
  'rgb': const AccentPreset(
    id: 'rgb',
    name: 'RGB (магента)',
    accentDark: Color(0xFFFF2E88),
    accentLight: Color(0xFFE0116C),
    accentForegroundDark: Color(0xFFFFFFFF),
    accentForegroundLight: Color(0xFFFFFFFF),
  ),
  'neon': const AccentPreset(
    id: 'neon',
    name: 'Неон (циан)',
    accentDark: Color(0xFF00E5FF),
    accentLight: Color(0xFF00B8D4),
    accentForegroundDark: Color(0xFF0A0A0A),
    accentForegroundLight: Color(0xFF0A0A0A),
  ),
  'aurora': const AccentPreset(
    id: 'aurora',
    name: 'Аврора',
    accentDark: Color(0xFF00FFA3),
    accentLight: Color(0xFF00C77F),
    accentForegroundDark: Color(0xFF0A0A0A),
    accentForegroundLight: Color(0xFF0A0A0A),
  ),
  'sunset': const AccentPreset(
    id: 'sunset',
    name: 'Закат',
    accentDark: Color(0xFFFF6B35),
    accentLight: Color(0xFFF4511E),
    accentForegroundDark: Color(0xFFFFFFFF),
    accentForegroundLight: Color(0xFFFFFFFF),
  ),
  'cyberpunk': const AccentPreset(
    id: 'cyberpunk',
    name: 'Киберпанк',
    accentDark: Color(0xFFFCEE09),
    accentLight: Color(0xFFF2C200),
    accentForegroundDark: Color(0xFF0A0A0A),
    accentForegroundLight: Color(0xFF0A0A0A),
  ),
  'lavender': const AccentPreset(
    id: 'lavender',
    name: 'Лаванда',
    accentDark: Color(0xFFB388FF),
    accentLight: Color(0xFF9575CD),
    accentForegroundDark: Color(0xFF0A0A0A),
    accentForegroundLight: Color(0xFFFFFFFF),
  ),
};

/// Описание пресета акцентного цвета.
class AccentPreset {
  final String id;
  final String name;
  final Color accentDark;
  final Color accentLight;
  final Color accentForegroundDark;
  final Color accentForegroundLight;

  const AccentPreset({
    required this.id,
    required this.name,
    required this.accentDark,
    required this.accentLight,
    required this.accentForegroundDark,
    required this.accentForegroundLight,
  });

  Color accentFor(Brightness b) =>
      b == Brightness.dark ? accentDark : accentLight;
  Color accentForegroundFor(Brightness b) =>
      b == Brightness.dark ? accentForegroundDark : accentForegroundLight;
}

/// Пользовательская тема токенов (CSS-подобный JSON).
/// Можно сохранить/загрузить набор цветов для полной перерисовки UI.
class CustomThemeTokens {
  final String name;
  final Map<String, String> tokens; // hex colors

  const CustomThemeTokens({required this.name, required this.tokens});

  Map<String, dynamic> toJson() => {'name': name, 'tokens': tokens};

  factory CustomThemeTokens.fromJson(Map<String, dynamic> json) =>
      CustomThemeTokens(
        name: json['name'] as String? ?? 'Custom',
        tokens:
            (json['tokens'] as Map<String, dynamic>?)?.map(
              (k, v) => MapEntry(k, v as String),
            ) ??
            {},
      );
}

/// Хранилище пользовательских тем (JSON файлы в аппдате).
class ThemeTokensStorage {
  static const _dirName = 'custom-themes';

  static final _unsafeName = RegExp(r'[\x00-\x1f<>:"/\\|?*]');
  static final _deviceName = RegExp(
    r'^(?:CON|PRN|AUX|NUL|COM[1-9¹²³]|LPT[1-9¹²³])$',
    caseSensitive: false,
  );
  static const _maxThemeBytes = 64 * 1024;

  static String _fileName(String name) {
    if (name.isEmpty ||
        utf8.encode(name).length > 240 ||
        name.startsWith('.') ||
        name.trim() != name ||
        name.endsWith('.') ||
        _unsafeName.hasMatch(name) ||
        _deviceName.hasMatch(name.split('.').first.trimRight())) {
      throw const FormatException('Недопустимое имя темы');
    }
    return '$name.json';
  }

  static Future<Directory> _getDir() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory('${support.path}/$_dirName');
    final type = await FileSystemEntity.type(dir.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      await dir.create(recursive: true);
    } else if (type != FileSystemEntityType.directory) {
      throw const FileSystemException('Invalid theme directory');
    }
    return dir;
  }

  static Future<File> _themeFile(String name) async {
    final fileName = _fileName(name);
    final dir = await _getDir();
    final file = File('${dir.path}/$fileName');
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type != FileSystemEntityType.file &&
        type != FileSystemEntityType.notFound) {
      throw const FileSystemException('Invalid theme file');
    }
    return file;
  }

  static Future<void> saveTheme(CustomThemeTokens theme) async {
    final file = await _themeFile(theme.name);
    final json = const JsonEncoder.withIndent('  ').convert(theme.toJson());
    if (utf8.encode(json).length > _maxThemeBytes) {
      throw const FormatException('Размер темы превышает ограничение');
    }
    writeJsonFileAtomically(file, json);
  }

  static Future<void> deleteTheme(String name) async {
    final file = await _themeFile(name);
    if (await file.exists()) await file.delete();
  }

  static Future<List<CustomThemeTokens>> loadAll() async {
    final dir = await _getDir();
    final themes = <CustomThemeTokens>[];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      try {
        final file = await entity.open();
        try {
          final bytes = await file.read(_maxThemeBytes + 1);
          if (bytes.length > _maxThemeBytes) continue;
          final json = jsonDecode(utf8.decode(bytes));
          final theme = CustomThemeTokens.fromJson(
            json as Map<String, dynamic>,
          );
          final fileName = entity.uri.pathSegments.last;
          if (_fileName(theme.name) == fileName) themes.add(theme);
        } finally {
          await file.close();
        }
      } on FormatException {
        continue;
      } on FileSystemException {
        continue;
      } on TypeError {
        continue;
      }
    }
    return themes;
  }
}

/// Провайдер для реактивного применения акцентного цвета.
/// Читается в `main.dart` (`_FluxAppState.build`) и в `PortColors.accent`.
final accentColorProvider = Provider<AccentPreset>((ref) {
  final settings = ref.watch(appSettingsProvider);
  final preset =
      accentThemePresets[settings.accentPreset] ??
      accentThemePresets['graphite']!;
  if (settings.customAccentColor.isNotEmpty) {
    return CustomAccentPreset.fromHex(settings.customAccentColor);
  }
  return preset;
});

/// Провайдер для загрузки токенов кастомной темы.
/// Возвращает Map токенов или null, если кастомная тема не выбрана.
final customThemeTokensProvider = FutureProvider<Map<String, String>?>((
  ref,
) async {
  final name = ref.watch(
    appSettingsProvider.select((settings) => settings.customThemePath),
  );
  if (name == null || name.isEmpty) return null;
  final themes = await ThemeTokensStorage.loadAll();
  return themes.where((theme) => theme.name == name).firstOrNull?.tokens;
});

/// Временный пресет для кастомного hex-цвета.
class CustomAccentPreset extends AccentPreset {
  const CustomAccentPreset({
    required super.id,
    required super.name,
    required super.accentDark,
    required super.accentLight,
    required super.accentForegroundDark,
    required super.accentForegroundLight,
  });

  factory CustomAccentPreset.fromHex(String hex) {
    final c = _parseHex(hex);
    final luminance = _luminance(c);
    final fgDark = luminance > 0.5
        ? const Color(0xFF171717)
        : const Color(0xFFFAFAFA);
    final fgLight = luminance > 0.5
        ? const Color(0xFF171717)
        : const Color(0xFFFAFAFA);
    return CustomAccentPreset(
      id: 'custom',
      name: 'Свой цвет (#${hex.replaceFirst('#', '')})',
      accentDark: c,
      accentLight: c,
      accentForegroundDark: fgDark,
      accentForegroundLight: fgLight,
    );
  }

  static Color _parseHex(String hex) {
    hex = hex.replaceFirst('#', '');
    if (hex.length == 6) hex = 'FF$hex';
    return Color(int.parse(hex, radix: 16));
  }

  static double _luminance(Color c) {
    // Relative luminance per WCAG 2.1
    double lum(Color c) {
      final r = c.r / 255.0;
      final g = c.g / 255.0;
      final b = c.b / 255.0;
      double chan(double v) => v <= 0.03928
          ? v / 12.92
          : math.pow((v + 0.055) / 1.055, 2.4) as double;
      return 0.2126 * chan(r) + 0.7152 * chan(g) + 0.0722 * chan(b);
    }

    return lum(c);
  }
}

/// Виджет-селектор режима темы (системная/светлая/тёмная/кастомные).
/// Использует строковые значения для корректной работы выпадающего списка:
/// 'system', 'light', 'dark', 'custom:<theme_name>'
class ThemeModeSelector extends ConsumerWidget {
  const ThemeModeSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final notifier = ref.read(appSettingsProvider.notifier);

    // Determine current selected value
    String currentValue;
    if (settings.customThemePath != null &&
        settings.customThemePath!.isNotEmpty) {
      currentValue = 'custom:${settings.customThemePath!}';
    } else {
      currentValue = settings.themeMode.name; // 'system', 'light', 'dark'
    }

    // Build all options
    final options = <PortSelectOption<String>>[
      const PortSelectOption(value: 'system', child: Text('Системная')),
      const PortSelectOption(value: 'light', child: Text('Светлая')),
      const PortSelectOption(value: 'dark', child: Text('Тёмная')),
      ...settings.customThemeNames.map((name) {
        return PortSelectOption<String>(
          value: 'custom:$name',
          child: Text(name),
        );
      }),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Режим темы', style: PortText.small),
        const SizedBox(height: 8),
        PortSelect<String>(
          initialValue: currentValue,
          onChanged: (value) {
            if (value == null) return;
            if (value.startsWith('custom:')) {
              final themeName = value.substring(7);
              notifier.update(
                (s) => s.copyWith(
                  themeMode: AppThemeMode.dark,
                  customThemePath: themeName,
                ),
              );
            } else {
              final mode = AppThemeMode.values.firstWhere(
                (m) => m.name == value,
              );
              notifier.update(
                (s) => s.copyWith(themeMode: mode, clearCustomThemePath: true),
              );
            }
          },
          options: options,
          selectedOptionBuilder: (context, value) {
            if (value.startsWith('custom:')) {
              return Text(value.substring(7));
            }
            switch (value) {
              case 'system':
                return const Text('Системная');
              case 'light':
                return const Text('Светлая');
              case 'dark':
                return const Text('Тёмная');
              default:
                return Text(value);
            }
          },
        ),
      ],
    );
  }
}

/// Виджет-селектор пресета акцентного цвета.
class AccentPresetSelector extends ConsumerWidget {
  const AccentPresetSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final notifier = ref.read(appSettingsProvider.notifier);
    final isCustom = settings.customAccentColor.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Пресет акцентного цвета', style: PortText.small),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: accentThemePresets.entries.map((entry) {
            final preset = entry.value;
            final selected = !isCustom && settings.accentPreset == preset.id;
            return _AccentSwatch(
              preset: preset,
              selected: selected,
              onTap: () {
                notifier.update(
                  (s) => s.copyWith(
                    accentPreset: preset.id,
                    customAccentColor: '',
                  ),
                );
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: PortInput(
                initialValue: settings.customAccentColor,
                placeholder: '#RRGGBB или #AARRGGBB',
                onSubmitted: (value) {
                  final v = value.trim();
                  if (v.isEmpty || _isValidHex(v)) {
                    notifier.update(
                      (s) => s.copyWith(
                        customAccentColor: v,
                        accentPreset: v.isEmpty ? 'graphite' : s.accentPreset,
                      ),
                    );
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            if (settings.customAccentColor.isNotEmpty)
              PortButton.outline(
                onPressed: () =>
                    notifier.update((s) => s.copyWith(customAccentColor: '')),
                child: const Text('Сбросить'),
              ),
          ],
        ),
      ],
    );
  }

  bool _isValidHex(String s) {
    s = s.replaceFirst('#', '');
    return RegExp(r'^([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$').hasMatch(s);
  }
}

class _AccentSwatch extends StatelessWidget {
  final AccentPreset preset;
  final bool selected;
  final VoidCallback onTap;

  const _AccentSwatch({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = PortBrightness.current;
    final accent = preset.accentFor(brightness);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: accent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? PortColors.primary : PortColors.border,
            width: selected ? 3 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.4),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: selected
            ? Icon(
                Icons.check,
                color: preset.accentForegroundFor(brightness),
                size: 20,
              )
            : null,
      ),
    );
  }
}

/// Виджет для управления пользовательскими темами (сохранение/загрузка JSON).
class CustomThemeManager extends ConsumerStatefulWidget {
  const CustomThemeManager({super.key});

  @override
  ConsumerState<CustomThemeManager> createState() => _CustomThemeManagerState();
}

class _CustomThemeManagerState extends ConsumerState<CustomThemeManager> {
  List<CustomThemeTokens> _themes = [];
  bool _loading = true;
  final _nameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final themes = await ThemeTokensStorage.loadAll();
      if (mounted) setState(() => _themes = themes);
    } on FileSystemException {
      if (mounted) _showThemeError('Не удалось загрузить темы');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveCurrentAsTheme() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    // Сохраняем текущие токены PortColors как тему
    final tokens = _currentTokens();
    try {
      await ThemeTokensStorage.saveTheme(
        CustomThemeTokens(name: name, tokens: tokens),
      );
    } on FormatException catch (error) {
      if (mounted) _showThemeError(error.message);
      return;
    } on FileSystemException {
      if (mounted) _showThemeError('Не удалось сохранить тему');
      return;
    }
    if (!mounted) return;
    _nameController.clear();
    await _load();
    // Update customThemeNames in settings
    if (mounted) {
      final notifier = ref.read(appSettingsProvider.notifier);
      final settings = ref.read(appSettingsProvider);
      final names = [...settings.customThemeNames];
      if (!names.contains(name)) {
        names.add(name);
        notifier.update((s) => s.copyWith(customThemeNames: names));
      }
    }
  }

  Map<String, String> _currentTokens() {
    // Используем актуальные значения PortColors вместо хардкода
    return {
      'background': _toHex(PortColors.background),
      'foreground': _toHex(PortColors.foreground),
      'card': _toHex(PortColors.card),
      'primary': _toHex(PortColors.primary),
      'secondary': _toHex(PortColors.secondary),
      'muted': _toHex(PortColors.muted),
      'accent': _toHex(PortColors.accent),
      'accentForeground': _toHex(PortColors.accentForeground),
      'destructive': _toHex(PortColors.destructive),
      'border': _toHex(PortColors.border),
      'ring': _toHex(PortColors.ring),
      'inputBorder': _toHex(PortColors.inputBorder),
      'mutedForeground': _toHex(PortColors.mutedForeground),
      'primaryForeground': _toHex(PortColors.primaryForeground),
      'secondaryForeground': _toHex(PortColors.secondaryForeground),
      'popover': _toHex(PortColors.popover),
      'popoverForeground': _toHex(PortColors.popoverForeground),
    };
  }

  String _toHex(Color c) =>
      '#${c.value.toRadixString(16).padLeft(8, '0').substring(2)}';

  Future<void> _applyTheme(CustomThemeTokens theme) async {
    // Применяем сохранённую тему: сохраняем путь, загружаем токены в PortColors
    if (!mounted) return;

    final notifier = ref.read(appSettingsProvider.notifier);

    // Load tokens and apply to PortColors
    PortColors.setCustomTokens(theme.tokens);
    PortColors.notifyThemeChanged();

    // Set the custom theme path to trigger theme loading
    notifier.update(
      (s) =>
          s.copyWith(themeMode: AppThemeMode.dark, customThemePath: theme.name),
    );

    PortToaster.of(
      context,
    ).show(PortToast(title: Text('Тема "${theme.name}" применена')));
  }

  void _showThemeError(String message) {
    PortToaster.of(context).show(PortToast.destructive(title: Text(message)));
  }

  Future<void> _deleteTheme(String name) async {
    try {
      await ThemeTokensStorage.deleteTheme(name);
    } on FormatException catch (error) {
      if (mounted) _showThemeError(error.message);
      return;
    } on FileSystemException {
      if (mounted) _showThemeError('Не удалось удалить тему');
      return;
    }
    if (!mounted) return;
    await _load();
    // Remove from customThemeNames
    if (mounted) {
      final notifier = ref.read(appSettingsProvider.notifier);
      final settings = ref.read(appSettingsProvider);
      final names = settings.customThemeNames.where((n) => n != name).toList();
      notifier.update((s) => s.copyWith(customThemeNames: names));
      // Clear customThemePath if it was the deleted theme
      if (settings.customThemePath == name) {
        notifier.update((s) => s.copyWith(clearCustomThemePath: true));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading)
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Сохранённые темы', style: PortText.small),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: PortInput(
                controller: _nameController,
                placeholder: 'Имя темы',
              ),
            ),
            const SizedBox(width: 8),
            PortButton(
              onPressed: _saveCurrentAsTheme,
              child: const Text('Сохранить текущую'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_themes.isEmpty)
          Text('Сохранённых тем нет', style: PortText.muted)
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _themes
                .map(
                  (theme) => _ThemeCard(
                    theme: theme,
                    onApply: () => _applyTheme(theme),
                    onDelete: () => _deleteTheme(theme.name),
                  ),
                )
                .toList(),
          ),
      ],
    );
  }
}

class _ThemeCard extends StatelessWidget {
  final CustomThemeTokens theme;
  final VoidCallback onApply;
  final VoidCallback onDelete;

  const _ThemeCard({
    required this.theme,
    required this.onApply,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: 160,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: PortColors.card,
      border: Border.all(color: PortColors.border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          theme.name,
          style: PortText.small,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: theme.tokens.entries
              .take(6)
              .map(
                (e) => Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: _parseHex(e.value),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: PortButton.outline(
                onPressed: onApply,
                child: const Text('Применить'),
              ),
            ),
            const SizedBox(width: 4),
            PortButton.outline(
              onPressed: onDelete,
              child: const Icon(Icons.delete, size: 16),
            ),
          ],
        ),
      ],
    ),
  );

  Color _parseHex(String hex) {
    hex = hex.replaceFirst('#', '');
    if (hex.length == 6) hex = 'FF$hex';
    return Color(int.parse(hex, radix: 16));
  }
}

/// Виджет-селектор стиля иконок.
class IconStyleSelector extends ConsumerWidget {
  const IconStyleSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final notifier = ref.read(appSettingsProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Стиль иконок', style: PortText.small),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: IconStyle.values.map((style) {
            final selected = settings.iconStyle == style;
            return _IconStyleOption(
              label: _iconStyleLabel(style),
              value: style,
              selected: selected,
              preview: _iconStylePreview(style),
              onTap: () => notifier.update((s) => s.copyWith(iconStyle: style)),
            );
          }).toList(),
        ),
      ],
    );
  }

  String _iconStyleLabel(IconStyle style) => switch (style) {
    IconStyle.system => 'Системный',
    IconStyle.material => 'Material',
    IconStyle.cupertino => 'Cupertino',
    IconStyle.fluent => 'Fluent',
    IconStyle.custom => 'Кастомный',
  };

  IconData _iconStylePreview(IconStyle style) => switch (style) {
    IconStyle.system => Icons.public,
    IconStyle.material => Icons.flag,
    IconStyle.cupertino => CupertinoIcons.globe,
    IconStyle.fluent => LucideIcons.globe,
    IconStyle.custom => Icons.auto_awesome,
  };
}

class _IconStyleOption extends StatelessWidget {
  final String label;
  final IconStyle value;
  final bool selected;
  final IconData preview;
  final VoidCallback onTap;

  const _IconStyleOption({
    required this.label,
    required this.value,
    required this.selected,
    required this.preview,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? PortColors.accent : PortColors.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? PortColors.accent : PortColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(preview, size: 16),
            const SizedBox(width: 6),
            Text(
              label,
              style: PortText.small.copyWith(
                color: selected
                    ? PortColors.accentForeground
                    : PortColors.foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Виджет-селектор стиля окна.
class WindowStyleSelector extends ConsumerWidget {
  const WindowStyleSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final notifier = ref.read(appSettingsProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Стиль окна', style: PortText.small),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: WindowStyle.values.map((style) {
            final selected = settings.windowStyle == style;
            return _WindowStyleOption(
              label: _windowStyleLabel(style),
              value: style,
              selected: selected,
              onTap: () =>
                  notifier.update((s) => s.copyWith(windowStyle: style)),
            );
          }).toList(),
        ),
      ],
    );
  }

  String _windowStyleLabel(WindowStyle style) => switch (style) {
    WindowStyle.system => 'Системный',
    WindowStyle.native => 'Нативный',
    WindowStyle.custom => 'Кастомный',
    WindowStyle.iphone => 'iPhone',
    WindowStyle.compact => 'Компактный',
    WindowStyle.tablet => 'Планшет',
    WindowStyle.wide => 'Широкий',
  };
}

class _WindowStyleOption extends StatelessWidget {
  final String label;
  final WindowStyle value;
  final bool selected;
  final VoidCallback onTap;

  const _WindowStyleOption({
    required this.label,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? PortColors.accent : PortColors.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? PortColors.accent : PortColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Text(
          label,
          style: PortText.small.copyWith(
            color: selected
                ? PortColors.accentForeground
                : PortColors.foreground,
          ),
        ),
      ),
    );
  }
}
