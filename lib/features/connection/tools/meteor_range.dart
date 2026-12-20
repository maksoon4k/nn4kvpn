import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../../widgets/port_ui/port_ui.dart';

const _world = Size(640, 300);
const _anchor = Offset(108, 222);
const _deck = 273.0;
const _gravity = Offset(0, 360);
const _orbRadius = 9.0;
const _levels = [
  [Offset(290, 223), Offset(405, 181), Offset(540, 226)],
  [Offset(268, 154), Offset(367, 227), Offset(459, 129), Offset(538, 199)],
  [
    Offset(265, 224),
    Offset(340, 112),
    Offset(408, 186),
    Offset(486, 141),
    Offset(553, 228),
  ],
];

class MeteorRange extends StatefulWidget {
  const MeteorRange({super.key});

  @override
  State<MeteorRange> createState() => _MeteorRangeState();
}

class _MeteorRangeState extends State<MeteorRange>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  int _level = 0;
  int _shots = 6;
  final _hits = <int>{};
  Offset _pull = Offset.zero;
  Offset? _orb;
  Offset _velocity = Offset.zero;
  Duration _lastTick = Duration.zero;
  double _flightTime = 0;
  bool _dragging = false;

  bool get _cleared => _hits.length == _levels[_level].length;
  bool get _finished => _cleared || (_shots == 0 && _orb == null);

  void _aim(Offset point) {
    final offset = point - _anchor;
    final pull = Offset(math.min(offset.dx, 0), offset.dy);
    setState(
      () => _pull = pull.distance > 94 ? pull * (94 / pull.distance) : pull,
    );
  }

  void _launch() {
    if (_orb != null || _finished || _pull.distance < 10) return;
    setState(() {
      _shots--;
      _orb = _anchor + _pull;
      _velocity = -_pull * 6.7;
      _lastTick = Duration.zero;
      _flightTime = 0;
      _pull = Offset.zero;
    });
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    final total = ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _lastTick = elapsed;
    if (total == 0) return;
    setState(() {
      // Small substeps prevent a fast projectile skipping over a target.
      final steps = (total / 0.008).ceil();
      final dt = total / steps;
      for (var step = 0; step < steps; step++) {
        final position = _orb! + _velocity * dt + _gravity * (0.5 * dt * dt);
        _velocity += _gravity * dt;
        _orb = position;
        if (position.dy > _deck - _orbRadius && _velocity.dy > 0) {
          _orb = Offset(position.dx, _deck - _orbRadius);
          _velocity = Offset(_velocity.dx * 0.72, -_velocity.dy * 0.48);
        }
        for (final (index, target) in _levels[_level].indexed) {
          if ((_orb! - target).distanceSquared <= 27 * 27) _hits.add(index);
        }
        if (_cleared ||
            position.dx > _world.width + 24 ||
            position.dx < -30 ||
            _velocity.distance < 24 ||
            _flightTime >= 5) {
          _orb = null;
          _ticker.stop();
          break;
        }
        _flightTime += dt;
      }
    });
  }

  void _reset({bool next = false}) {
    _ticker.stop();
    setState(() {
      if (next) _level = (_level + 1) % _levels.length;
      _hits.clear();
      _shots = 6;
      _orb = null;
      _pull = Offset.zero;
      _dragging = false;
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
      const SingleActivator(LogicalKeyboardKey.arrowUp): () {
        if (_orb == null && !_finished) {
          _aim(_anchor + Offset(_pull.dx == 0 ? -62 : _pull.dx, _pull.dy + 7));
        }
      },
      const SingleActivator(LogicalKeyboardKey.arrowDown): () {
        if (_orb == null && !_finished) {
          _aim(_anchor + Offset(_pull.dx == 0 ? -62 : _pull.dx, _pull.dy - 7));
        }
      },
      const SingleActivator(LogicalKeyboardKey.space): () {
        if (_pull == Offset.zero && !_finished && _orb == null) {
          _aim(_anchor + const Offset(-65, 24));
        }
        _launch();
      },
    },
    child: Focus(
      autofocus: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              Text(
                'Этап ${_level + 1} / ${_levels.length}',
                style: PortText.small,
              ),
              Text(
                'Заряды: $_shots',
                key: const ValueKey('meteor-shots'),
                style: PortText.muted,
              ),
              Text(
                'Маяки: ${_hits.length} / ${_levels[_level].length}',
                style: PortText.muted,
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: _world.aspectRatio,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  Offset position(Offset local) => Offset(
                    _world.width * local.dx / constraints.maxWidth,
                    _world.height * local.dy / constraints.maxHeight,
                  );
                  return GestureDetector(
                    key: const ValueKey('meteor-range-board'),
                    behavior: HitTestBehavior.opaque,
                    onPanDown: (event) {
                      _dragging =
                          _orb == null &&
                          !_finished &&
                          (position(event.localPosition) - _anchor).distance <
                              45;
                    },
                    onPanUpdate: (event) {
                      if (_dragging) _aim(position(event.localPosition));
                    },
                    onPanEnd: (_) {
                      if (!_dragging) return;
                      _dragging = false;
                      _launch();
                      if (_orb == null) setState(() => _pull = Offset.zero);
                    },
                    onPanCancel: () {
                      _dragging = false;
                      setState(() => _pull = Offset.zero);
                    },
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _RangePainter(
                          targets: _levels[_level],
                          hits: Set.of(_hits),
                          pull: _pull,
                          projectile: _orb,
                          canLaunch: !_finished && _orb == null,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (_cleared)
                PortButton(
                  key: const ValueKey('meteor-next'),
                  onPressed: () => _reset(next: true),
                  child: Text(
                    _level + 1 == _levels.length ? 'Сначала' : 'Следующий этап',
                  ),
                ),
              PortButton.outline(
                key: const ValueKey('meteor-retry'),
                onPressed: _reset,
                child: const Text('Заново'),
              ),
              if (_finished)
                Text(
                  _cleared ? 'Все маяки сбиты' : 'Заряды закончились',
                  style: PortText.small,
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _RangePainter extends CustomPainter {
  final List<Offset> targets;
  final Set<int> hits;
  final Offset pull;
  final Offset? projectile;
  final bool canLaunch;

  const _RangePainter({
    required this.targets,
    required this.hits,
    required this.pull,
    required this.projectile,
    required this.canLaunch,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _world.width, size.height / _world.height);
    final bounds = Offset.zero & _world;
    final fill = Paint();
    canvas.drawRect(
      bounds,
      fill
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF151D43), Color(0xFF5C4266), Color(0xFFDD856E)],
          stops: [0, 0.64, 1],
        ).createShader(bounds),
    );
    fill.shader = null;
    canvas.drawCircle(
      const Offset(468, 83),
      47,
      fill..color = const Color(0xFFF9C791),
    );
    for (var i = 0; i < 38; i++) {
      final at = Offset((29 + i * 137) % 640, (13 + i * 37) % 110);
      canvas.drawCircle(
        at,
        i.isEven ? 1 : 0.55,
        fill..color = const Color(0x88FFF2E5),
      );
    }
    final ridge = Path()
      ..moveTo(0, 224)
      ..lineTo(69, 169)
      ..lineTo(118, 189)
      ..lineTo(216, 112)
      ..lineTo(298, 187)
      ..lineTo(376, 146)
      ..lineTo(470, 221)
      ..lineTo(560, 158)
      ..lineTo(640, 195)
      ..lineTo(640, 300)
      ..lineTo(0, 300)
      ..close();
    canvas.drawPath(ridge, fill..color = const Color(0xFF443751));
    final foreground = Path()
      ..moveTo(0, 254)
      ..lineTo(94, 247)
      ..lineTo(170, 265)
      ..lineTo(267, 248)
      ..lineTo(357, 260)
      ..lineTo(506, 246)
      ..lineTo(640, 258)
      ..lineTo(640, 300)
      ..lineTo(0, 300)
      ..close();
    canvas.drawPath(foreground, fill..color = const Color(0xFF272841));
    canvas.drawRect(
      const Rect.fromLTWH(0, _deck, 640, 27),
      fill..color = const Color(0xFF181F35),
    );
    canvas.drawLine(
      const Offset(0, _deck),
      const Offset(640, _deck),
      Paint()
        ..color = const Color(0xFFB97470)
        ..strokeWidth = 2,
    );
    for (final (index, target) in targets.indexed) {
      final hit = hits.contains(index);
      final color = hit ? const Color(0xFF4A4864) : const Color(0xFF92F0CB);
      canvas.drawCircle(target, 23, fill..color = color.withAlpha(35));
      canvas.drawCircle(
        target,
        16,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      final diamond = Path()
        ..moveTo(target.dx, target.dy - 10)
        ..lineTo(target.dx + 8, target.dy)
        ..lineTo(target.dx, target.dy + 10)
        ..lineTo(target.dx - 8, target.dy)
        ..close();
      canvas.drawPath(diamond, fill..color = color);
    }
    final launcher = Paint()
      ..color = const Color(0xFFB0A6CF)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    final front = _anchor + const Offset(9, -6);
    final rear = _anchor + const Offset(-9, -6);
    canvas.drawLine(
      _anchor + const Offset(0, 45),
      _anchor + const Offset(0, 14),
      launcher,
    );
    canvas.drawLine(_anchor + const Offset(0, 14), front, launcher);
    canvas.drawLine(_anchor + const Offset(0, 14), rear, launcher);
    if (canLaunch) {
      final start = _anchor + pull;
      final sling = Paint()
        ..color = const Color(0xFFEAC289)
        ..strokeWidth = 2.5;
      canvas.drawLine(front, start, sling);
      canvas.drawLine(rear, start, sling);
      if (pull.distance >= 10) {
        for (var i = 1; i < 21; i++) {
          final time = i * 0.055;
          final dot =
              start - pull * (6.7 * time) + _gravity * (0.5 * time * time);
          if (dot.dy > _deck) break;
          canvas.drawCircle(
            dot,
            2.3 - i * 0.07,
            fill..color = Color.fromARGB(215 - i * 8, 255, 227, 173),
          );
        }
      }
    }
    final orb = projectile ?? (canLaunch ? _anchor + pull : null);
    if (orb != null) {
      canvas.drawCircle(orb, 17, fill..color = const Color(0x55FFC987));
      canvas.drawCircle(
        orb,
        _orbRadius,
        fill
          ..shader = ui.Gradient.radial(
            orb - const Offset(3, 3),
            15,
            const [Color(0xFFFFF3BB), Color(0xFFFC9A5D)],
            const [0, 1],
          ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RangePainter oldDelegate) => true;
}
