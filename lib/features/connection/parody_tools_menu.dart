import 'dart:math' as math;

import 'package:flutter/material.dart' show Colors, Icons, Material, Slider, CircularProgressIndicator, LinearProgressIndicator;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/safe_app_exit.dart';
import '../../core_abstraction/app_settings_provider.dart';
import '../../widgets/port_ui/port_ui.dart';
import 'tools/minecraft_tool.dart';
import 'tools/minesweeper_tool.dart';
import 'tools/recorder_tool.dart';
import 'tools/youtube_tool.dart';

/// A deliberately small set of "totally essential" VPN utilities.
/// Games are local; YouTube opens in-app WebView and the cassette uses the
/// existing system media decoder. Test seams never open a browser/play sound.
class ParodyToolsMenu extends ConsumerStatefulWidget {
  final RecorderTool Function()? recorderFactory;

  const ParodyToolsMenu({
    super.key,
    this.recorderFactory,
  });

  @override
  ConsumerState<ParodyToolsMenu> createState() => _ParodyToolsMenuState();
}

class _ParodyToolsMenuState extends ConsumerState<ParodyToolsMenu> {
  final _overlay = OverlayPortalController();
  final _link = LayerLink();

  void _closeMenu() {
    _overlay.hide();
    if (mounted) setState(() {});
  }

  void _show(
    String title,
    Widget body, {
    double maxWidth = 420,
    String? description,
  }) {
    _closeMenu();
    showPortDialog<void>(
      context: context,
      builder: (dialogContext) => CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(dialogContext).pop(),
        },
        child: Focus(
          autofocus: true,
          child: PortDialog(
            maxWidth: maxWidth,
            title: Text(title),
            description: Text(
              description ?? 'Пасхалка NN4K. Локальная мини-утилита.',
            ),
            actions: [
              PortButton.outline(
                key: const ValueKey('close-parody-tool'),
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Закрыть'),
              ),
            ],
            child: Material(
              color: Colors.transparent,
              textStyle: PortText.p,
              child: body,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider);
    final entries = <_ToolEntry>[
      _ToolEntry(
        'Фонарик',
        Icons.flashlight_on,
        () => _show('Фонарик дальнего действия', const _Flashlight()),
      ),
      _ToolEntry(
        'Магнитофон',
        Icons.radio,
        () => _show(
          'Магнитофон',
          widget.recorderFactory?.call() ?? const RecorderTool(),
          description: 'Настоящий звук без микрофона и скачивания музыки.',
        ),
      ),
      _ToolEntry(
        'DOOM',
        Icons.sports_esports,
        () => _show('DOOM, но в VPN', const _Doom()),
      ),
      _ToolEntry(
        'Калькулятор',
        Icons.calculate,
        () => _show('Калькулятор', const _Calculator()),
      ),
      _ToolEntry(
        'Minecraft',
        Icons.terrain,
        () => _show(
          'Minecraft Lite · 3D',
          const MinecraftTool(),
          maxWidth: 820,
          description:
              'Лёгкая самостоятельная 3D-песочница без тяжёлого игрового движка.',
        ),
      ),
      _ToolEntry(
        'Ютуб',
        Icons.play_circle_fill,
        () => _show(
          'YouTube',
          const YoutubeTool(),
          maxWidth: 720,
          description: 'Полноценный YouTube внутри приложения (WebView).',
        ),
      ),
      _ToolEntry(
        'Матрица',
        Icons.code,
        () => _show(
          'Матрица',
          const _MatrixRain(),
          description: 'Дождь из символов.',
        ),
      ),
      _ToolEntry(
        'Котики',
        Icons.pets,
        () => _show(
          'Котики',
          const _CatsEasterEgg(),
          description: 'Случайные котики из интернета.',
        ),
      ),
      _ToolEntry(
        'Фейковый хак',
        Icons.bug_report,
              () => _show(
                'Фейковый хак',
                const _FakeHack(),
                description: 'Терминал хакерской имитации.',
              ),
            ),
        _ToolEntry('Сапёр', Icons.grid_on, () {
          final exit = ref.read(safeAppExitProvider);
          _show(
            'Сапёр',
            MinesweeperTool(onLoss: exit.exit),
            maxWidth: 480,
            description:
                'Первый ход безопасен. Проигрыш может закрыть NN4K — см. переключатель ниже.',
          );
        }),
      ];

    // An overflowing Stack can paint outside a 40px trigger, but Flutter will
    // not hit-test that overflow. Put the list in the full-screen Overlay and
    // follow the trigger instead; rows now work with mouse, touch and keyboard.
    return OverlayPortal(
      controller: _overlay,
      overlayChildBuilder: (context) => Positioned.fill(
        child: Shortcuts(
          shortcuts: const {
            SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
          },
          child: Actions(
            actions: {
              DismissIntent: CallbackAction<DismissIntent>(
                onInvoke: (_) {
                  _closeMenu();
                  return null;
                },
              ),
            },
            child: Focus(
              autofocus: true,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      key: const ValueKey('parody-menu-dismiss'),
                      behavior: HitTestBehavior.opaque,
                      onTap: _closeMenu,
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    width: math.min(184, MediaQuery.sizeOf(context).width - 32),
                    child: CompositedTransformFollower(
                      link: _link,
                      showWhenUnlinked: false,
                      targetAnchor: Alignment.topRight,
                      followerAnchor: Alignment.bottomRight,
                      offset: const Offset(0, -8),
                      child: Container(
                        constraints: BoxConstraints(
                          maxHeight: math.max(
                            48,
                            MediaQuery.sizeOf(context).height - 100,
                          ),
                        ),
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: PortColors.popover,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: PortColors.border),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x55000000),
                              blurRadius: 18,
                              offset: Offset(0, 8),
                            ),
                          ],
                        ),
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final entry in entries)
                                _MenuRow(entry: entry),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      child: CompositedTransformTarget(
        link: _link,
        child: PortIconButton.secondary(
          key: const ValueKey('parody-menu-toggle'),
          size: 40,
          icon: Icon(
            _overlay.isShowing ? Icons.close : Icons.grid_view,
            size: 18,
          ),
          onPressed: () {
            _overlay.toggle();
            setState(() {});
          },
        ),
      ),
    );
  }
}

class _ToolEntry {
  final String label;
  final IconData icon;
  final VoidCallback action;
  const _ToolEntry(this.label, this.icon, this.action);
}

class _MenuRow extends StatelessWidget {
  final _ToolEntry entry;
  const _MenuRow({required this.entry});

  @override
  Widget build(BuildContext context) => Shortcuts(
    shortcuts: const {
      SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
      SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
    },
    child: Actions(
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            entry.action();
            return null;
          },
        ),
      },
      child: PortButton.ghost(
        key: ValueKey('parody-tool-${entry.label}'),
        onPressed: entry.action,
        leading: Icon(entry.icon, size: 16, color: PortColors.mutedForeground),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(entry.label, style: PortText.small),
        ),
      ),
    ),
  );
}

class _Flashlight extends StatefulWidget {
  const _Flashlight();
  @override
  State<_Flashlight> createState() => _FlashlightState();
}

class _FlashlightState extends State<_Flashlight> {
  double _distance = 10000;
  double _width = 180;
  double _height = 120;
  bool _enabled = true;
  int _found = 0;
  int _color = 0;
  static const _colors = [
    Color(0xFFFFF5AA),
    Color(0xFF80FFDA),
    Color(0xFFB8C8FF),
  ];
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _beamPreview(_distance, _width, _height),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          PortButton.outline(
            key: const ValueKey('flashlight-toggle'),
            onPressed: () => setState(() => _enabled = !_enabled),
            child: Text(_enabled ? 'Выключить' : 'Включить'),
          ),
          PortButton.outline(
            key: const ValueKey('flashlight-color'),
            onPressed: () =>
                setState(() => _color = (_color + 1) % _colors.length),
            child: Text(['Тёплый луч', 'Неоновый луч', 'Лунный луч'][_color]),
          ),
          PortButton(
            key: const ValueKey('flashlight-scan'),
            onPressed: !_enabled
                ? null
                : () => setState(() {
                    _found += math.max(1, (_width * _height / 1000).round());
                  }),
            child: const Text('Сканировать'),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text('Подсвечено пакетов: $_found', style: PortText.small),
      const SizedBox(height: 12),
      Text('Дальность: ${_distance.round()} км', style: PortText.small),
      Slider(
        key: const ValueKey('flashlight-distance'),
        value: _distance,
        min: 1,
        max: 10000,
        onChanged: (v) => setState(() => _distance = v),
      ),
      Text('Ширина луча: ${_width.round()}°', style: PortText.small),
      Slider(
        key: const ValueKey('flashlight-width'),
        value: _width,
        min: 10,
        max: 360,
        onChanged: (v) => setState(() => _width = v),
      ),
      Text('Высота луча: ${_height.round()} м', style: PortText.small),
      Slider(
        key: const ValueKey('flashlight-height'),
        value: _height,
        min: 5,
        max: 300,
        onChanged: (v) => setState(() => _height = v),
      ),
      Text(
        'Расчёт: можно подсветить примерно ${(_distance * _width * _height / 1500).round()} подозрительных пакетов.',
        style: PortText.muted,
      ),
    ],
  );

  Widget _beamPreview(double distance, double width, double height) =>
      Container(
        height: 126,
        decoration: BoxDecoration(
          color: const Color(0xFF071018),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: PortColors.border),
        ),
        child: Stack(
          children: [
            Positioned(
              left: 18,
              top: 50,
              child: Icon(
                Icons.flashlight_on,
                color: PortColors.foreground,
                size: 32,
              ),
            ),
            if (_enabled)
              Positioned(
                left: 50,
                top: 24 + (150 - height.clamp(5, 150)) * .2,
                child: Transform.rotate(
                  angle: 0.0,
                  child: ClipPath(
                    clipper: _BeamClipper(width / 360),
                    child: Container(
                      width: 320,
                      height: height.clamp(20, 110).toDouble(),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            _colors[_color].withValues(alpha: .8),
                            _colors[_color].withValues(alpha: .02),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              right: 12,
              bottom: 8,
              child: Text('${distance.round()} км', style: PortText.muted),
            ),
          ],
        ),
      );
}

class _BeamClipper extends CustomClipper<Path> {
  final double openness;
  const _BeamClipper(this.openness);
  @override
  Path getClip(Size s) {
    final h = s.height * openness.clamp(.15, 1).toDouble();
    return Path()
      ..moveTo(0, s.height / 2)
      ..lineTo(s.width, s.height / 2 - h / 2)
      ..lineTo(s.width, s.height / 2 + h / 2)
      ..close();
  }

  @override
  bool shouldReclip(_BeamClipper old) => old.openness != openness;
}

class _Doom extends StatefulWidget {
  const _Doom();
  @override
  State<_Doom> createState() => _DoomState();
}

class _DoomState extends State<_Doom> {
  int _health = 100;
  int _demons = 6;
  int _wave = 1;
  int _score = 0;
  int _medkits = 2;
  void _fire() => setState(() {
    if (_demons == 0) return;
    _demons--;
    _score += 10;
    _health = math.max(1, _health - 3).toInt();
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        constraints: const BoxConstraints(minHeight: 145),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF1A0A0A),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'D O O M  //  VPN edition',
              style: TextStyle(letterSpacing: 2, color: Color(0xFFFF6A45)),
            ),
            const SizedBox(height: 24),
            Text(
              _demons == 0
                  ? 'Сеть очищена. Демоны разлогинились.'
                  : 'В туннеле замечено демонов: $_demons',
            ),
            Text('Здоровье роутера: $_health%', style: PortText.muted),
            Text('Волна: $_wave · Очки: $_score', style: PortText.muted),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          PortButton(
            key: const ValueKey('doom-fire'),
            leading: const Icon(Icons.gps_fixed),
            onPressed: _demons == 0 ? null : _fire,
            child: const Text('ПЫЩ'),
          ),
          PortButton.outline(
            key: const ValueKey('doom-medkit'),
            onPressed: _health == 100 || _medkits == 0
                ? null
                : () => setState(() {
                    _health = math.min(100, _health + 15);
                    _medkits--;
                  }),
            child: Text('Аптечка ($_medkits)'),
          ),
          PortButton.outline(
            key: const ValueKey('doom-next-wave'),
            onPressed: _demons != 0
                ? null
                : () => setState(() {
                    _wave++;
                    _demons = math.min(20, 5 + _wave);
                    _medkits = 2;
                  }),
            child: const Text('Новая волна'),
          ),
        ],
      ),
    ],
  );
}

class _Calculator extends StatefulWidget {
  const _Calculator();
  @override
  State<_Calculator> createState() => _CalculatorState();
}

class _CalculatorState extends State<_Calculator> {
  String _screen = '0';
  double? _left;
  String? _op;
  bool _replace = false;
  void _tap(String key) => setState(() {
    if (key == 'C') {
      _screen = '0';
      _left = null;
      _op = null;
      _replace = false;
      return;
    }
    if (key == '⌫') {
      _screen = _screen.length > 1 && double.tryParse(_screen) != null
          ? _screen.substring(0, _screen.length - 1)
          : '0';
      _replace = false;
      return;
    }
    if (key == '±' || key == '÷8') {
      final value = double.tryParse(_screen);
      if (value == null) return;
      _screen = _format(key == '±' ? -value : value / 8);
      if (key == '÷8') {
        _left = null;
        _op = null;
        _replace = true;
      }
      return;
    }
    if ('+-×÷'.contains(key)) {
      if (_op != null && !_replace) _calculate();
      _left = double.tryParse(_screen);
      _op = _left == null ? null : key;
      _replace = true;
      return;
    }
    if (key != '=') {
      if (_replace || double.tryParse(_screen) == null) _screen = '0';
      _replace = false;
      if (key == '.') {
        if (!_screen.contains('.')) _screen += '.';
      } else if (_screen.length < 16) {
        _screen = _screen == '0' ? key : _screen + key;
      }
      return;
    }
    _calculate();
    _replace = true;
  });

  void _calculate() {
    final right = double.tryParse(_screen);
    if (_left == null || _op == null || right == null) return;
    final result = switch (_op) {
      '+' => _left! + right,
      '-' => _left! - right,
      '×' => _left! * right,
      '÷' => right == 0 ? double.nan : _left! / right,
      _ => right,
    };
    _screen = _format(result);
    _left = null;
    _op = null;
  }

  String _format(double result) {
    if (!result.isFinite) return 'ну нельзя';
    if (result.abs() >= 1e12) return result.toStringAsExponential(5);
    return result == result.roundToDouble()
        ? result.toStringAsFixed(0)
        : result
              .toStringAsFixed(8)
              .replaceFirst(RegExp(r'0+$'), '')
              .replaceFirst(RegExp(r'\.$'), '');
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: PortColors.secondary,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          key: const ValueKey('calculator-screen'),
          _screen,
          textAlign: TextAlign.right,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 28),
        ),
      ),
      const SizedBox(height: 8),
      for (final row in const [
        ['⌫', '.', '±', '÷8'],
        ['7', '8', '9', '÷'],
        ['4', '5', '6', '×'],
        ['1', '2', '3', '-'],
        ['C', '0', '=', '+'],
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              for (final key in row)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: PortButton.outline(
                      key: ValueKey('calculator-key-$key'),
                      onPressed: () => _tap(key),
                      child: Text(key),
                    ),
                  ),
                ),
            ],
          ),
        ),
      Text(
        '÷8: Мбит/с → МБ/с. Без округления до целого пакета.',
        style: PortText.muted,
      ),
    ],
  );
}
/// Матрица — дождь из символов (пасхалка).
class _MatrixRain extends StatefulWidget {
  const _MatrixRain();
  @override
  State<_MatrixRain> createState() => _MatrixRainState();
}

class _MatrixRainState extends State<_MatrixRain> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final _random = math.Random();
  final List<_MatrixColumn> _columns = [];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100), // Reduced frame rate from 20fps to 10fps
    )..repeat();

    // Создаём колонки - reduced from 40 to 25 columns
    for (int i = 0; i < 25; i++) {
      _columns.add(_MatrixColumn(
        x: i * 24.0,
        speed: 1.5 + _random.nextDouble() * 3,
        chars: _randomChars(15 + _random.nextInt(15)),
      ));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<String> _randomChars(int count) {
    const chars = 'アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲン0123456789';
    return List.generate(count, (_) => chars[_random.nextInt(chars.length)]);
  }

  @override
  Widget build(BuildContext context) {
    // Fixed height — unbounded height inside SingleChildScrollView breaks layout
    // and makes the dialog's close button unusable.
    return SizedBox(
      height: 300,
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return CustomPaint(
            painter: _MatrixPainter(columns: _columns, controller: _controller),
          );
        },
      ),
    );
  }
}

class _MatrixColumn {
  final double x;
  final double speed;
  final List<String> chars;
  double y = 0;

  _MatrixColumn({required this.x, required this.speed, required this.chars});
}

class _MatrixPainter extends CustomPainter {
  final List<_MatrixColumn> columns;
  final AnimationController controller;

  _MatrixPainter({required this.columns, required this.controller});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final fontSize = 16.0;
    final textPainter = TextPainter(
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.left,
    );

    for (final col in columns) {
      col.y += col.speed;
      if (col.y > size.height + 200) col.y = -200;

      for (int i = 0; i < col.chars.length; i++) {
        final charY = col.y - i * fontSize;
        if (charY < -fontSize || charY > size.height + fontSize) continue;

        final intensity = (1.0 - i / col.chars.length).clamp(0.0, 1.0);
        final color = Color.lerp(
          const Color(0xFF003300),
          const Color(0xFF00FF00),
          intensity,
        )!;
        if (i == 0) {
          // Голова — яркая
          paint.color = const Color(0xFFFFFFFF);
        } else {
          paint.color = color;
        }

        textPainter.text = TextSpan(
          text: col.chars[i],
          style: TextStyle(
            fontSize: fontSize,
            fontFamily: 'monospace',
            color: paint.color,
            height: 1.0,
          ),
        );
        textPainter.layout();
        textPainter.paint(canvas, Offset(col.x, charY));
      }
    }
  }

  @override
  bool shouldRepaint(_MatrixPainter oldDelegate) => true;
}

/// Случайные котики (пасхалка).
class _CatsEasterEgg extends StatefulWidget {
  const _CatsEasterEgg();
  @override
  State<_CatsEasterEgg> createState() => _CatsEasterEggState();
}

class _CatsEasterEggState extends State<_CatsEasterEgg> {
  String? _imageUrl;
  bool _loading = false;

  Future<void> _loadCat() async {
    setState(() => _loading = true);
    try {
      // Используем cataas.com для случайных котиков
      final url = 'https://cataas.com/cat?t=${DateTime.now().millisecondsSinceEpoch}';
      setState(() {
        _imageUrl = url;
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _loadCat();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('Случайные котики из интернета', style: PortText.p),
          PortButton.outline(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Закрыть'),
          ),
        ],
      ),
      const SizedBox(height: 12),
      if (_loading)
        const Center(child: CircularProgressIndicator(strokeWidth: 2))
      else if (_imageUrl != null)
        Container(
          height: 300,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: PortColors.border),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              _imageUrl!,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return const Center(child: CircularProgressIndicator(strokeWidth: 2));
              },
              errorBuilder: (_, __, ___) => const Center(child: Text('Не загрузилось')),
            ),
          ),
        )
      else
        const Center(child: Text('Не удалось загрузить')),
      const SizedBox(height: 12),
      PortButton(
        onPressed: _loadCat,
        child: const Text('Ещё котик'),
      ),
    ],
  );
}

/// Фейковый хакер-терминал (пасхалка).
class _FakeHack extends StatefulWidget {
  const _FakeHack();
  @override
  State<_FakeHack> createState() => _FakeHackState();
}

class _FakeHackState extends State<_FakeHack> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final List<String> _lines = [];
  int _progress = 0;
  final List<String> _messages = [
    'INITIALIZING SECURE CONNECTION...',
    'BYPASSING FIREWALL RULES...',
    'INJECTING PAYLOAD INTO TUN INTERFACE...',
    'SPOOFING MAC ADDRESS...',
    'ESTABLISHING COVERT CHANNEL...',
    'DOWNLOADING ENCRYPTION KEYS...',
    'ROTATING PROXY CHAIN...',
    'MASKING TRAFFIC PATTERNS...',
    'EVADING DEEP PACKET INSPECTION...',
    'ESTABLISHING PERSISTENCE...',
    'EXFILTRATING METADATA...',
    'CLEARING LOGS...',
    'CONNECTION SECURED. WELCOME TO THE MATRIX.',
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat();
    _runSequence();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _runSequence() async {
    for (int i = 0; i < _messages.length; i++) {
      await Future.delayed(Duration(milliseconds: 400 + math.Random().nextInt(300)));
      if (!mounted) return;
      setState(() {
        _lines.add('[OK] ${_messages[i]}');
        _progress = ((i + 1) / _messages.length * 100).round();
      });
    }
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    setState(() {
      _lines.add('');
      _lines.add('> access granted. have a nice day.');
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('FAKE_HACK v1.0 //.nn4k.easter', style: PortText.muted),
      const SizedBox(height: 8),
      Container(
        height: 300,
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF0A0A0A),
          border: Border.all(color: const Color(0xFF00FF00)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LinearProgressIndicator(
              value: _progress / 100,
              backgroundColor: const Color(0xFF003300),
              valueColor: const AlwaysStoppedAnimation(Color(0xFF00FF00)),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                child: Text(
                  _lines.join('\n'),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    color: Color(0xFF00FF00),
                    height: 1.4,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Center(child: Text('Это пасхалка. Реального взлома не происходит.', style: PortText.muted)),
    ],
  );
}





