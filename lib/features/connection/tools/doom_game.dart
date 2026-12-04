import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart' show Focus, FocusNode, Icons;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../../widgets/port_ui/port_ui.dart';

double _hypot(double a, double b) => math.sqrt(a * a + b * b);

/// Минималистичный raycasting-FPS в духе классического DOOM — чистый Dart +
/// CustomPainter, без ассетов и тяжёлых движков (весит ~0 байт в安装包).
/// Управление: WASD — движение, ←/→ — поворот, Space/клик — выстрел,
/// R — перезарядка, H — аптечка, Esc — закрыть (обрабатывает диалог).
class DoomGame extends StatefulWidget {
  const DoomGame({super.key});

  @override
  State<DoomGame> createState() => _DoomGameState();
}

class _DoomGameState extends State<DoomGame> {
  static const _mapWidth = 16;
  static const _mapHeight = 16;
  // 1 — стена, 0 — пол, 2 — колонна/дверь (другой цвет). Три локации,
  // переключаются каждые две волны.
  static const List<List<int>> _levels = [
    // 1. «Туннель» — стартовая карта.
    [
      1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
      1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1,
      1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1,
      1, 0, 0, 0, 0, 0, 1, 0, 0, 1, 1, 1, 0, 0, 0, 1,
      1, 0, 0, 1, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1,
      1, 0, 0, 1, 0, 0, 1, 2, 1, 1, 0, 0, 0, 0, 0, 1,
      1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 1, 1, 0, 1,
      1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1,
      1, 0, 1, 1, 1, 1, 0, 0, 0, 0, 1, 1, 1, 0, 0, 1,
      1, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 1,
      1, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1, 0, 1, 1, 0, 1,
      1, 0, 0, 1, 1, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 1,
      1, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0, 1,
      1, 0, 0, 0, 0, 1, 1, 0, 0, 1, 0, 0, 0, 0, 0, 1,
      1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1,
      1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
    ],
    // 2. «Командный центр» — симметричный зал с колоннами.
    [
      1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
      1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1,
      1, 0, 2, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 2, 0, 1,
      1, 0, 0, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 0, 0, 1,
      1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1,
      1, 0, 1, 1, 0, 0, 0, 2, 2, 0, 0, 0, 1, 1, 0, 1,
      1, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 1,
      1, 0, 0, 0, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 1,
      1, 0, 0, 0, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 1,
      1, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 1,
      1, 0, 1, 1, 0, 0, 0, 2, 2, 0, 0, 0, 1, 1, 0, 1,
      1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1,
      1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1,
      1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1,
      1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1,
      1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
    ],
    // 3. «Склад» — узкие коридоры и тупики.
    [
      1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
      1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1,
      1, 0, 1, 0, 1, 0, 1, 1, 1, 0, 1, 0, 1, 1, 0, 1,
      1, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 1,
      1, 0, 1, 1, 1, 1, 1, 0, 1, 1, 1, 0, 1, 0, 1, 1,
      1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 1,
      1, 1, 1, 1, 1, 0, 1, 2, 1, 0, 1, 1, 1, 1, 0, 1,
      1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 1,
      1, 0, 1, 1, 1, 1, 1, 0, 1, 0, 1, 1, 1, 1, 0, 1,
      1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 1,
      1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1,
      1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1,
      1, 0, 1, 1, 0, 1, 1, 0, 1, 1, 0, 1, 1, 1, 0, 1,
      1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1,
      1, 0, 0, 1, 1, 0, 0, 2, 0, 0, 1, 1, 0, 0, 0, 1,
      1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
    ],
  ];
  static const _locationNames = ['ТУННЕЛЬ', 'КОМАНДНЫЙ ЦЕНТР', 'СКЛАД'];

  final _random = math.Random();
  final _focus = FocusNode();
  Timer? _timer;
  final _keys = <LogicalKeyboardKey>{};

  late double _px, _py, _dirX, _dirY, _planeX, _planeY;
  late List<_Demon> _demons;
  int _health = 100;
  int _armor = 0;
  int _ammo = 12;
  int _score = 0;
  int _wave = 1;
  int _levelIndex = 0;
  int _kills = 0;
  double _shotFlash = 0;
  double _damageFlash = 0;
  String? _message;
  bool _gameOver = false;
  double _bob = 0;

  @override
  void initState() {
    super.initState();
    _spawnPlayer();
    _spawnWave();
    _timer = Timer.periodic(const Duration(milliseconds: 33), (_) => _tick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _focus.dispose();
    super.dispose();
  }

  void _spawnPlayer() {
    // Ищем первую свободную клетку от левого верхнего угла — спавн внутри
    // стены давал сплошную красную стену вместо вида от первого лица.
    var found = false;
    outer:
    for (var y = 1; y < _mapHeight - 1; y++) {
      for (var x = 1; x < _mapWidth - 1; x++) {
        if (_wallAt(x, y)) continue;
        _px = x + 0.5;
        _py = y + 0.5;
        found = true;
        break outer;
      }
    }
    if (!found) {
      _px = 1.5;
      _py = 1.5;
    }
    _dirX = 1;
    _dirY = 0;
    _planeX = 0;
    _planeY = 0.66;
  }

  void _spawnWave() {
    _demons = [];
    final count = math.min(4 + _wave * 2, 14);
    for (var i = 0; i < count; i++) {
      // Ищем свободную клетку подальше от игрока.
      for (var attempt = 0; attempt < 100; attempt++) {
        final x = _random.nextInt(_mapWidth - 2) + 1.5;
        final y = _random.nextInt(_mapHeight - 2) + 1.5;
        if (_wallAt(x.floor(), y.floor())) continue;
        final dist = _hypot(x - _px, y - _py);
        if (dist < 3) continue;
        _demons.add(
          _Demon(
            x: x,
            y: y,
            health: 20 + _wave * 8,
            kind: i % 3 == 0 ? _DemonKind.pink : _DemonKind.imp,
          ),
        );
        break;
      }
    }
    _ammo = math.max(_ammo, 8);
  }

  bool _wallAt(int x, int y) {
    if (x < 0 || y < 0 || x >= _mapWidth || y >= _mapHeight) return true;
    return _levels[_levelIndex][y * _mapWidth + x] != 0;
  }

  void _tick() {
    if (!mounted || _gameOver) return;
    final rot = 2.4 * 0.033;
    final move = 3.0 * 0.033;

    if (_keys.contains(LogicalKeyboardKey.arrowLeft)) _rotate(-rot);
    if (_keys.contains(LogicalKeyboardKey.arrowRight)) _rotate(rot);

    var forward = 0.0;
    var strafe = 0.0;
    if (_keys.contains(LogicalKeyboardKey.keyW)) forward += move;
    if (_keys.contains(LogicalKeyboardKey.keyS)) forward -= move;
    if (_keys.contains(LogicalKeyboardKey.keyA)) strafe -= move;
    if (_keys.contains(LogicalKeyboardKey.keyD)) strafe += move;
    if (forward != 0 || strafe != 0) {
      _move(_dirX * forward + _planeX * strafe / 0.66,
          _dirY * forward + _planeY * strafe / 0.66);
      _bob += 0.35;
    }

    // Демоны медленно идут на игрока и бьют в упор.
    for (final d in _demons) {
      final dx = _px - d.x;
      final dy = _py - d.y;
      final dist = _hypot(dx, dy);
      if (dist > 0.6) {
        final step = math.min(dist - 0.5, (0.45 + _wave * 0.03) * 0.033);
        final nx = d.x + dx / dist * step;
        final ny = d.y + dy / dist * step;
        if (!_wallAt(nx.floor(), d.y.floor())) d.x = nx;
        if (!_wallAt(d.x.floor(), ny.floor())) d.y = ny;
      } else if (_random.nextDouble() < 0.02) {
        _damageFlash = 1;
        _health -= 4 + _wave;
        if (_health <= 0) {
          _health = 0;
          _gameOver = true;
          _message = 'ТЫ ПОГИБ. Очки: $_score. Нажми «Новая игра».';
        }
      }
    }

    if (_shotFlash > 0) _shotFlash -= 0.08;
    if (_damageFlash > 0) _damageFlash -= 0.05;

    if (_demons.isEmpty && !_gameOver) {
      _wave++;
      _score += 100;
      _health = math.min(100, _health + 20);
      _armor += 10;
      // Новая локация каждые 3 волны.
      final nextLevel = ((_wave - 1) ~/ 3) % _levels.length;
      if (nextLevel != _levelIndex) {
        _levelIndex = nextLevel;
        _spawnPlayer();
        _message = 'ЛОКАЦИЯ: ${_locationNames[_levelIndex]}';
      } else {
        _message = 'ВОЛНА $_wave';
      }
      _spawnWave();
    }
    setState(() {});
  }

  void _rotate(double angle) {
    final cos = math.cos(angle);
    final sin = math.sin(angle);
    final nx = _dirX * cos - _dirY * sin;
    _dirY = _dirX * sin + _dirY * cos;
    _dirX = nx;
    final px = _planeX * cos - _planeY * sin;
    _planeY = _planeX * sin + _planeY * cos;
    _planeX = px;
  }

  void _move(double mx, double my) {
    const r = 0.22;
    if (!_wallAt((_px + mx + r).floor(), _py.floor())) _px += mx;
    if (!_wallAt((_px - mx - r).floor(), _py.floor())) _px -= mx;
    if (!_wallAt(_px.floor(), (_py + my + r).floor())) _py += my;
    if (!_wallAt(_px.floor(), (_py - my - r).floor())) _py -= my;
  }

  void _shoot() {
    if (_gameOver) return;
    if (_ammo <= 0) {
      _message = 'НЕТ ПАТРОНОВ — нажми R';
      setState(() {});
      return;
    }
    _ammo--;
    _shotFlash = 1;

    // Хитскан: ищем ближайшего демона в конусе ±0.12 без стены между.
    _Demon? target;
    var best = double.infinity;
    for (final d in _demons) {
      final dx = d.x - _px;
      final dy = d.y - _py;
      final dist = _hypot(dx, dy);
      if (dist > 12 || dist >= best) continue;
      final dot = (dx * _dirX + dy * _dirY) / dist;
      if (dot < 0.985) continue;
      if (_lineBlocked(_px, _py, d.x, d.y)) continue;
      target = d;
      best = dist;
    }
    if (target != null) {
      target.health -= 25;
      _score += 10;
      if (target.health <= 0) {
        _demons.remove(target);
        _kills++;
        _score += 50;
        _health = math.min(100, _health + 2);
        _message = 'ДЕМОН УБИТ';
      }
    }
    setState(() {});
  }

  bool _lineBlocked(double x0, double y0, double x1, double y1) {
    final steps = (_hypot(x1 - x0, y1 - y0) * 8).round();
    for (var i = 1; i < steps; i++) {
      final t = i / steps;
      final x = x0 + (x1 - x0) * t;
      final y = y0 + (y1 - y0) * t;
      if (_wallAt(x.floor(), y.floor())) return true;
    }
    return false;
  }

  void _reload() {
    if (_gameOver) return;
    _ammo = 12;
    _message = 'ПЕРЕЗАРЯДКА';
    setState(() {});
  }

  void _medkit() {
    if (_gameOver || _health >= 100) return;
    _health = math.min(100, _health + 25);
    _message = '+25 ЗДОРОВЬЯ';
    setState(() {});
  }

  void _restart() {
    _health = 100;
    _armor = 0;
    _ammo = 12;
    _score = 0;
    _kills = 0;
    _wave = 1;
    _levelIndex = 0;
    _gameOver = false;
    _message = null;
    _spawnPlayer();
    _spawnWave();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: GestureDetector(
          onTapDown: (_) {
            _focus.requestFocus();
            _shoot();
          },
          child: Focus(
            focusNode: _focus,
            autofocus: true,
            onKeyEvent: (node, event) {
              if (event is KeyDownEvent) {
                _keys.add(event.logicalKey);
                if (event.logicalKey == LogicalKeyboardKey.space) _shoot();
                if (event.logicalKey == LogicalKeyboardKey.keyR) _reload();
                if (event.logicalKey == LogicalKeyboardKey.keyH) _medkit();
                return KeyEventResult.handled;
              }
              if (event is KeyUpEvent) {
                _keys.remove(event.logicalKey);
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: SizedBox(
              height: 300,
              child: CustomPaint(
                painter: _DoomPainter(
                  px: _px,
                  py: _py,
                  dirX: _dirX,
                  dirY: _dirY,
                  planeX: _planeX,
                  planeY: _planeY,
                  demons: _demons,
                  map: _levels[_levelIndex],
                  mapWidth: _mapWidth,
                  mapHeight: _mapHeight,
                  shotFlash: _shotFlash,
                  damageFlash: _damageFlash,
                  bob: _bob,
                ),
                size: Size.infinite,
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _HudChip(label: 'HP', value: '$_health', color: const Color(0xFFF87171)),
          _HudChip(label: 'AR', value: '$_armor', color: const Color(0xFF60A5FA)),
          _HudChip(label: 'AMMO', value: '$_ammo', color: const Color(0xFFFBBF24)),
          Text(
            '${_locationNames[_levelIndex]} · Волна $_wave · Убито $_kills · $_score очков',
            style: PortText.small,
          ),
        ],
      ),
      if (_message != null) ...[
        const SizedBox(height: 6),
        Text(_message!, style: PortText.small.copyWith(color: const Color(0xFFFBBF24))),
      ],
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          PortButton(
            key: const ValueKey('doom-fire'),
            leading: const Icon(Icons.gps_fixed_rounded, size: 14),
            onPressed: _gameOver ? null : _shoot,
            child: const Text('ОГОНЬ (Space)'),
          ),
          PortButton.outline(
            key: const ValueKey('doom-reload'),
            onPressed: _reload,
            child: const Text('Перезарядка (R)'),
          ),
          PortButton.outline(
            key: const ValueKey('doom-medkit'),
            onPressed: _medkit,
            child: const Text('Аптечка (H)'),
          ),
          PortButton.outline(
            onPressed: _restart,
            child: const Text('Новая игра'),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Text(
        'WASD — идти · ←/→ — поворот · Space/клик — стрелять · R — перезарядка · H — аптечка',
        style: PortText.muted,
      ),
    ],
  );
}

class _HudChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _HudChip({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: PortColors.card,
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: PortColors.border),
    ),
    child: Text(
      '$label $value',
      style: PortText.small.copyWith(color: color, fontWeight: FontWeight.bold),
    ),
  );
}

class _Demon {
  double x;
  double y;
  int health;
  final _DemonKind kind;
  _Demon({required this.x, required this.y, required this.health, required this.kind});
}

enum _DemonKind { imp, pink }

class _DoomPainter extends CustomPainter {
  final double px, py, dirX, dirY, planeX, planeY;
  final List<_Demon> demons;
  final List<int> map;
  final int mapWidth, mapHeight;
  final double shotFlash, damageFlash, bob;

  _DoomPainter({
    required this.px,
    required this.py,
    required this.dirX,
    required this.dirY,
    required this.planeX,
    required this.planeY,
    required this.demons,
    required this.map,
    required this.mapWidth,
    required this.mapHeight,
    required this.shotFlash,
    required this.damageFlash,
    required this.bob,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final horizon = h / 2 + math.sin(bob) * 3;

    // Потолок и пол.
    canvas.drawRect(
      Offset.zero & Size(w, horizon),
      Paint()..color = const Color(0xFF241C1C),
    );
    canvas.drawRect(
      Offset(0, horizon) & Size(w, h - horizon),
      Paint()..color = const Color(0xFF3A2A20),
    );

    final zBuffer = List<double>.filled(w.toInt(), double.infinity);
    final columnWidth = 1.0;

    for (var x = 0.0; x < w; x += columnWidth) {
      final cameraX = 2 * x / w - 1;
      final rayX = dirX + planeX * cameraX;
      final rayY = dirY + planeY * cameraX;

      var mapX = px.floor();
      var mapY = py.floor();
      final deltaX = rayX == 0 ? 1e30 : (1 / rayX).abs();
      final deltaY = rayY == 0 ? 1e30 : (1 / rayY).abs();
      final stepX = rayX < 0 ? -1 : 1;
      final stepY = rayY < 0 ? -1 : 1;
      double sideX = rayX < 0 ? (px - mapX) * deltaX : (mapX + 1 - px) * deltaX;
      double sideY = rayY < 0 ? (py - mapY) * deltaY : (mapY + 1 - py) * deltaY;

      int side = 0;
      for (var i = 0; i < 64; i++) {
        if (sideX < sideY) {
          sideX += deltaX;
          mapX += stepX;
          side = 0;
        } else {
          sideY += deltaY;
          mapY += stepY;
          side = 1;
        }
        if (mapX < 0 || mapY < 0 || mapX >= mapWidth || mapY >= mapHeight) break;
        if (map[mapY * mapWidth + mapX] != 0) break;
      }

      final perp = side == 0
          ? (mapX - px + (1 - stepX) / 2) / rayX
          : (mapY - py + (1 - stepY) / 2) / rayY;
      final dist = perp.abs() < 0.0001 ? 0.0001 : perp.abs();
      zBuffer[x.toInt()] = dist;

      final lineHeight = (h / dist).clamp(1.0, h * 6);
      final drawStart = horizon - lineHeight / 2;
      final isColumn = mapY >= 0 &&
          mapY < mapHeight &&
          mapX >= 0 &&
          mapX < mapWidth &&
          map[mapY * mapWidth + mapX] == 2;
      final base = isColumn
          ? const Color(0xFF8B5CF6)
          : (side == 1 ? const Color(0xFF8B3A2A) : const Color(0xFFA64D35));
      final shade = (1 - (dist / 14).clamp(0.0, 1.0)) * 0.75 + 0.25;
      final color = base.withValues(alpha: 1).scaleAlpha(shade);
      canvas.drawRect(
        Rect.fromLTWH(x, drawStart, columnWidth + 0.5, lineHeight),
        Paint()..color = color,
      );
    }

    // Демоны как billboard-спрайты с depth test.
    final sorted = [...demons]
      ..sort((a, b) => _hypot(b.x - px, b.y - py).compareTo(_hypot(a.x - px, a.y - py)));
    for (final d in sorted) {
      final dx = d.x - px;
      final dy = d.y - py;
      final dist = _hypot(dx, dy);
      if (dist < 0.2) continue;
      // Трансформация в пространство камеры.
      final invDet = 1 / (planeX * dirY - dirX * planeY);
      final tx = invDet * (dirY * dx - dirX * dy);
      final ty = invDet * (-planeY * dx + planeX * dy);
      if (ty <= 0.2) continue;
      final screenX = ((w / 2) * (1 + tx / ty)).round();
      final spriteH = (h / ty * 0.9).clamp(2.0, h * 4);
      final spriteW = spriteH * 0.75;
      final top = horizon - spriteH / 2;
      final left = screenX - spriteW / 2;
      final body = d.kind == _DemonKind.pink
          ? const Color(0xFFE879A8)
          : const Color(0xFF9ACD32);
      final shade = (1 - (dist / 12).clamp(0.0, 1.0)) * 0.6 + 0.4;
      for (var x = left.round(); x < left + spriteW && x < w; x++) {
        if (x < 0 || x >= zBuffer.length || ty >= zBuffer[x]) continue;
        canvas.drawRect(
          Rect.fromLTWH(x.toDouble(), top, 1.5, spriteH),
          Paint()..color = body.scaleAlpha(shade),
        );
      }
      // Глаза.
      if (spriteH > 12) {
        final eyePaint = Paint()..color = const Color(0xFFFF3B30);
        final eyeSize = spriteH * 0.09;
        canvas.drawRect(
          Rect.fromLTWH(left + spriteW * 0.25, top + spriteH * 0.2, eyeSize, eyeSize),
          eyePaint,
        );
        canvas.drawRect(
          Rect.fromLTWH(left + spriteW * 0.6, top + spriteH * 0.2, eyeSize, eyeSize),
          eyePaint,
        );
      }
    }

    // Прицел.
    final cross = Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.8);
    final cx = w / 2;
    final cy = horizon;
    canvas.drawRect(Rect.fromLTWH(cx - 1, cy - 9, 2, 6), cross);
    canvas.drawRect(Rect.fromLTWH(cx - 1, cy + 3, 2, 6), cross);
    canvas.drawRect(Rect.fromLTWH(cx - 9, cy - 1, 6, 2), cross);
    canvas.drawRect(Rect.fromLTWH(cx + 3, cy - 1, 6, 2), cross);

    // Вспышка выстрела.
    if (shotFlash > 0) {
      canvas.drawCircle(
        Offset(cx, h - 6),
        28 * shotFlash,
        Paint()..color = const Color(0xFFFFD166).withValues(alpha: shotFlash * 0.8),
      );
    }
    if (damageFlash > 0) {
      canvas.drawRect(
        Offset.zero & Size(w, h),
        Paint()..color = const Color(0xFFFF0000).withValues(alpha: damageFlash * 0.28),
      );
    }

    // Мини-карта.
    final cell = 5.0;
    final pad = 6.0;
    for (var y = 0; y < mapHeight; y++) {
      for (var x = 0; x < mapWidth; x++) {
        if (map[y * mapWidth + x] == 0) continue;
        canvas.drawRect(
          Rect.fromLTWH(pad + x * cell, pad + y * cell, cell - 0.5, cell - 0.5),
          Paint()..color = const Color(0x88FFFFFF),
        );
      }
    }
    for (final d in demons) {
      canvas.drawRect(
        Rect.fromLTWH(pad + d.x * cell - 1, pad + d.y * cell - 1, 3, 3),
        Paint()..color = const Color(0xFFFF3B30),
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(pad + px * cell - 1, pad + py * cell - 1, 3, 3),
      Paint()..color = const Color(0xFF38BDF8),
    );
  }

  @override
  bool shouldRepaint(_DoomPainter old) => true;
}

extension on Color {
  Color scaleAlpha(double factor) => withValues(alpha: (a * factor).clamp(0.0, 1.0));
}
