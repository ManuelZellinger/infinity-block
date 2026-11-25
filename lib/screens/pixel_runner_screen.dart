import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Infinity Run – Jungle edition
/// Character runs (strong run-cycle). World scrolls under the feet.
/// 3 clear straight dirt tracks, barrels, tiger chase.
class PixelRunnerScreen extends StatefulWidget {
  const PixelRunnerScreen({super.key});
  @override
  State<PixelRunnerScreen> createState() => _PixelRunnerScreenState();
}

class _PixelRunnerScreenState extends State<PixelRunnerScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  final _rng = Random();

  int lane = 1; // 0 left, 1 mid, 2 right
  double laneX = 0.0; // -1 .. 1 visual
  double speed = 6.5;
  double dist = 0;
  int score = 0;
  int coins = 0;
  int high = 0;
  bool dead = false;

  double jumpY = 0;
  double jumpV = 0;
  bool ducking = false;
  double duckT = 0;
  double runPhase = 0; // continuous run cycle

  double _panX = 0;
  double _panY = 0;
  bool _panUsed = false;

  final List<_Obs> obs = [];
  final List<_Coin> coinList = [];
  double spawnAcc = 0;
  double coinAcc = 0;
  double worldPhase = 0;
  double tigerDist = 4.2; // how close the tiger is (lower = closer)

  static const double jumpPower = 14.0;
  static const double gravity = 36.0;
  static const double kPlayerZ = 3.0;
  static const double duckDuration = 1.5;
  static const double kCoinMinGap = 2.8;
  static const double kObsMinGap = 9.5;
  static const int kMaxObs = 10;
  static const int kMaxCoins = 16;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      high = p.getInt('run_high') ?? 0;
      if (mounted) setState(() {});
    });
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    if (!mounted) return;
    final dt = _last == Duration.zero
        ? 1 / 60.0
        : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _frame(dt.clamp(0.0, 0.033));
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  bool _laneBusy(int l, double z, double len, double gap) {
    for (final o in obs) {
      if (o.lane != l) continue;
      if (z < o.z + o.length + gap && z + len + gap > o.z) return true;
    }
    return false;
  }

  bool _coinBusy(int l, double z) {
    for (final c in coinList) {
      if (c.lane != l) continue;
      if ((c.z - z).abs() < kCoinMinGap) return true;
    }
    return false;
  }

  void _spawnCoins() {
    if (coinList.length >= kMaxCoins) return;
    var cl = _rng.nextInt(3);
    for (int t = 0; t < 3; t++) {
      if (!_coinBusy(cl, 24)) break;
      cl = (cl + 1) % 3;
    }
    if (_coinBusy(cl, 24)) return;
    final n = 1 + _rng.nextInt(2);
    for (int i = 0; i < n; i++) {
      final z = 24.0 + i * kCoinMinGap;
      if (_coinBusy(cl, z) || coinList.length >= kMaxCoins) break;
      coinList.add(_Coin(lane: cl, z: z));
    }
  }

  // 0 = small barrel, 1 = large barrel, 2 = low log (duck), 3 = stacked barrels
  void _spawnObstacle() {
    final r = _rng.nextDouble();
    final kind = r < 0.45 ? 0 : r < 0.75 ? 1 : r < 0.90 ? 2 : 3;
    double length = kind == 3 ? 1.6 : 1.1;
    if (kind == 1) length = 1.35;

    var l = _rng.nextInt(3);
    var z = 26.0;
    var placed = false;
    for (int a = 0; a < 12; a++) {
      l = (l + a) % 3;
      z = 26.0 + (a % 4) * 2.2;
      if (_laneBusy(l, z, length, kObsMinGap)) continue;
      placed = true;
      break;
    }
    if (!placed) return;
    obs.add(_Obs(lane: l, z: z, kind: kind, length: length));
  }

  void _frame(double dt) {
    if (dead) return;

    // smooth lane change
    final target = (lane - 1).toDouble();
    final d = target - laneX;
    if (d.abs() > 0.002) {
      final step = 22 * dt * (0.55 + 0.45 * d.abs());
      laneX += d.clamp(-step, step);
    } else {
      laneX = target;
    }

    dist += speed * dt;
    worldPhase += speed * dt * 0.22;
    score = dist.toInt() + coins * 5;
    speed = min(12.5, 6.5 + dist * 0.0009);

    // run cycle – faster when running, slower when jumping/ducking
    final cadence = ducking
        ? 2.8
        : (jumpY > 0.12 ? 2.0 : 11.5 + speed * 0.55);
    runPhase += dt * cadence;

    // tiger slowly closes in when you slow / stay in one lane too long
    tigerDist = (tigerDist - dt * 0.08 + (speed - 6.5) * 0.02).clamp(1.6, 5.5);

    if (jumpY > 0 || jumpV != 0) {
      jumpV -= gravity * dt;
      jumpY += jumpV * dt;
      if (jumpY <= 0) {
        jumpY = 0;
        jumpV = 0;
      }
    }
    if (ducking) {
      duckT -= dt;
      if (duckT <= 0) ducking = false;
    }

    spawnAcc += dt;
    if (spawnAcc > max(1.7, 2.5 - dist / 10000) && obs.length < kMaxObs) {
      spawnAcc = 0;
      _spawnObstacle();
    }
    coinAcc += dt;
    if (coinAcc > 0.6) {
      coinAcc = 0;
      _spawnCoins();
    }

    for (final o in obs) {
      o.z -= speed * dt;
    }
    obs.removeWhere((o) => o.z + o.length < 1.2);
    for (final c in coinList) {
      c.z -= speed * dt;
    }
    coinList.removeWhere((c) => c.z < 1.2);

    // collision
    if ((laneX - target).abs() < 0.2) {
      for (final o in obs) {
        if (o.lane != lane) continue;
        if (kPlayerZ < o.z - 0.35 || kPlayerZ > o.z + o.length + 0.35) continue;
        // low log → must duck
        if (o.kind == 2) {
          if (!ducking && jumpY < 0.35) {
            _die();
            return;
          }
        } else {
          // barrels → must jump or change lane
          if (jumpY < 0.55) {
            _die();
            return;
          }
        }
      }
    }

    for (final c in coinList) {
      if (c.lane == lane && (c.z - kPlayerZ).abs() < 1.3) {
        if (ducking) continue;
        coins++;
        c.z = -30;
        HapticFeedback.lightImpact();
      }
    }

    if (mounted) setState(() {});
  }

  Future<void> _die() async {
    if (dead) return;
    dead = true;
    HapticFeedback.heavyImpact();
    if (score > high) {
      high = score;
      final p = await SharedPreferences.getInstance();
      await p.setInt('run_high', high);
    }
    if (mounted) setState(() {});
  }

  void _restart() {
    if (!mounted) return;
    setState(() {
      lane = 1;
      laneX = 0;
      speed = 6.5;
      dist = 0;
      score = 0;
      coins = 0;
      dead = false;
      jumpY = 0;
      jumpV = 0;
      ducking = false;
      tigerDist = 4.2;
      obs.clear();
      coinList.clear();
      _panX = 0;
      _panY = 0;
      _panUsed = false;
      _last = Duration.zero;
    });
  }

  void _lane(int dir) {
    if (dead || !mounted) return;
    final n = (lane + dir).clamp(0, 2);
    if (n == lane) return;
    setState(() => lane = n);
    HapticFeedback.selectionClick();
  }

  void _jump() {
    if (dead || !mounted || ducking) return;
    if (jumpY > 0.08) return;
    setState(() => jumpV = jumpPower);
    HapticFeedback.mediumImpact();
  }

  void _duck() {
    if (dead || !mounted || jumpY > 0.25) return;
    setState(() {
      ducking = true;
      duckT = duckDuration;
    });
    HapticFeedback.selectionClick();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1B3A2A),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 12, 0),
              child: Row(children: [
                IconButton(
                  icon: const Icon(Icons.home_rounded,
                      color: Colors.white70, size: 22),
                  onPressed: () => Navigator.pop(context),
                ),
                const Spacer(),
                _chip('$score', Icons.speed_rounded),
                const SizedBox(width: 6),
                _chip('$coins', Icons.monetization_on_rounded, Colors.amberAccent),
                const SizedBox(width: 6),
                _chip('HI $high', Icons.emoji_events_rounded, Colors.orangeAccent),
                const SizedBox(width: 6),
                _chip('Spur ${lane + 1}', Icons.view_column_rounded,
                    Colors.lightGreenAccent),
              ]),
            ),
            Expanded(
              child: ExcludeSemantics(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (_) {
                    _panX = 0;
                    _panY = 0;
                    _panUsed = false;
                  },
                  onPanUpdate: (d) {
                    if (dead) return;
                    _panX += d.delta.dx;
                    _panY += d.delta.dy;
                    if (_panUsed) return;
                    if (_panX.abs() > 14 && _panX.abs() > _panY.abs() * 1.1) {
                      _panUsed = true;
                      _lane(_panX < 0 ? -1 : 1);
                    } else if (_panY < -16 && _panY.abs() > _panX.abs()) {
                      _panUsed = true;
                      _jump();
                    } else if (_panY > 16 && _panY.abs() > _panX.abs()) {
                      _panUsed = true;
                      _duck();
                    }
                  },
                  onPanEnd: (d) {
                    if (dead || _panUsed) {
                      _panX = 0;
                      _panY = 0;
                      _panUsed = false;
                      return;
                    }
                    final vx = d.velocity.pixelsPerSecond.dx;
                    final vy = d.velocity.pixelsPerSecond.dy;
                    if (vx.abs() > 80 && vx.abs() > vy.abs()) {
                      _lane(vx < 0 ? -1 : 1);
                    } else if (vy < -60) {
                      _jump();
                    } else if (vy > 60) {
                      _duck();
                    }
                    _panX = 0;
                    _panY = 0;
                    _panUsed = false;
                  },
                  onTap: () {
                    if (!dead) _jump();
                  },
                  child: CustomPaint(
                    isComplex: true,
                    willChange: true,
                    painter: _JunglePainter(
                      laneX: laneX,
                      activeLane: lane,
                      obs: List.of(obs),
                      coins: List.of(coinList),
                      jumpY: jumpY,
                      ducking: ducking,
                      runPhase: runPhase,
                      worldPhase: worldPhase,
                      dead: dead,
                      tigerDist: tigerDist,
                      speed: speed,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _btn(Icons.keyboard_arrow_up_rounded, _jump, const Color(0xFFFFB300)),
                  const SizedBox(width: 14),
                  _btn(Icons.keyboard_arrow_down_rounded, _duck, const Color(0xFFCE93D8)),
                ]),
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _btn(Icons.chevron_left_rounded, () => _lane(-1), Colors.white),
                  const SizedBox(width: 14),
                  Text(
                    '←  Spur ${lane + 1} / 3  →',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15),
                  ),
                  const SizedBox(width: 14),
                  _btn(Icons.chevron_right_rounded, () => _lane(1), Colors.white),
                ]),
                if (dead) ...[
                  const SizedBox(height: 8),
                  FilledButton.tonal(
                    onPressed: _restart,
                    style: FilledButton.styleFrom(
                        backgroundColor: Colors.black26,
                        foregroundColor: Colors.white),
                    child: Text(score >= high && score > 0
                        ? 'Play again · New high $high'
                        : 'Play again · High $high'),
                  ),
                ],
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String v, IconData icon, [Color c = Colors.white]) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.35),
            borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: c),
          const SizedBox(width: 4),
          Text(v,
              style: TextStyle(
                  color: c, fontWeight: FontWeight.w700, fontSize: 12)),
        ]),
      );

  Widget _btn(IconData icon, VoidCallback on, Color c) => Material(
        color: Colors.black.withOpacity(0.38),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
            onTap: on,
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
                width: 54, height: 46, child: Icon(icon, color: c, size: 28))),
      );
}

class _Obs {
  int lane;
  double z;
  int kind; // 0 small barrel, 1 large, 2 low log, 3 stacked
  double length;
  _Obs({required this.lane, required this.z, required this.kind, this.length = 1.1});
}

class _Coin {
  int lane;
  double z;
  _Coin({required this.lane, required this.z});
}

/// Camera: almost flat – lanes stay parallel and readable
class _Cam {
  final Size size;
  final double nearY;
  final double farY;
  // very gentle perspective so tracks stay clear
  static const double laneSpreadNear = 0.26;
  static const double laneSpreadFar = 0.18;

  _Cam(this.size)
      : nearY = size.height * 0.86,
        farY = size.height * 0.28;

  Offset project(double lx, double z, [double y = 0]) {
    final t = ((z - 1.0) / 24.0).clamp(0.0, 1.0);
    // almost linear so no strong curve
    final tVis = t * 0.85 + t * t * 0.15;
    final spread = laneSpreadNear + (laneSpreadFar - laneSpreadNear) * tVis;
    final sx = size.width * 0.5 + lx * size.width * spread;
    final sy = nearY + (farY - nearY) * tVis - y * size.height * 0.11;
    return Offset(sx, sy);
  }

  double scaleAt(double z) {
    final t = ((z - 1.0) / 24.0).clamp(0.0, 1.0);
    return 1.0 - t * 0.38; // mild scale change
  }
}

class _JunglePainter extends CustomPainter {
  final double laneX;
  final int activeLane;
  final List<_Obs> obs;
  final List<_Coin> coins;
  final double jumpY;
  final bool ducking;
  final double runPhase;
  final double worldPhase;
  final bool dead;
  final double tigerDist;
  final double speed;

  _JunglePainter({
    required this.laneX,
    required this.activeLane,
    required this.obs,
    required this.coins,
    required this.jumpY,
    required this.ducking,
    required this.runPhase,
    required this.worldPhase,
    required this.dead,
    required this.tigerDist,
    required this.speed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 40 || size.height < 40) return;
    final cam = _Cam(size);

    // --- sky / canopy ---
    final sky = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF87C4A8), Color(0xFF4A8B6A), Color(0xFF2E5C42)],
        stops: [0.0, 0.45, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sky);

    // distant trees (parallax slow)
    final treeShift = (worldPhase * 4) % (size.width * 0.35);
    for (int i = -2; i < 10; i++) {
      final x = size.width * 0.08 * i - treeShift * 0.4;
      final h = size.height * (0.18 + (i % 3) * 0.04);
      final trunk = Paint()..color = const Color(0xFF3E2A1A);
      canvas.drawRect(Rect.fromLTWH(x + 8, size.height * 0.22 - h * 0.3, 10, h * 0.55), trunk);
      canvas.drawCircle(
        Offset(x + 13, size.height * 0.18),
        22 + (i % 2) * 6,
        Paint()..color = const Color(0xFF1F5C38).withOpacity(0.85),
      );
    }

    // ground
    final groundTop = size.height * 0.42;
    canvas.drawRect(
      Rect.fromLTRB(0, groundTop, size.width, size.height),
      Paint()..color = const Color(0xFF3D6B3A),
    );
    // dirt path base
    canvas.drawRect(
      Rect.fromLTRB(size.width * 0.12, groundTop, size.width * 0.88, size.height),
      Paint()..color = const Color(0xFF6B4E2E),
    );

    // --- 3 clear tracks (almost parallel) ---
    for (int l = 0; l < 3; l++) {
      final lx = (l - 1).toDouble();
      final pNear = cam.project(lx, 1.5);
      final pFar = cam.project(lx, 22);
      final trackWNear = size.width * 0.11;
      final trackWFar = size.width * 0.07;

      final path = Path()
        ..moveTo(pNear.dx - trackWNear, pNear.dy)
        ..lineTo(pNear.dx + trackWNear, pNear.dy)
        ..lineTo(pFar.dx + trackWFar, pFar.dy)
        ..lineTo(pFar.dx - trackWFar, pFar.dy)
        ..close();

      canvas.drawPath(
        path,
        Paint()
          ..color = l == activeLane
              ? const Color(0xFF8B6914)
              : const Color(0xFF5C3D1E),
      );
      // edge lines
      canvas.drawLine(
        Offset(pNear.dx - trackWNear, pNear.dy),
        Offset(pFar.dx - trackWFar, pFar.dy),
        Paint()
          ..color = Colors.black.withOpacity(0.35)
          ..strokeWidth = 2,
      );
      canvas.drawLine(
        Offset(pNear.dx + trackWNear, pNear.dy),
        Offset(pFar.dx + trackWFar, pFar.dy),
        Paint()
          ..color = Colors.black.withOpacity(0.35)
          ..strokeWidth = 2,
      );
    }

    // center line marks scrolling under feet (subtle)
    final markPhase = worldPhase % 3.2;
    for (double z = 2.0 + markPhase; z < 20; z += 3.2) {
      final p = cam.project(0, z);
      final s = cam.scaleAt(z);
      canvas.drawRect(
        Rect.fromCenter(center: p, width: 6 * s, height: 10 * s),
        Paint()..color = const Color(0xFFA67C3D).withOpacity(0.5),
      );
    }

    // --- coins ---
    for (final c in coins) {
      final p = cam.project((c.lane - 1).toDouble(), c.z, 0.35);
      final s = cam.scaleAt(c.z) * 14;
      canvas.drawCircle(
        p,
        s,
        Paint()
          ..shader = RadialGradient(
            colors: const [Color(0xFFFFF59D), Color(0xFFFFB300), Color(0xFFF57F17)],
          ).createShader(Rect.fromCircle(center: p, radius: s)),
      );
      canvas.drawCircle(p, s * 0.45, Paint()..color = Colors.white.withOpacity(0.55));
    }

    // --- barrels & logs ---
    for (final o in obs) {
      final lx = (o.lane - 1).toDouble();
      final p = cam.project(lx, o.z + o.length * 0.4);
      final s = cam.scaleAt(o.z);
      _drawBarrel(canvas, p, s, o.kind);
    }

    // --- tiger (behind player) ---
    final tigerZ = kPlayerZ - tigerDist;
    if (tigerZ > 0.5) {
      final tp = cam.project(laneX * 0.3, tigerZ.clamp(0.8, 8.0), 0.1);
      final ts = cam.scaleAt(tigerZ.clamp(0.8, 8.0)) * 1.15;
      _drawTiger(canvas, tp, ts, runPhase);
    }

    // --- player (character runs – strong cycle) ---
    final playerPos = cam.project(laneX, 3.0, jumpY * 0.9);
    final playerScale = cam.scaleAt(3.0) * (size.height / 620);
    _drawRunner(canvas, playerPos, playerScale, runPhase, jumpY, ducking, dead);
  }

  void _drawBarrel(Canvas canvas, Offset p, double s, int kind) {
    final w = (kind == 1 ? 28.0 : 22.0) * s;
    final h = (kind == 2 ? 14.0 : kind == 3 ? 36.0 : 26.0) * s;
    final r = RRect.fromRectAndRadius(
      Rect.fromCenter(center: p, width: w, height: h),
      Radius.circular(w * 0.25),
    );
    // wood
    canvas.drawRRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: const [Color(0xFFB07A3A), Color(0xFF6B3E1A), Color(0xFF4A2C0F)],
        ).createShader(r.outerRect),
    );
    // bands
    final band = Paint()
      ..color = const Color(0xFF2A1A0A)
      ..strokeWidth = 2.2 * s
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(p.dx - w * 0.48, p.dy - h * 0.25),
      Offset(p.dx + w * 0.48, p.dy - h * 0.25),
      band,
    );
    canvas.drawLine(
      Offset(p.dx - w * 0.48, p.dy + h * 0.22),
      Offset(p.dx + w * 0.48, p.dy + h * 0.22),
      band,
    );
    if (kind == 3) {
      // second barrel on top
      final p2 = Offset(p.dx, p.dy - h * 0.85);
      final r2 = RRect.fromRectAndRadius(
        Rect.fromCenter(center: p2, width: w * 0.92, height: h * 0.75),
        Radius.circular(w * 0.22),
      );
      canvas.drawRRect(
        r2,
        Paint()
          ..shader = LinearGradient(
            colors: const [Color(0xFFC08A4A), Color(0xFF7A4A22)],
          ).createShader(r2.outerRect),
      );
    }
  }

  void _drawTiger(Canvas canvas, Offset p, double s, double phase) {
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: p, width: 38 * s, height: 18 * s),
      Radius.circular(8 * s),
    );
    canvas.drawRRect(body, Paint()..color = const Color(0xFFE07A20));
    // stripes
    final stripe = Paint()
      ..color = const Color(0xFF1A0A00)
      ..strokeWidth = 2.2 * s;
    for (int i = -2; i <= 2; i++) {
      canvas.drawLine(
        Offset(p.dx + i * 6 * s, p.dy - 7 * s),
        Offset(p.dx + i * 6 * s + 2 * s, p.dy + 7 * s),
        stripe,
      );
    }
    // head
    canvas.drawCircle(
      Offset(p.dx + 18 * s, p.dy - 2 * s),
      9 * s,
      Paint()..color = const Color(0xFFE07A20),
    );
    // legs (simple bounce)
    final legPhase = sin(phase * 2.2);
    canvas.drawLine(
      Offset(p.dx - 10 * s, p.dy + 8 * s),
      Offset(p.dx - 12 * s, p.dy + 16 * s + legPhase * 3),
      Paint()
        ..color = const Color(0xFF1A0A00)
        ..strokeWidth = 3 * s
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(p.dx + 8 * s, p.dy + 8 * s),
      Offset(p.dx + 10 * s, p.dy + 16 * s - legPhase * 3),
      Paint()
        ..color = const Color(0xFF1A0A00)
        ..strokeWidth = 3 * s
        ..strokeCap = StrokeCap.round,
    );
  }

  /// Realistic run cycle – legs + arms swing, body bob
  void _drawRunner(
    Canvas canvas,
    Offset pos,
    double scale,
    double phase,
    double jumpY,
    bool ducking,
    bool dead,
  ) {
    final s = scale * 1.15;
    final bob = ducking ? 0.0 : sin(phase * 2) * 2.2 * s;
    final bodyY = pos.dy - 28 * s - bob - (jumpY > 0 ? jumpY * 8 : 0);

    // colors
    const skin = Color(0xFFFFDBB4);
    const shirt = Color(0xFF1E88E5);
    const pants = Color(0xFF1565C0);
    const dark = Color(0xFF0D47A1);

    // --- legs (IK-style run cycle) ---
    final legSwing = sin(phase);
    final legSwing2 = sin(phase + pi);

    // when jumping: tuck knees
    final jumpTuck = jumpY > 0.15 ? 0.55 : 0.0;

    void drawLeg(double side, double swing, bool front) {
      final hip = Offset(pos.dx + side * 5 * s, bodyY + 18 * s);
      final thighLen = 16 * s * (1 - jumpTuck * 0.35);
      final shinLen = 15 * s * (1 - jumpTuck * 0.4);

      // thigh angle
      final thighAng = swing * 0.55 - jumpTuck * 0.9;
      final knee = Offset(
        hip.dx + sin(thighAng) * thighLen * side.abs().clamp(0.7, 1.0) * (side > 0 ? 1 : -1) * 0.15 +
            sin(thighAng) * thighLen * 0.85,
        hip.dy + cos(thighAng) * thighLen,
      );

      // shin
      final shinAng = swing * 0.35 + (front ? 0.2 : -0.15) + jumpTuck * 0.6;
      final foot = Offset(
        knee.dx + sin(shinAng) * shinLen * 0.3,
        knee.dy + cos(shinAng).abs() * shinLen,
      );

      final legPaint = Paint()
        ..color = pants
        ..strokeWidth = 6.5 * s
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(hip, knee, legPaint);
      canvas.drawLine(knee, foot, legPaint);
      // shoe
      canvas.drawCircle(foot, 3.8 * s, Paint()..color = const Color(0xFF212121));
    }

    if (!ducking) {
      drawLeg(-1, legSwing, legSwing > 0);
      drawLeg(1, legSwing2, legSwing2 > 0);
    } else {
      // crouched legs
      final hip = Offset(pos.dx, bodyY + 22 * s);
      canvas.drawLine(
        hip,
        Offset(pos.dx - 10 * s, hip.dy + 12 * s),
        Paint()
          ..color = pants
          ..strokeWidth = 6 * s
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        hip,
        Offset(pos.dx + 10 * s, hip.dy + 12 * s),
        Paint()
          ..color = pants
          ..strokeWidth = 6 * s
          ..strokeCap = StrokeCap.round,
      );
    }

    // --- body ---
    final bodyH = ducking ? 18.0 * s : 26.0 * s;
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(pos.dx, bodyY + (ducking ? 8 : 0) * s),
        width: 18 * s,
        height: bodyH,
      ),
      Radius.circular(6 * s),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [shirt, dark],
        ).createShader(body.outerRect),
    );

    // --- arms ---
    final armSwing = sin(phase + 0.3);
    final armSwing2 = sin(phase + pi + 0.3);
    final shoulder = Offset(pos.dx, bodyY - 4 * s);
    final armPaint = Paint()
      ..color = skin
      ..strokeWidth = 4.8 * s
      ..strokeCap = StrokeCap.round;
    if (!ducking) {
      canvas.drawLine(
        shoulder,
        Offset(shoulder.dx - 14 * s, shoulder.dy + 12 * s + armSwing * 10 * s),
        armPaint,
      );
      canvas.drawLine(
        shoulder,
        Offset(shoulder.dx + 14 * s, shoulder.dy + 12 * s + armSwing2 * 10 * s),
        armPaint,
      );
    }

    // --- head ---
    final headY = bodyY - (ducking ? 6 : 14) * s;
    canvas.drawCircle(
      Offset(pos.dx, headY),
      9.5 * s,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.white.withOpacity(0.9), skin, const Color(0xFFE0A070)],
        ).createShader(Rect.fromCircle(center: Offset(pos.dx, headY), radius: 9.5 * s)),
    );

    // simple face direction
    canvas.drawCircle(Offset(pos.dx + 3 * s, headY - 1 * s), 1.6 * s,
        Paint()..color = Colors.black87);

    if (dead) {
      // X eyes
      final xp = Paint()
        ..color = Colors.redAccent
        ..strokeWidth = 2;
      canvas.drawLine(Offset(pos.dx - 4 * s, headY - 3 * s),
          Offset(pos.dx - 1 * s, headY), xp);
      canvas.drawLine(Offset(pos.dx - 1 * s, headY - 3 * s),
          Offset(pos.dx - 4 * s, headY), xp);
    }
  }

  @override
  bool shouldRepaint(covariant _JunglePainter old) => true;
}
