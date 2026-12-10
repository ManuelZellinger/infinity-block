import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/autumn_background.dart';

/// Infinity Fruit – Fruit-Merge-Puzzle im Suika-Stil
///
/// Früchte fallen in eine Kiste, gleiche Früchte verschmelzen zur nächsten
/// Stufe. Mit weicher Kreisphysik, Gesichtern, Partikeln und Game-Over-Linie.
class FruitMergeScreen extends StatefulWidget {
  const FruitMergeScreen({super.key});

  @override
  State<FruitMergeScreen> createState() => _FruitMergeScreenState();
}

const List<Color> _fruitColors = [
  Color(0xFFE53935), // Kirsche
  Color(0xFFFF5252), // Erdbeere
  Color(0xFF8E24AA), // Weintraube
  Color(0xFFFF9800), // Mandarine
  Color(0xFFFB8C00), // Orange
  Color(0xFFD32F2F), // Apfel
  Color(0xFFCDDC39), // Birne
  Color(0xFFFF8A65), // Pfirsich
  Color(0xFFFFD54F), // Ananas
  Color(0xFF9CCC65), // Melone
  Color(0xFF43A047), // Wassermelone
];

const List<double> _fruitRadii = [
  16,
  21,
  26,
  31,
  37,
  44,
  51,
  59,
  68,
  78,
  90,
];

const List<String> _fruitNames = [
  'Kirsche',
  'Erdbeere',
  'Weintraube',
  'Mandarine',
  'Orange',
  'Apfel',
  'Birne',
  'Pfirsich',
  'Ananas',
  'Melone',
  'Wassermelone',
];

class _Fruit {
  double x, y, vx = 0, vy = 0;
  final double r;
  final int type;
  double age = 0;
  double pop = 1;
  bool dead = false;
  _Fruit(this.x, this.y, this.r, this.type);
}

class _Burst {
  final Offset pos;
  final Color color;
  double t = 0;
  final double maxR;
  final int type;
  _Burst(this.pos, this.color, this.maxR, this.type);
}

class _FruitMergeScreenState extends State<FruitMergeScreen>
    with SingleTickerProviderStateMixin {
  final Random _rng = Random();
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  final List<_Fruit> _fruits = [];
  final List<_Burst> _bursts = [];
  Size _box = Size.zero;
  double _lineY = 100;
  double _dropX = 0;
  bool _aiming = false;
  int _current = 0;
  int _next = 0;
  int _score = 0;
  int _best = 0;
  bool _over = false;
  double _overTimer = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
    _current = _randomType();
    _next = _randomType();
    _loadBest();
  }

  Future<void> _loadBest() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _best = p.getInt('fruit_best') ?? 0);
  }

  Future<void> _saveBest() async {
    if (_score <= _best) return;
    _best = _score;
    final p = await SharedPreferences.getInstance();
    await p.setInt('fruit_best', _best);
  }

  int _randomType() => _rng.nextInt(5);

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration d) {
    final dt = min(1 / 30, (d - _last).inMicroseconds / 1e6);
    _last = d;
    if (dt <= 0) return;
    if (!_over) {
      final steps = 3;
      for (var s = 0; s < steps; s++) {
        _step(dt / steps);
      }
    }
    for (final b in _bursts) {
      b.t += dt * 1.6;
    }
    _bursts.removeWhere((b) => b.t >= 1);
    setState(() {});
  }

  void _step(double h) {
    const gravity = 1800.0;
    for (final f in _fruits) {
      f.age += h;
      f.vy += gravity * h;
      f.vx *= 0.998;
      f.x += f.vx * h;
      f.y += f.vy * h;
      if (f.pop < 1) f.pop = min(1, f.pop + h * 4);

      if (_box.width <= 0) continue;
      if (f.x - f.r < 0) {
        f.x = f.r;
        f.vx = f.vx.abs() * 0.35;
      }
      if (f.x + f.r > _box.width) {
        f.x = _box.width - f.r;
        f.vx = -f.vx.abs() * 0.35;
      }
      if (f.y + f.r > _box.height) {
        f.y = _box.height - f.r;
        if (f.vy > 0) f.vy = -f.vy * 0.18;
        f.vx *= 0.94;
        if (f.vy.abs() < 30) f.vy = 0;
      }
    }

    // Kollisionen
    final merged = <_Fruit>{};
    final adds = <_Fruit>[];
    for (var i = 0; i < _fruits.length; i++) {
      final a = _fruits[i];
      if (a.dead) continue;
      for (var j = i + 1; j < _fruits.length; j++) {
        final b = _fruits[j];
        if (b.dead || a.dead) continue;
        var dx = b.x - a.x;
        var dy = b.y - a.y;
        final dist = sqrt(dx * dx + dy * dy);
        final minD = a.r + b.r;
        if (dist >= minD || dist < 0.0001) continue;

        if (a.type == b.type && !merged.contains(a) && !merged.contains(b)) {
          merged.add(a);
          merged.add(b);
          final type = a.type;
          final nx = (a.x + b.x) / 2;
          final ny = (a.y + b.y) / 2;
          if (type < _fruitNames.length - 1) {
            final nf = _Fruit(nx, ny, _fruitRadii[type + 1], type + 1)
              ..vx = (a.vx + b.vx) * 0.3
              ..vy = min(a.vy, b.vy) * 0.3 - 60
              ..pop = 0.55;
            adds.add(nf);
            _score += (type + 1) * 10;
            _bursts.add(_Burst(
              Offset(nx, ny),
              _fruitColors[type + 1],
              _fruitRadii[type + 1] * 1.7,
              type + 1,
            ));
            HapticFeedback.lightImpact();
            if (type + 1 == _fruitNames.length - 1) {
              _score += 500;
            }
          } else {
            _score += 300;
            _bursts.add(_Burst(
              Offset(nx, ny),
              _fruitColors[type],
              a.r * 2.2,
              type,
            ));
          }
          continue;
        }

        dx = b.x - a.x;
        dy = b.y - a.y;
        final d2 = sqrt(dx * dx + dy * dy);
        if (d2 < 0.0001) continue;
        final nx = dx / d2;
        final ny = dy / d2;
        final overlap = minD - d2;
        final ma = a.r * a.r;
        final mb = b.r * b.r;
        final mt = ma + mb;
        a.x -= nx * overlap * (mb / mt);
        a.y -= ny * overlap * (mb / mt);
        b.x += nx * overlap * (ma / mt);
        b.y += ny * overlap * (ma / mt);

        final rvx = b.vx - a.vx;
        final rvy = b.vy - a.vy;
        final vn = rvx * nx + rvy * ny;
        if (vn < 0) {
          final imp = -(1 + 0.12) * vn / (1 / ma + 1 / mb);
          a.vx -= imp * nx / ma;
          a.vy -= imp * ny / ma;
          b.vx += imp * nx / mb;
          b.vy += imp * ny / mb;
          // tangentiale Reibung
          final tx = -ny;
          final ty = nx;
          final vt = rvx * tx + rvy * ty;
          a.vx += tx * vt * 0.08;
          a.vy += ty * vt * 0.08;
          b.vx -= tx * vt * 0.08;
          b.vy -= ty * vt * 0.08;
        }
      }
    }
    if (merged.isNotEmpty) {
      for (final f in merged) {
        f.dead = true;
      }
      _fruits.removeWhere((f) => f.dead);
      _fruits.addAll(adds);
    }

    // Game Over prüfen
    var anyOver = false;
    for (final f in _fruits) {
      if (f.age > 1.0 && f.y - f.r < _lineY && f.vy.abs() < 260) {
        anyOver = true;
        break;
      }
    }
    if (anyOver) {
      _overTimer += h;
      if (_overTimer > 1.6) _gameOver();
    } else {
      _overTimer = max(0, _overTimer - h * 0.5);
    }
  }

  void _gameOver() {
    if (_over) return;
    _over = true;
    _saveBest();
    HapticFeedback.heavyImpact();
  }

  void _drop() {
    if (_over || _box.width <= 0) return;
    final x =
        _dropX.clamp(_fruitRadii[_current], _box.width - _fruitRadii[_current]);
    _fruits.add(
      _Fruit(x, _lineY * 0.35, _fruitRadii[_current], _current)..vy = 120,
    );
    setState(() {
      _current = _next;
      _next = _randomType();
      _aiming = false;
    });
    HapticFeedback.selectionClick();
  }

  void _restart() {
    setState(() {
      _fruits.clear();
      _bursts.clear();
      _score = 0;
      _over = false;
      _overTimer = 0;
      _current = _randomType();
      _next = _randomType();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF120A18),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2A1330), Color(0xFF120A18), Color(0xFF1B0F24)],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              const Positioned.fill(child: AutumnBackground(intensity: 0.35)),
              Column(
                children: [
                  _topBar(),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: 520,
                          maxHeight: 780,
                        ),
                        child: _gameArea(),
                      ),
                    ),
                  ),
                  _bottomBar(),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'INFINITY FRUIT',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
              Text(
                'Fruit Merge',
                style: TextStyle(
                  color: Colors.white38,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.4,
                ),
              ),
            ],
          ),
          const Spacer(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$_score',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  height: 1,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'BEST $_best',
                style: const TextStyle(
                  color: Color(0xFFFFB74D),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _gameArea() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth - 24;
        final h = constraints.maxHeight;
        if (_box != Size(w, h)) {
          _box = Size(w, h);
          _lineY = 96;
          _dropX = w / 2;
          for (final f in _fruits) {
            f.x = f.x.clamp(f.r, w - f.r);
            f.y = f.y.clamp(-100.0, h - f.r);
          }
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) {
              setState(() {
                _dropX = d.localPosition.dx;
                _aiming = true;
              });
            },
            onTapUp: (_) => _drop(),
            onPanStart: (d) {
              setState(() {
                _dropX = d.localPosition.dx;
                _aiming = true;
              });
            },
            onPanUpdate: (d) {
              setState(() {
                _dropX = d.localPosition.dx;
              });
            },
            onPanEnd: (_) => _drop(),
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF24102B), Color(0xFF160A1C)],
                ),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: const Color(0xFFFFB74D).withOpacity(0.35),
                  width: 1.4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.4),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _FruitPainter(
                        fruits: _fruits,
                        bursts: _bursts,
                        lineY: _lineY,
                        dropX: _dropX,
                        current: _current,
                        aiming: _aiming,
                        over: _over,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 12,
                    child: Row(
                      children: [
                        _nextPreview(),
                        const SizedBox(width: 10),
                        Text(
                          'NÄCHSTE: ${_fruitNames[_next]}',
                          style: const TextStyle(
                            color: Colors.white38,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_over) _overlay(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _nextPreview() {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withOpacity(0.12)),
      ),
      child: Center(
        child: SizedBox(
          width: 30,
          height: 30,
          child: CustomPaint(
            painter: _SingleFruitPainter(
              color: _fruitColors[_next],
              type: _next,
              r: 15,
            ),
          ),
        ),
      ),
    );
  }

  Widget _overlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withOpacity(0.6),
        child: Center(
          child: Container(
            width: 300,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF3A1A44), Color(0xFF160A1C)],
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: const Color(0xFFFFB74D)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'KISTE VOLL!',
                  style: TextStyle(
                    color: Color(0xFFFFB74D),
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  '$_score',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 52,
                    height: 1,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Text(
                  'PUNKTE',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'BEST $_best',
                  style: const TextStyle(
                    color: Color(0xFFFFB74D),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _restart,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFFB74D),
                      foregroundColor: const Color(0xFF2A1300),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.replay_rounded),
                    label: const Text(
                      'NOCHMAL',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(
                    'Menü',
                    style: TextStyle(color: Colors.white54),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bottomBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
      child: Column(
        children: [
          Text(
            'Tippen oder ziehen und loslassen',
            style: TextStyle(
              color: Colors.white.withOpacity(0.4),
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _fruitNames[_current],
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Zeichnen
// ─────────────────────────────────────────────────────────────────────────────

void _drawFruitShape(
    Canvas canvas, Offset center, double r, Color color, int type, double pop) {
  final rr = r * pop;
  if (rr <= 0.5) return;

  // Schatten
  canvas.drawOval(
    Rect.fromCenter(
      center: center.translate(0, rr * 0.9),
      width: rr * 1.7,
      height: rr * 0.4,
    ),
    Paint()..color = Colors.black.withOpacity(0.22),
  );

  // Kugel
  canvas.drawCircle(
    center,
    rr,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.4),
        radius: 1.0,
        colors: [
          Color.lerp(color, Colors.white, 0.45)!,
          color,
          Color.lerp(color, Colors.black, 0.28)!,
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: rr)),
  );

  // Muster
  canvas.save();
  canvas.clipPath(Path()..addOval(Rect.fromCircle(center: center, radius: rr)));
  final dark = Color.lerp(color, Colors.black, 0.18)!;
  if (type == 10 || type == 9) {
    for (var i = -3; i <= 3; i++) {
      final dx = i * rr * 0.38;
      canvas.drawLine(
        center.translate(dx - rr * 0.2, -rr),
        center.translate(dx + rr * 0.25, rr),
        Paint()
          ..color = dark.withOpacity(0.45)
          ..strokeWidth = rr * 0.09,
      );
    }
  } else if (type == 8) {
    for (var i = -3; i <= 3; i++) {
      final d = i * rr * 0.35;
      canvas.drawLine(
        center.translate(-rr, d - rr * 0.2),
        center.translate(rr, d + rr * 0.2),
        Paint()
          ..color = dark.withOpacity(0.3)
          ..strokeWidth = rr * 0.07,
      );
      canvas.drawLine(
        center.translate(-rr, d + rr * 0.2),
        center.translate(rr, d - rr * 0.2),
        Paint()
          ..color = dark.withOpacity(0.3)
          ..strokeWidth = rr * 0.07,
      );
    }
  } else if (type == 6) {
    canvas.drawCircle(
      center.translate(rr * 0.2, rr * 0.25),
      rr * 0.55,
      Paint()..color = Colors.white.withOpacity(0.18),
    );
  }
  canvas.restore();

  // Glanz
  canvas.drawCircle(
    center.translate(-rr * 0.32, -rr * 0.4),
    rr * 0.22,
    Paint()..color = Colors.white.withOpacity(0.35),
  );

  // Blatt / Stiel
  final stem = Paint()..color = const Color(0xFF5D4037);
  canvas.drawLine(
    center.translate(0, -rr * 0.92),
    center.translate(rr * 0.12, -rr * 1.16),
    stem
      ..strokeWidth = max(1.5, rr * 0.09)
      ..strokeCap = StrokeCap.round,
  );
  canvas.save();
  canvas.translate(center.dx + rr * 0.18, center.dy - rr * 1.12);
  canvas.rotate(0.5);
  canvas.drawOval(
    Rect.fromCenter(center: Offset.zero, width: rr * 0.42, height: rr * 0.2),
    Paint()..color = const Color(0xFF66BB6A),
  );
  canvas.restore();

  // Gesicht
  final eyeY = center.dy - rr * 0.08;
  final eyeDx = rr * 0.3;
  final eyeR = max(1.2, rr * 0.15);
  for (final s in [-1, 1]) {
    canvas.drawCircle(
      Offset(center.dx + eyeDx * s, eyeY),
      eyeR,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      Offset(center.dx + eyeDx * s + eyeR * 0.18, eyeY + eyeR * 0.12),
      eyeR * 0.58,
      Paint()..color = const Color(0xFF2B1B12),
    );
    canvas.drawCircle(
      Offset(center.dx + eyeDx * s - eyeR * 0.15, eyeY - eyeR * 0.2),
      eyeR * 0.2,
      Paint()..color = Colors.white,
    );
    // Wangen
    canvas.drawCircle(
      Offset(center.dx + eyeDx * s * 1.55, eyeY + rr * 0.22),
      rr * 0.09,
      Paint()..color = const Color(0xFFFF8A80).withOpacity(0.5),
    );
  }
  // Mund
  final mouth = Rect.fromCenter(
    center: Offset(center.dx, center.dy + rr * 0.22),
    width: rr * 0.3,
    height: rr * 0.18,
  );
  canvas.drawArc(
    mouth,
    0.15,
    pi - 0.3,
    false,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.2, rr * 0.06)
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF2B1B12),
  );
}

class _FruitPainter extends CustomPainter {
  final List<_Fruit> fruits;
  final List<_Burst> bursts;
  final double lineY;
  final double dropX;
  final int current;
  final bool aiming;
  final bool over;

  _FruitPainter({
    required this.fruits,
    required this.bursts,
    required this.lineY,
    required this.dropX,
    required this.current,
    required this.aiming,
    required this.over,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Kiste
    final box = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(26)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2E1636), Color(0xFF190C20)],
        ).createShader(box),
    );

    // Warnlinie
    final line = Paint()
      ..color = const Color(0xFFFF5252).withOpacity(0.5)
      ..strokeWidth = 1.6;
    for (var x = 8.0; x < size.width; x += 16) {
      canvas.drawLine(Offset(x, lineY), Offset(x + 8, lineY), line);
    }
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, lineY),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFFF5252).withOpacity(0.1),
            const Color(0xFFFF5252).withOpacity(0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, lineY)),
    );

    // Zieleinheit
    if (!over) {
      final r = _fruitRadii[current];
      final x = dropX.clamp(r, size.width - r);
      final ghost = Paint()..color = _fruitColors[current].withOpacity(0.18);
      canvas.drawCircle(Offset(x, lineY * 0.35), r, ghost);
      if (aiming) {
        final guide = Paint()
          ..color = _fruitColors[current].withOpacity(0.22)
          ..strokeWidth = 1.2;
        for (var y = lineY * 0.35 + r; y < size.height; y += 12) {
          canvas.drawLine(Offset(x, y), Offset(x, y + 6), guide);
        }
      }
    }

    for (final b in bursts) {
      final p = Curves.easeOut.transform(b.t);
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5 * (1 - p)
        ..color = b.color.withOpacity(0.8 * (1 - p));
      canvas.drawCircle(b.pos, b.maxR * p, ring);
      for (var i = 0; i < 8; i++) {
        final a = i * pi / 4;
        final d = b.maxR * p * 0.9;
        canvas.drawCircle(
          b.pos.translate(cos(a) * d, sin(a) * d),
          max(0.8, 3.5 * (1 - p)),
          Paint()..color = b.color.withOpacity(0.8 * (1 - p)),
        );
      }
    }

    for (final f in fruits) {
      _drawFruitShape(
        canvas,
        Offset(f.x, f.y),
        f.r,
        _fruitColors[f.type],
        f.type,
        f.pop,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FruitPainter old) => true;
}

class _SingleFruitPainter extends CustomPainter {
  final Color color;
  final int type;
  final double r;

  _SingleFruitPainter({
    required this.color,
    required this.type,
    required this.r,
  });

  @override
  void paint(Canvas canvas, Size size) {
    _drawFruitShape(
      canvas,
      Offset(size.width / 2, size.height / 2),
      r,
      color,
      type,
      1,
    );
  }

  @override
  bool shouldRepaint(covariant _SingleFruitPainter old) => old.type != type;
}
