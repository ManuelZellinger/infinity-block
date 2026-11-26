import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Infinity Run – Jungle edition
/// Character runs (strong run-cycle). World scrolls under the feet.
/// 3 clear straight dirt tracks, barrels only.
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

  // 0 = small barrel, 1 = large barrel, 3 = two barrels side by side (lengthwise)
  void _spawnObstacle() {
    final r = _rng.nextDouble();
    final kind = r < 0.5 ? 0 : r < 0.85 ? 1 : 3;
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
        // barrels → must jump or change lane
        if (jumpY < 0.55) {
          _die();
          return;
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
                      dist: dist,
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
  int kind; // 0 small barrel, 1 large barrel, 3 barrel pair
  double length;
  _Obs({required this.lane, required this.z, required this.kind, this.length = 1.1});
}

class _Coin {
  int lane;
  double z;
  _Coin({required this.lane, required this.z});
}

/// Camera: almost flat – lanes stay parallel and readable
/// Camera: one consistent perspective. Lanes are straight lines that meet at
/// the vanishing point, objects shrink with distance by the same factor.
class _Cam {
  final Size size;
  final double horizon;
  final double camH;
  static const double k = 4.5, c = 1.5;
  static const double laneUnit = 0.26; // lane spacing as fraction of width

  _Cam(this.size)
      : horizon = size.height * 0.32,
        camH = size.height * 0.52;

  double scaleAt(double z) => k / (z + c);

  Offset project(double lx, double z, [double y = 0]) {
    final sc = scaleAt(z);
    return Offset(
      size.width * 0.5 + lx * laneUnit * size.width * sc,
      horizon + camH * sc - y * size.height * 0.06 * sc,
    );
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
  final double dist;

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
    required this.dist,
  });

  Paint _p(Color c) => Paint()..color = c;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 40 || size.height < 40) return;
    final cam = _Cam(size);
    final w = size.width, h = size.height;
    final hz = cam.horizon;

    // sky
    canvas.drawRect(
      Rect.fromLTRB(0, 0, w, hz + 2),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF9AD0E8), Color(0xFFDCF0D8)],
        ).createShader(Rect.fromLTRB(0, 0, w, hz)),
    );
    // distant hills + tree line (static, far away)
    final hills = Path()..moveTo(0, hz);
    for (double x = 0; x <= w; x += 8) {
      hills.lineTo(x, hz - 18 - 10 * sin(x / w * 5.0) - 6 * sin(x / w * 13.0));
    }
    hills.lineTo(w, hz);
    canvas.drawPath(hills, _p(const Color(0xFF3F7F58)));
    final line = Path()..moveTo(0, hz);
    for (double x = 0; x <= w; x += 6) {
      line.lineTo(x, hz - 8 - 5 * sin(x * 0.45).abs() - 3 * sin(x * 0.13));
    }
    line.lineTo(w, hz);
    canvas.drawPath(line, _p(const Color(0xFF245A3A)));

    // ground (grass)
    canvas.drawRect(
      Rect.fromLTRB(0, hz, w, h),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2F6B3A), Color(0xFF3F8A45)],
        ).createShader(Rect.fromLTRB(0, hz, w, h)),
    );

    // path (straight trapezoid), edges at lane -1.6 .. +1.6
    const edge = 1.6;
    final zNear = 0.2, zFar = 60.0;
    Offset pt(double lx, double z) => cam.project(lx, z);
    final path = Path()
      ..moveTo(pt(-edge, zNear).dx, pt(-edge, zNear).dy)
      ..lineTo(pt(edge, zNear).dx, pt(edge, zNear).dy)
      ..lineTo(pt(edge, zFar).dx, pt(edge, zFar).dy)
      ..lineTo(pt(-edge, zFar).dx, pt(-edge, zFar).dy)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFA88B5E), Color(0xFF8A6A3E)],
        ).createShader(Rect.fromLTRB(0, hz, w, h)),
    );

    // active lane highlight
    final al = (activeLane - 1).toDouble();
    final hl = Path()
      ..moveTo(pt(al - 0.5, zNear).dx, pt(al - 0.5, zNear).dy)
      ..lineTo(pt(al + 0.5, zNear).dx, pt(al + 0.5, zNear).dy)
      ..lineTo(pt(al + 0.5, zFar).dx, pt(al + 0.5, zFar).dy)
      ..lineTo(pt(al - 0.5, zFar).dx, pt(al - 0.5, zFar).dy)
      ..close();
    canvas.drawPath(hl, _p(Colors.white.withOpacity(0.07)));

    // straight lane dividers + path borders
    for (final lx in [-1.5, -0.5, 0.5, 1.5]) {
      final a = pt(lx, zNear), b = pt(lx, zFar);
      final border = lx.abs() > 1;
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = border
              ? const Color(0xFF4A3520).withOpacity(0.7)
              : Colors.white.withOpacity(0.22)
          ..strokeWidth = border ? 3 : 1.6,
      );
    }

    // scrolling dirt marks (move toward the camera as you run)
    const spacing = 2.4;
    final off = dist % spacing;
    for (double z = zNear - off + spacing; z < 40; z += spacing) {
      if (z < 0.5) continue;
      final sc = cam.scaleAt(z);
      for (final lx in [-1.0, 0.0, 1.0]) {
        final c = pt(lx, z);
        canvas.drawRect(
          Rect.fromCenter(center: c, width: 0.12 * cam.size.width * sc, height: 3.5 * sc),
          _p(const Color(0xFF6E5230).withOpacity(0.35)),
        );
      }
    }

    // trees along both sides – scroll with distance, drawn far to near
    const treeGap = 3.2;
    final toff = dist % treeGap;
    final drawList = <MapEntry<double, double>>[];
    for (double z = 40 - toff; z > 0.6; z -= treeGap) {
      final idx = ((z + dist) / treeGap).round();
      drawList.add(MapEntry(z, idx.toDouble()));
    }
    for (final e in drawList) {
      final z = e.key;
      final idx = e.value.toInt();
      for (final side in [-1, 1]) {
        final jitter = ((idx * 37 + side * 11) % 7) / 7.0;
        final lx = side * (2.5 + jitter * 1.6);
        final base = cam.project(lx, z);
        final sc = cam.scaleAt(z);
        final th = h * 0.30 * sc * (0.8 + jitter * 0.5);
        final tw = w * 0.022 * sc * 1.2;
        canvas.drawRect(Rect.fromLTWH(base.dx - tw / 2, base.dy - th, tw, th),
            _p(const Color(0xFF4A3220)));
        final cr = th * 0.42;
        canvas.drawCircle(Offset(base.dx, base.dy - th - cr * 0.3), cr,
            _p(const Color(0xFF1E5C32)));
        canvas.drawCircle(Offset(base.dx - cr * 0.45, base.dy - th - cr * 0.05), cr * 0.7,
            _p(const Color(0xFF2A7440)));
        canvas.drawCircle(Offset(base.dx + cr * 0.5, base.dy - th - cr * 0.1), cr * 0.65,
            _p(const Color(0xFF247037)));
      }
    }

    // items far to near
    final items = <MapEntry<double, void Function()>>[];
    for (final c in coins) {
      items.add(MapEntry(c.z, () {
        final p = cam.project((c.lane - 1).toDouble(), c.z, 0.9);
        final r = cam.scaleAt(c.z) * 13;
        canvas.drawCircle(
            p,
            r,
            Paint()
              ..shader = const RadialGradient(
                colors: [Color(0xFFFFF59D), Color(0xFFFFB300), Color(0xFFF57F17)],
              ).createShader(Rect.fromCircle(center: p, radius: r)));
        canvas.drawCircle(p, r * 0.45, _p(Colors.white.withOpacity(0.5)));
      }));
    }
    for (final o in obs) {
      items.add(MapEntry(o.z, () => _drawBarrels(canvas, cam, o)));
    }
    items.sort((a, b) => b.key.compareTo(a.key));
    for (final it in items) {
      it.value();
    }

    // player
    const pz = 3.0;
    final pos = cam.project(laneX, pz);
    final sc = cam.scaleAt(pz) * (h / 640);
    // shadow on ground
    final shadowK = (1 - (jumpY / 3).clamp(0.0, 0.6));
    canvas.drawOval(
      Rect.fromCenter(center: pos, width: 46 * sc * shadowK, height: 12 * sc * shadowK),
      _p(Colors.black.withOpacity(0.28)),
    );
    final lifted = Offset(pos.dx, pos.dy - jumpY * h * 0.06 * cam.scaleAt(pz));
    _drawRunner(canvas, lifted, sc, runPhase, jumpY, ducking, dead);
  }

  /// Barrel standing on the ground at the obstacle position, seen from behind.
  void _drawBarrels(Canvas canvas, _Cam cam, _Obs o) {
    final lx = (o.lane - 1).toDouble();
    final z = o.z + o.length * 0.5;
    final base = cam.project(lx, z);
    final sc = cam.scaleAt(z);
    final unit = cam.size.width * 0.15 * sc; // width of a barrel
    void one(Offset b, double bw, double bh) {
      // ground shadow
      canvas.drawOval(
          Rect.fromCenter(center: b, width: bw * 1.15, height: bw * 0.3),
          _p(Colors.black.withOpacity(0.25)));
      final body = Rect.fromLTWH(b.dx - bw / 2, b.dy - bh, bw, bh);
      final rr = RRect.fromRectAndRadius(body, Radius.circular(bw * 0.18));
      canvas.drawRRect(
        rr,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFF6B3E1A), Color(0xFFB27A3C), Color(0xFF6B3E1A)],
            stops: [0.0, 0.45, 1.0],
          ).createShader(body),
      );
      // staves
      final stave = Paint()
        ..color = const Color(0xFF3E2410).withOpacity(0.45)
        ..strokeWidth = max(1.0, bw * 0.02);
      for (final f in [-0.25, 0.0, 0.25]) {
        canvas.drawLine(Offset(b.dx + bw * f, body.top + bh * 0.04),
            Offset(b.dx + bw * f, body.bottom - bh * 0.04), stave);
      }
      // metal hoops
      final hoop = Paint()
        ..color = const Color(0xFF2B2B2B)
        ..strokeWidth = max(1.5, bh * 0.07);
      for (final f in [0.2, 0.8]) {
        canvas.drawLine(Offset(body.left, body.top + bh * f),
            Offset(body.right, body.top + bh * f), hoop);
      }
      // lid
      canvas.drawOval(
          Rect.fromCenter(center: Offset(b.dx, body.top), width: bw * 0.96, height: bw * 0.26),
          _p(const Color(0xFF8E5A2A)));
    }

    switch (o.kind) {
      case 3:
        one(Offset(base.dx - unit * 0.55, base.dy), unit, unit * 1.2);
        one(Offset(base.dx + unit * 0.55, base.dy), unit, unit * 1.2);
        break;
      case 1:
        one(base, unit * 1.2, unit * 1.5);
        break;
      default:
        one(base, unit, unit * 1.2);
    }
  }

  /// Runner seen from behind with a proper run cycle: opposite arm and leg
  /// swing, knee bend on the swing phase, torso bob and slight lean.
  void _drawRunner(Canvas canvas, Offset feet, double s, double phase,
      double jumpY, bool ducking, bool dead) {
    const skin = Color(0xFFF2C7A0);
    const skinDark = Color(0xFFD9A57C);
    const shirt = Color(0xFFE53935);
    const shirtDark = Color(0xFFB71C1C);
    const pants = Color(0xFF263859);
    const shoe = Color(0xFFF5F5F5);
    const hair = Color(0xFF3A2416);

    final air = jumpY > 0.12;
    final duck = ducking && !air;
    final legLen = 20.0 * s;
    final bob = (air || duck) ? 0.0 : sin(phase * 2).abs() * 3.0 * s;
    final crouch = duck ? 12.0 * s : 0.0;
    final hipY = feet.dy - legLen * 1.9 + crouch + bob;
    final hipX = feet.dx;
    final shoulderY = hipY - 26 * s + (duck ? 6 * s : 0);
    final sway = (air || duck) ? 0.0 : sin(phase) * 1.6 * s;

    void leg(double side, double ph) {
      final hip = Offset(hipX + side * 6 * s, hipY);
      double lift; // how far foot is raised (swing phase)
      double fwd;  // forward/back swing (shown as vertical squash from behind)
      if (air) {
        lift = side < 0 ? 0.55 : 0.2;
        fwd = side < 0 ? 0.6 : -0.3;
      } else if (duck) {
        lift = 0.0;
        fwd = 0.0;
      } else {
        final sw = sin(ph);
        lift = max(0.0, cos(ph)) * 0.9; // foot rises during recovery
        fwd = sw;
      }
      final thighLen = 19 * s, shinLen = 19 * s;
      final bend = duck ? 0.9 : (0.25 + lift * 0.8);
      final knee = Offset(
        hip.dx + side * (duck ? 7 : 2) * s,
        hip.dy + thighLen * (1 - bend * 0.35),
      );
      final footBase = Offset(
        hip.dx + side * 2 * s,
        hip.dy + legLen * 1.9 - crouch - bob - lift * 16 * s * (air ? 1.4 : 1.0) +
            (duck ? 0 : -fwd * 2 * s),
      );
      final foot = Offset(footBase.dx, min(footBase.dy, feet.dy + 1));
      final legP = Paint()
        ..color = pants
        ..strokeWidth = 8 * s
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(hip, knee, legP);
      canvas.drawLine(knee, foot, legP);
      // shoe: sole visible when foot lifts (kick-up from behind)
      final shoeW = 10 * s, shoeH = (6 + lift * 5) * s;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: foot.translate(0, -shoeH * 0.2), width: shoeW, height: shoeH),
            Radius.circular(3 * s)),
        _p(shoe),
      );
      canvas.drawLine(Offset(foot.dx - shoeW / 2, foot.dy + shoeH * 0.25),
          Offset(foot.dx + shoeW / 2, foot.dy + shoeH * 0.25),
          Paint()..color = const Color(0xFF333333)..strokeWidth = 2 * s);
    }

    // far leg first, then near leg
    final p1 = sin(phase) >= 0;
    if (p1) {
      leg(1, phase + pi);
      leg(-1, phase);
    } else {
      leg(-1, phase);
      leg(1, phase + pi);
    }

    // torso
    final torso = RRect.fromRectAndRadius(
      Rect.fromLTRB(hipX - 11 * s + sway, shoulderY, hipX + 11 * s + sway, hipY + 3 * s),
      Radius.circular(7 * s),
    );
    canvas.drawRRect(
      torso,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [shirtDark, shirt, shirtDark],
        ).createShader(torso.outerRect),
    );
    // shirt stripe
    canvas.drawLine(Offset(hipX + sway, shoulderY + 4 * s), Offset(hipX + sway, hipY),
        Paint()..color = Colors.white.withOpacity(0.25)..strokeWidth = 2 * s);

    // arms: bent at elbow, swing opposite to legs
    void arm(double side, double ph) {
      final sh = Offset(hipX + side * 12 * s + sway, shoulderY + 5 * s);
      Offset elbow, hand;
      if (air) {
        elbow = sh.translate(side * 7 * s, side < 0 ? -2 * s : 5 * s);
        hand = elbow.translate(side * 3 * s, side < 0 ? -9 * s : 6 * s);
      } else if (duck) {
        elbow = sh.translate(side * 5 * s, 8 * s);
        hand = elbow.translate(side * 2 * s, 8 * s);
      } else {
        final sw = sin(ph); // +1 forward (hand goes up), -1 back (hand low)
        elbow = sh.translate(side * (6 + sw.abs() * 1.5) * s, 9 * s - sw * 3 * s);
        hand = elbow.translate(side * 2 * s, 7 * s - sw * 11 * s);
      }
      final ap = Paint()
        ..color = skin
        ..strokeWidth = 6 * s
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      // sleeve
      canvas.drawLine(sh, elbow,
          Paint()..color = shirt..strokeWidth = 7.5 * s..strokeCap = StrokeCap.round);
      canvas.drawLine(elbow, hand, ap);
      canvas.drawCircle(hand, 3.4 * s, _p(skinDark));
    }

    arm(-1, phase + pi);
    arm(1, phase);

    // neck + head (from behind: hair)
    final headC = Offset(hipX + sway * 1.3, shoulderY - 9 * s + (duck ? 3 * s : 0));
    canvas.drawRect(
        Rect.fromCenter(center: headC.translate(0, 8 * s), width: 6 * s, height: 6 * s),
        _p(skinDark));
    canvas.drawCircle(headC, 10 * s, _p(skin));
    final hairPath = Path()
      ..addArc(Rect.fromCircle(center: headC, radius: 10.4 * s), pi * 0.92, pi * 1.16);
    canvas.drawCircle(headC.translate(0, -1.2 * s), 10.4 * s, _p(hair));
    canvas.drawOval(
        Rect.fromCenter(center: headC.translate(0, 6 * s), width: 15 * s, height: 7 * s),
        _p(hair));
    // ears
    canvas.drawCircle(headC.translate(-10 * s, 2 * s), 2.2 * s, _p(skinDark));
    canvas.drawCircle(headC.translate(10 * s, 2 * s), 2.2 * s, _p(skinDark));
    hairPath.reset();

    if (dead) {
      final xp = Paint()
        ..color = Colors.redAccent
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      final c = headC.translate(0, -2 * s);
      canvas.drawLine(c.translate(-5 * s, -3 * s), c.translate(5 * s, 3 * s), xp);
      canvas.drawLine(c.translate(5 * s, -3 * s), c.translate(-5 * s, 3 * s), xp);
    }
  }

  @override
  bool shouldRepaint(covariant _JunglePainter old) => true;
}
