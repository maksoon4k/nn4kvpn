import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../../widgets/port_ui/port_ui.dart';

// The docking gates approach the top of the orbit. True blocks the outside.
const _gates = [
  true,
  false,
  false,
  true,
  true,
  false,
  true,
  false,
  true,
  true,
  false,
  false,
  true,
  false,
  true,
  false,
];
const _interval = 1.05;
const _firstGate = 2.0;

class OrbitCourier extends StatefulWidget {
  const OrbitCourier({super.key});

  @override
  State<OrbitCourier> createState() => _OrbitCourierState();
}

class _OrbitCourierState extends State<OrbitCourier>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  double _time = 0;
  int _cleared = 0;
  bool _outer = false;
  bool _failed = false;

  bool get _won => _cleared == _gates.length;

  void _start() {
    if (_ticker.isActive) return;
    setState(() {
      _lastTick = Duration.zero;
      _time = 0;
      _cleared = 0;
      _outer = false;
      _failed = false;
    });
    _ticker.start();
  }

  void _switchOrbit() {
    if (_ticker.isActive) setState(() => _outer = !_outer);
  }

  void _tick(Duration elapsed) {
    final dt = ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _lastTick = elapsed;
    setState(() {
      _time += dt;
      if (_time < _firstGate + _cleared * _interval) return;
      if (_outer == _gates[_cleared]) {
        _failed = true;
        _ticker.stop();
        return;
      }
      _cleared++;
      if (_won) _ticker.stop();
    });
  }

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.space): () =>
          _ticker.isActive ? _switchOrbit() : _start(),
    },
    child: Focus(
      autofocus: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Шлюзы: $_cleared / ${_gates.length}',
                  key: const ValueKey('orbit-progress'),
                  style: PortText.small,
                ),
              ),
              Text(
                _outer ? 'Внешняя орбита' : 'Внутренняя орбита',
                style: PortText.muted,
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: 2.12,
              child: GestureDetector(
                key: const ValueKey('courier-board'),
                behavior: HitTestBehavior.opaque,
                onTap: _ticker.isActive ? _switchOrbit : null,
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _OrbitPainter(
                      time: _time,
                      gate: _cleared,
                      outer: _outer,
                      failed: _failed,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!_ticker.isActive)
                PortButton(
                  key: const ValueKey('orbit-start'),
                  onPressed: _start,
                  child: Text(_failed || _won ? 'Ещё раз' : 'Старт'),
                ),
              if (_ticker.isActive)
                PortButton.outline(
                  key: const ValueKey('orbit-switch'),
                  onPressed: _switchOrbit,
                  child: const Text('Сменить орбиту'),
                ),
              if (_won) Text('Посылка доставлена', style: PortText.small),
              if (_failed) Text('Шлюз перекрыл орбиту', style: PortText.small),
            ],
          ),
        ],
      ),
    ),
  );
}

class _OrbitPainter extends CustomPainter {
  final double time;
  final int gate;
  final bool outer;
  final bool failed;

  const _OrbitPainter({
    required this.time,
    required this.gate,
    required this.outer,
    required this.failed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const teal = Color(0xFF66F0DD);
    const rose = Color(0xFFFF867F);
    final center = size.center(Offset.zero);
    final outerRadius = size.height * 0.43;
    final innerRadius = outerRadius * 0.67;
    final paint = Paint();
    canvas.drawRect(
      Offset.zero & size,
      paint
        ..shader = RadialGradient(
          radius: 0.72,
          colors: const [
            Color(0xFF243751),
            Color(0xFF131A31),
            Color(0xFF101322),
          ],
        ).createShader(Offset.zero & size),
    );
    paint.shader = null;
    for (var i = 0; i < 87; i++) {
      canvas.drawCircle(
        Offset(
          size.width * ((i * 73 + 19) % 97) / 97,
          size.height * ((i * 37 + 13) % 89) / 89,
        ),
        i.isEven ? 0.9 : 0.45,
        paint..color = const Color(0x779EC5F0),
      );
    }
    for (final radius in [innerRadius, outerRadius]) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = const Color(0xFF3F5C78)
          ..strokeWidth = 1.3
          ..style = PaintingStyle.stroke,
      );
    }
    final planet = Rect.fromCircle(center: center, radius: innerRadius * 0.58);
    canvas.drawCircle(
      center,
      planet.width / 2,
      paint
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF8C9CD1), Color(0xFF3A577B), Color(0xFF18263D)],
        ).createShader(planet),
    );
    paint.shader = null;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.25);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: planet.width * 1.45,
        height: planet.height * 0.37,
      ),
      Paint()
        ..color = const Color(0x886EBDCC)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.restore();
    for (var i = gate; i < math.min(gate + 3, _gates.length); i++) {
      final remaining = _firstGate + i * _interval - time;
      final angle = -math.pi / 2 - remaining.clamp(0.0, 4.0) * 1.18;
      final radius = _gates[i] ? outerRadius : innerRadius;
      final at = center + Offset(math.cos(angle), math.sin(angle)) * radius;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        angle - 0.17,
        0.34,
        false,
        Paint()
          ..color = rose.withAlpha(i == gate ? 230 : 130)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(at, 4, paint..color = const Color(0xFFFFC1A5));
    }
    final craft = center - Offset(0, outer ? outerRadius : innerRadius);
    final color = failed ? rose : teal;
    canvas.drawCircle(craft, 13, paint..color = color.withAlpha(45));
    final ship = Path()
      ..moveTo(craft.dx + 9, craft.dy)
      ..lineTo(craft.dx - 5, craft.dy + 6)
      ..lineTo(craft.dx - 2, craft.dy)
      ..lineTo(craft.dx - 5, craft.dy - 6)
      ..close();
    canvas.drawPath(ship, paint..color = color);
  }

  @override
  bool shouldRepaint(covariant _OrbitPainter oldDelegate) =>
      oldDelegate.time != time ||
      oldDelegate.gate != gate ||
      oldDelegate.outer != outer ||
      oldDelegate.failed != failed;
}
