import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Полноэкранный фон на fragment-шейдере (`uSize: vec2`, `uTime: float` —
/// уровень 0 и 1 float-юниформов соответственно) — общая обвязка для
/// прототипов вроде "Color Bends"/"Simple Gradient"/"Galaxy". См.
/// ROADMAP.md, "Фон — шейдерные эффекты".
class ShaderBackground extends StatefulWidget {
  final String assetPath;

  const ShaderBackground({super.key, required this.assetPath});

  @override
  State<ShaderBackground> createState() => _ShaderBackgroundState();
}

class _ShaderBackgroundState extends State<ShaderBackground>
    with SingleTickerProviderStateMixin {
  ui.FragmentShader? _shader;
  late final Ticker _ticker;
  final _elapsed = ValueNotifier<Duration>(Duration.zero);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      if (elapsed - _elapsed.value >= const Duration(milliseconds: 32)) {
        _elapsed.value = elapsed;
      }
    });
    _loadShader();
  }

  @override
  void didUpdateWidget(covariant ShaderBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.assetPath != widget.assetPath) _loadShader();
  }

  Future<void> _loadShader() async {
    final path = widget.assetPath;
    try {
      final program = await ui.FragmentProgram.fromAsset(path);
      if (!mounted || widget.assetPath != path) return;
      final previous = _shader;
      setState(() => _shader = program.fragmentShader());
      if (previous != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
      }
      _syncTicker();
    } on Exception catch (error, stack) {
      if (mounted && widget.assetPath == path) {
        FlutterError.reportError(
          FlutterErrorDetails(exception: error, stack: stack),
        );
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  void _syncTicker() {
    final animate =
        TickerMode.valuesOf(context).enabled &&
        !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    if (_shader != null && animate) {
      if (!_ticker.isActive) {
        _elapsed.value = Duration.zero;
        _ticker.start();
      }
    } else {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _shader?.dispose();
    _elapsed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader;
    if (shader == null) return const SizedBox.shrink();
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _ShaderPainter(shader, _elapsed),
      ),
    );
  }
}

class _ShaderPainter extends CustomPainter {
  final ui.FragmentShader shader;
  final ValueNotifier<Duration> elapsed;
  final Paint _paint;

  _ShaderPainter(this.shader, this.elapsed)
    : _paint = (Paint()..shader = shader),
      super(repaint: elapsed);

  @override
  void paint(Canvas canvas, Size size) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(
        2,
        elapsed.value.inMicroseconds / Duration.microsecondsPerSecond,
      );
    canvas.drawRect(Offset.zero & size, _paint);
  }

  @override
  bool shouldRepaint(covariant _ShaderPainter oldDelegate) =>
      oldDelegate.shader != shader;
}
