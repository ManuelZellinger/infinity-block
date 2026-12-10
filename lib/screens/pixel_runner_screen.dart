import 'dart:math';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/liquid_glass.dart';

/// Infinity Run – Subway-Surfers-Stil
///
/// Hochauflösende Vektor-Grafik (keine Pixel), drei Gleise, Züge, Barrieren,
/// Münzen, Magnete und 2×-Bonus. Steuerung wie in Subway Surfers:
///   Wischen ←/→ = Spur wechseln
///   Wischen ↑   = springen
///   Wischen ↓   = rollen
/// Auf dem Desktop zusätzlich Pfeiltasten / WASD.
class PixelRunnerScreen extends StatefulWidget {
  const PixelRunnerScreen({super.key});

  @override
  State<PixelRunnerScreen> createState() => _PixelRunnerScreenState();
}

const double _laneW = 1.35; // Spur-Abstand in Metern
const double _playerZ = 7.0; // Spieler-Position vor der Kamera
const double _gravity = 26.0;
const double _jumpV0 = 8.6;
const double _rollTime = 0.72;

class _PixelRunnerScreenState extends State<PixelRunnerScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final _Game _g;
  final FocusNode _focus = FocusNode();
  Duration _last = Duration.zero;

  double _panX = 0;
  double _panY = 0;
  bool _panUsed = false;

  @override
  void initState() {
    super.initState();
    _g = _Game()..onHigh = _saveHigh;
    _loadHigh();
    _ticker = createTicker(_tick)..start();
  }

  Future<void> _loadHigh() async {
    final p = await SharedPreferences.getInstance();
    _g.setHigh(p.getInt('run_high') ?? 0);
  }

  Future<void> _saveHigh(int v) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('run_high', v);
  }

  void _tick(Duration elapsed) {
    if (!mounted) return;
    final dt = _last == Duration.zero
        ? 1 / 60
        : (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _g.update(dt.clamp(0.0, 0.05));
  }

  @override
  void dispose() {
    _ticker.dispose();
    _g.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onKey(KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.keyA) {
      _g.moveLane(-1);
    } else if (k == LogicalKeyboardKey.arrowRight ||
        k == LogicalKeyboardKey.keyD) {
      _g.moveLane(1);
    } else if (k == LogicalKeyboardKey.arrowUp ||
        k == LogicalKeyboardKey.keyW ||
        k == LogicalKeyboardKey.space) {
      if (_g.tryJump()) HapticFeedback.mediumImpact();
    } else if (k == LogicalKeyboardKey.arrowDown ||
        k == LogicalKeyboardKey.keyS) {
      if (_g.tryRoll()) HapticFeedback.selectionClick();
    } else if (k == LogicalKeyboardKey.escape) {
      _g.togglePause();
    }
  }

  void _swipe(double dx, double dy) {
    if (!_g.started) {
      _g.start();
      HapticFeedback.mediumImpact();
      return;
    }
    if (dx.abs() > dy.abs()) {
      _g.moveLane(dx < 0 ? -1 : 1);
      HapticFeedback.selectionClick();
    } else if (dy < 0) {
      if (_g.tryJump()) HapticFeedback.mediumImpact();
    } else {
      if (_g.tryRoll()) HapticFeedback.selectionClick();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0F1C),
      body: KeyboardListener(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (_) {
            _panX = 0;
            _panY = 0;
            _panUsed = false;
          },
          onPanUpdate: (d) {
            _panX += d.delta.dx;
            _panY += d.delta.dy;
            if (_panUsed) return;
            if (_panX.abs() > 16 && _panX.abs() > _panY.abs() * 1.15) {
              _panUsed = true;
              _swipe(_panX, 0);
            } else if (_panY < -18 && _panY.abs() > _panX.abs()) {
              _panUsed = true;
              _swipe(0, -1);
            } else if (_panY > 18 && _panY.abs() > _panX.abs()) {
              _panUsed = true;
              _swipe(0, 1);
            }
          },
          onPanEnd: (d) {
            if (!_panUsed && !_g.dead && !_g.paused) {
              final vx = d.velocity.pixelsPerSecond.dx;
              final vy = d.velocity.pixelsPerSecond.dy;
              if (vx.abs() > 110 && vx.abs() > vy.abs()) {
                _swipe(vx, 0);
              } else if (vy < -110) {
                _swipe(0, -1);
              } else if (vy > 110) {
                _swipe(0, 1);
              }
            }
            _panX = 0;
            _panY = 0;
            _panUsed = false;
          },
          onTap: () {
            if (!_g.started) {
              _g.start();
              HapticFeedback.mediumImpact();
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                key: const Key('runner_canvas'),
                child: CustomPaint(
                  painter: _SubwayPainter(_g),
                  isComplex: true,
                  willChange: true,
                ),
              ),
              _hud(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hud(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: _g,
        builder: (context, _) {
          final g = _g;
          return Stack(
            children: [
              Positioned(top: 8, left: 18, child: _scoreBlock(g)),
              Positioned(
                top: 14,
                right: 12,
                child: Row(children: [
                  _coinPill(g),
                  const SizedBox(width: 8),
                  _roundButton(
                    icon: Icons.home_rounded,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 8),
                  _roundButton(
                    icon: Icons.pause_rounded,
                    onTap: g.started && !g.dead ? g.togglePause : null,
                  ),
                ]),
              ),
              if (g.magnetT > 0 || g.x2T > 0)
                Positioned(
                  top: 96,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (g.magnetT > 0)
                        _powerChip(
                          'MAGNET',
                          g.magnetT / 8,
                          const Color(0xFF4FC3F7),
                          Icons.bolt_rounded,
                        ),
                      if (g.magnetT > 0 && g.x2T > 0) const SizedBox(width: 8),
                      if (g.x2T > 0)
                        _powerChip(
                          '2× SCORE',
                          g.x2T / 12,
                          const Color(0xFF81C784),
                          Icons.close_rounded,
                        ),
                    ],
                  ),
                ),
              Positioned(
                bottom: 26,
                left: 0,
                right: 0,
                child: _hint(g),
              ),
              if (!g.started) _startOverlay(g),
              if (g.dead && g.deathT > 0.8) _gameOver(g),
              if (g.paused) _pauseOverlay(g),
            ],
          );
        },
      ),
    );
  }

  Widget _scoreBlock(_Game g) {
    return LiquidGlass(
      isDark: true,
      radius: 18,
      padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
      shadow: false,
      tint: const Color(0xFF4FC3F7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'SCORE',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 4,
            ),
          ),
          Text(
            _fmt(g.score.toInt()),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 40,
              height: 1.05,
              fontWeight: FontWeight.w900,
              fontFeatures: [FontFeature.tabularFigures()],
              shadows: [
                Shadow(
                    color: Color(0xAA000000),
                    offset: Offset(0, 3),
                    blurRadius: 8),
                Shadow(
                    color: Color(0x66000000),
                    offset: Offset(0, 1),
                    blurRadius: 2),
              ],
            ),
          ),
          Text(
            'BEST ${_fmt(g.high)}',
            style: const TextStyle(
              color: Color(0xFFFFD54F),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
              shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
            ),
          ),
        ],
      ),
    );
  }

  Widget _coinPill(_Game g) {
    return LiquidGlass(
      isDark: true,
      radius: 21,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      shadow: false,
      tint: const Color(0xFFFFC107),
      child: SizedBox(
        height: 42,
        child: Row(children: [
          Container(
            width: 22,
            height: 22,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [Color(0xFFFFF176), Color(0xFFFFC107), Color(0xFFE65100)],
                stops: [0.0, 0.65, 1.0],
              ),
              boxShadow: [
                BoxShadow(
                    color: Color(0x66FFC107), blurRadius: 8, spreadRadius: 1),
              ],
            ),
            child: const Center(
              child: Text(
                '∞',
                style: TextStyle(
                  fontSize: 13,
                  height: 1,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF7A4A00),
                ),
              ),
            ),
          ),
          const SizedBox(width: 7),
          Text(
            '${g.coins}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w900,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _roundButton({required IconData icon, VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: LiquidGlass(
        isDark: true,
        radius: 21,
        padding: EdgeInsets.zero,
        shadow: false,
        tint: const Color(0xFF4FC3F7),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }

  Widget _powerChip(String label, double progress, Color color, IconData icon) {
    return LiquidGlass(
      isDark: true,
      radius: 14,
      padding: const EdgeInsets.fromLTRB(9, 7, 9, 8),
      shadow: false,
      tint: color,
      child: SizedBox(
        width: 112,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, color: color, size: 15),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                ),
              ),
            ]),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                minHeight: 4,
                backgroundColor: Colors.white12,
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hint(_Game g) {
    final show = g.started && !g.dead && !g.paused && g.hintT < 6;
    if (!show) return const SizedBox.shrink();
    final fade = g.hintT < 4.5 ? 1.0 : (6 - g.hintT) / 1.5;
    return IgnorePointer(
      child: Opacity(
        opacity: fade.clamp(0.0, 1.0),
        child: Center(
          child: LiquidGlass(
            isDark: true,
            radius: 30,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            shadow: false,
            tint: const Color(0xFF4FC3F7),
            child: const Text(
              '← →  SPUR     ↑  SPRINGEN     ↓  ROLLEN',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _startOverlay(_Game g) {
    return Positioned.fill(
      child: IgnorePointer(
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withOpacity(0.25),
                Colors.transparent,
                Colors.black.withOpacity(0.55),
              ],
              stops: const [0.0, 0.45, 1.0],
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'INFINITY RUN',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                  shadows: [
                    Shadow(color: Color(0xFF00E5FF), blurRadius: 22),
                    Shadow(
                        color: Colors.black87,
                        offset: Offset(0, 4),
                        blurRadius: 8),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'SUBWAY SURFERS STYLE',
                style: TextStyle(
                  color: Color(0xFFFFD54F),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 4,
                ),
              ),
              const SizedBox(height: 42),
              Transform.translate(
                offset: Offset(0, -5 * sin(g.time * 4)),
                child: LiquidGlass(
                  isDark: true,
                  radius: 40,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                  tint: const Color(0xFF4FC3F7),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.keyboard_arrow_up_rounded,
                        color: Colors.white, size: 26),
                    SizedBox(width: 8),
                    Text(
                      'NACH OBEN WISCHEN ZUM START',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _gameOver(_Game g) {
    final newBest = g.score.toInt() >= g.high && g.score > 0;
    return Positioned.fill(
      child: Container(
        color: Colors.black.withOpacity(0.55),
        child: Center(
          child: SizedBox(
            width: 340,
            child: LiquidGlass(
              isDark: true,
              radius: 28,
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
              tint: const Color(0xFF4FC3F7),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'GAME OVER',
                    style: TextStyle(
                      color: Color(0xFFFF5252),
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 4,
                    ),
                  ),
                  if (newBest) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFD54F).withOpacity(0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFFFD54F)),
                      ),
                      child: const Text(
                        'NEUER REKORD!',
                        style: TextStyle(
                          color: Color(0xFFFFD54F),
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    _fmt(g.score.toInt()),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 56,
                      height: 1,
                      fontWeight: FontWeight.w900,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'PUNKTE',
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 3,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _stat('MÜNZEN', '${g.coins}', const Color(0xFFFFC107)),
                      Container(width: 1, height: 34, color: Colors.white12),
                      _stat('BEST', _fmt(g.high), const Color(0xFF4FC3F7)),
                    ],
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: () {
                        _g.reset();
                        HapticFeedback.mediumImpact();
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF00BCD4),
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: const Icon(Icons.replay_rounded),
                      label: const Text(
                        'NOCHMAL',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.home_rounded, size: 18),
                    label: const Text('Menü'),
                    style:
                        TextButton.styleFrom(foregroundColor: Colors.white70),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 22,
            fontWeight: FontWeight.w900,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 2,
          ),
        ),
      ],
    );
  }

  Widget _pauseOverlay(_Game g) {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withOpacity(0.6),
        child: Center(
          child: SizedBox(
            width: 320,
            child: LiquidGlass(
              isDark: true,
              radius: 28,
              padding: const EdgeInsets.all(24),
              tint: const Color(0xFF4FC3F7),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'PAUSE',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 6,
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: g.togglePause,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF00BCD4),
                      foregroundColor: Colors.black,
                      minimumSize: const Size(220, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('WEITER'),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Menü',
                        style: TextStyle(color: Colors.white70)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _fmt(int v) {
  return v.toString().replaceAllMapped(
        RegExp(r'(\d)(?=(\d{3})+$)'),
        (m) => '${m[1]},',
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// Spielmodell
// ─────────────────────────────────────────────────────────────────────────────

class _Train {
  final int lane;
  double z;
  final double length;
  final int color;
  _Train(
      {required this.lane,
      required this.z,
      required this.length,
      required this.color});
}

class _Barrier {
  final int lane;
  double z;
  final bool low;
  _Barrier({required this.lane, required this.z, required this.low});
}

class _Coin {
  double x;
  double z;
  double y;
  bool taken;
  _Coin({required this.x, required this.z, required this.y}) : taken = false;
}

class _Power {
  double x;
  double z;
  final bool magnet;
  bool taken;
  _Power({required this.x, required this.z, required this.magnet})
      : taken = false;
}

class _Game extends ChangeNotifier {
  final Random _rng = Random();
  void Function(int high)? onHigh;

  _Game() {
    _seedStart();
  }

  int lane = 1;
  double laneX = 0;
  double jumpY = 0;
  double jumpV = 0;
  double rollT = 0;
  double runPhase = 0;
  double speed = 8.5;
  double dist = 0;
  double score = 0;
  int coins = 0;
  int high = 0;
  bool started = false;
  bool dead = false;
  bool paused = false;
  double deathT = 0;
  double time = 0;
  double hintT = 0;
  double shake = 0;
  double magnetT = 0;
  double x2T = 0;

  double spawnT = 1.2;
  double coinT = 0.6;
  double powerT = 24;
  double nextArch = 60;

  final List<_Train> trains = [];
  final List<_Barrier> barriers = [];
  final List<_Coin> coinList = [];
  final List<_Power> powers = [];
  final List<double> arches = [];

  void start() {
    if (started) return;
    started = true;
    hintT = 0;
    jumpV = _jumpV0;
    notifyListeners();
  }

  void setHigh(int value) {
    if (high == value) return;
    high = value;
    notifyListeners();
  }

  void moveLane(int dir) {
    if (!started || dead || paused) return;
    final n = (lane + dir).clamp(0, 2);
    if (n == lane) return;
    lane = n;
    notifyListeners();
  }

  bool tryJump() {
    if (!started) {
      start();
      return true;
    }
    if (dead || paused) return false;
    if (jumpY > 0.05 && jumpV > 0) return false;
    rollT = 0;
    jumpV = _jumpV0;
    notifyListeners();
    return true;
  }

  bool tryRoll() {
    if (!started || dead || paused) return false;
    if (jumpY > 0.25) {
      jumpV = -16;
    } else {
      rollT = _rollTime;
    }
    notifyListeners();
    return true;
  }

  void togglePause() {
    if (!started || dead) return;
    paused = !paused;
    notifyListeners();
  }

  void reset() {
    lane = 1;
    laneX = 0;
    jumpY = 0;
    jumpV = _jumpV0;
    rollT = 0;
    runPhase = 0;
    speed = 8.5;
    dist = 0;
    score = 0;
    coins = 0;
    dead = false;
    paused = false;
    started = true;
    deathT = 0;
    hintT = 0;
    shake = 0;
    magnetT = 0;
    x2T = 0;
    spawnT = 1.3;
    coinT = 0.7;
    powerT = 24;
    nextArch = 60;
    trains.clear();
    barriers.clear();
    coinList.clear();
    powers.clear();
    arches.clear();
    _seedStart();
    notifyListeners();
  }

  /// Erste Hindernisse direkt vor dem Start, damit sofort Action ist.
  void _seedStart() {
    trains.add(_Train(lane: 0, z: 56, length: 15, color: 0));
    barriers.add(_Barrier(lane: 1, z: 34, low: true));
    _coinArc(1, 34);
    _coinLine(1, 42, 5);
    barriers.add(_Barrier(lane: 2, z: 72, low: false));
    _coinLine(0, 22, 4);
    arches.add(48);
  }

  void update(double dt) {
    if (paused) return;
    time += dt;
    if (!started) {
      runPhase += dt * 2.0;
      notifyListeners();
      return;
    }
    if (dead) {
      deathT += dt;
      shake = max(0.0, shake - dt * 2.2);
      notifyListeners();
      return;
    }

    hintT += dt;
    final target = (lane - 1) * _laneW;
    laneX += (target - laneX) * (1 - exp(-dt * 16));

    if (jumpY > 0 || jumpV > 0) {
      jumpV -= _gravity * dt;
      jumpY += jumpV * dt;
      if (jumpY <= 0) {
        jumpY = 0;
        jumpV = 0;
      }
    }
    if (rollT > 0) rollT = max(0.0, rollT - dt);

    speed = min(30.0, 8.5 + dist * 0.011);
    dist += speed * dt;
    score += speed * dt * (x2T > 0 ? 2 : 1);
    runPhase += dt * (9 + speed * 0.55);
    if (magnetT > 0) magnetT = max(0.0, magnetT - dt);
    if (x2T > 0) x2T = max(0.0, x2T - dt);
    if (shake > 0) shake = max(0.0, shake - dt * 2.5);

    spawnT -= dt;
    if (spawnT <= 0) {
      spawnT = max(0.55, 1.2 - speed * 0.022) + _rng.nextDouble() * 0.3;
      _spawnRow();
    }
    coinT -= dt;
    if (coinT <= 0) {
      coinT = 0.85 + _rng.nextDouble() * 0.7;
      _spawnCoinLine();
    }
    powerT -= dt;
    if (powerT <= 0) {
      powerT = 24 + _rng.nextDouble() * 14;
      _spawnPower();
    }
    if (dist > nextArch) {
      nextArch += 55;
      arches.add(120);
    }

    for (final t in trains) {
      t.z -= speed * dt;
    }
    for (final b in barriers) {
      b.z -= speed * dt;
    }
    for (final c in coinList) {
      c.z -= speed * dt;
    }
    for (final p in powers) {
      p.z -= speed * dt;
    }
    for (var i = 0; i < arches.length; i++) {
      arches[i] -= speed * dt;
    }

    trains.removeWhere((t) => t.z + t.length < 6.0);
    barriers.removeWhere((b) => b.z < 6.2);
    coinList.removeWhere((c) => c.taken || c.z < 6.2);
    powers.removeWhere((p) => p.taken || p.z < 6.2);
    arches.removeWhere((z) => z < 1.5);

    _collide(dt);
    notifyListeners();
  }

  bool _laneClear(int l, double a, double b) {
    for (final t in trains) {
      if (t.lane != l) continue;
      if (t.z - 4 < b && t.z + t.length + 4 > a) return false;
    }
    for (final x in barriers) {
      if (x.lane != l) continue;
      if (x.z - 4 < b && x.z + 4 > a) return false;
    }
    return true;
  }

  void _spawnRow() {
    const z = 115.0;
    final r = _rng.nextDouble();
    if (r < 0.5) {
      final lanes = [0, 1, 2]..shuffle(_rng);
      for (final l in lanes) {
        if (!_laneClear(l, z - 2, z + 32)) continue;
        final len = 14 + _rng.nextDouble() * 10;
        trains.add(_Train(
          lane: l,
          z: z,
          length: len,
          color: _rng.nextInt(4),
        ));
        final free =
            [0, 1, 2].where((x) => x != l && _laneClear(x, z, z + 12)).toList();
        if (free.isNotEmpty) {
          _coinLine(
              free[_rng.nextInt(free.length)], z + 3, 6 + _rng.nextInt(4));
        }
        return;
      }
      return;
    }
    if (r < 0.72) {
      _barrierRow(low: true, z: z);
      return;
    }
    if (r < 0.9) {
      _barrierRow(low: false, z: z);
      return;
    }
    final l = _rng.nextInt(3);
    if (_laneClear(l, z, z + 10)) _coinLine(l, z, 7);
  }

  void _barrierRow({required bool low, required double z}) {
    final blocked = <int>{};
    for (final t in trains) {
      if (t.z - 2 < z + 1 && t.z + t.length + 2 > z) blocked.add(t.lane);
    }
    final free = [0, 1, 2]
        .where((l) => !blocked.contains(l) && _laneClear(l, z, z + 1))
        .toList()
      ..shuffle(_rng);
    if (free.isEmpty) return;
    final maxCount = max(1, free.length - 1);
    var count = 1;
    if (maxCount > 1 && _rng.nextDouble() < 0.45) count = 2;
    for (var i = 0; i < count; i++) {
      barriers.add(_Barrier(lane: free[i], z: z, low: low));
      _coinArc(free[i], z);
    }
  }

  void _coinLine(int lane, double z, int n) {
    final x = (lane - 1) * _laneW;
    for (var i = 0; i < n; i++) {
      final cz = z + i * 1.15;
      if (cz > 125) break;
      coinList.add(_Coin(x: x, z: cz, y: 0.85));
    }
  }

  void _coinArc(int lane, double z) {
    final x = (lane - 1) * _laneW;
    for (var i = 0; i < 5; i++) {
      final t = i / 4;
      coinList.add(_Coin(
        x: x,
        z: z - 1.2 + t * 6.0,
        y: 0.85 + 1.45 * sin(pi * t),
      ));
    }
  }

  void _spawnCoinLine() {
    if (coinList.length > 40) return;
    final l = _rng.nextInt(3);
    if (!_laneClear(l, 100, 112)) return;
    _coinLine(l, 100, 4 + _rng.nextInt(4));
  }

  void _spawnPower() {
    final lanes = [0, 1, 2]..shuffle(_rng);
    for (final l in lanes) {
      if (!_laneClear(l, 108, 116)) continue;
      powers.add(_Power(
        x: (l - 1) * _laneW,
        z: 112,
        magnet: _rng.nextBool(),
      ));
      return;
    }
  }

  void _collide(double dt) {
    final px = laneX;

    for (final t in trains) {
      final tx = (t.lane - 1) * _laneW;
      if ((px - tx).abs() > 0.78) continue;
      if (t.z < _playerZ + 0.45 && t.z + t.length > _playerZ - 0.45) {
        _die();
        return;
      }
    }

    for (final b in barriers) {
      final bx = (b.lane - 1) * _laneW;
      if ((px - bx).abs() > 0.68) continue;
      if (b.z < _playerZ + 0.55 && b.z > _playerZ - 0.7) {
        if (b.low) {
          if (jumpY < 0.9) {
            _die();
            return;
          }
        } else {
          if (rollT <= 0) {
            _die();
            return;
          }
        }
      }
    }

    for (final c in coinList) {
      if (c.taken) continue;
      if (magnetT > 0 && c.z > _playerZ && c.z < _playerZ + 13) {
        final k = min(1.0, dt * 7);
        c.x += (px - c.x) * k;
        c.y += ((jumpY + 0.9) - c.y) * k;
      }
      if ((c.z - _playerZ).abs() > 0.8) continue;
      if ((c.x - px).abs() > 0.62) continue;
      if ((c.y - (jumpY + 0.9)).abs() > 0.9) continue;
      c.taken = true;
      coins++;
      score += 10 * (x2T > 0 ? 2 : 1);
    }

    for (final p in powers) {
      if (p.taken) continue;
      if ((p.z - _playerZ).abs() > 0.8) continue;
      if ((p.x - px).abs() > 0.7) continue;
      p.taken = true;
      if (p.magnet) {
        magnetT = 8;
      } else {
        x2T = 12;
      }
    }
  }

  void _die() {
    if (dead) return;
    dead = true;
    deathT = 0;
    shake = 0.9;
    final s = score.toInt();
    if (s > high) {
      high = s;
      onHigh?.call(s);
    }
    notifyListeners();
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Kamera & Projektion
// ─────────────────────────────────────────────────────────────────────────────

class _Cam {
  final Size size;
  final double horizon;
  final double camH;
  final double focal;
  final double camX;

  _Cam(this.size, _Game g)
      : horizon = size.height * 0.42,
        camH = 3.0,
        focal = size.height * 0.9,
        camX = g.laneX * 0.35;

  double scale(double z) => focal / z;

  Offset p(double x, double y, double z) {
    final s = focal / z;
    return Offset(
      size.width * 0.5 + (x - camX) * s,
      horizon + (camH - y) * s,
    );
  }
}

class _TrainColors {
  final Color body;
  final Color light;
  final Color dark;
  final Color roof;
  const _TrainColors(this.body, this.light, this.dark, this.roof);
}

const List<_TrainColors> _trainColors = [
  _TrainColors(Color(0xFFF2B705), Color(0xFFFFD54F), Color(0xFFB8860B),
      Color(0xFFFFE082)),
  _TrainColors(Color(0xFFE04545), Color(0xFFFF7B7B), Color(0xFF9E2A2A),
      Color(0xFFFFA0A0)),
  _TrainColors(Color(0xFF2FA6A0), Color(0xFF6FD6D0), Color(0xFF1B6E6A),
      Color(0xFF9FE8E3)),
  _TrainColors(Color(0xFF4C7BD9), Color(0xFF8FB2FF), Color(0xFF2C4E99),
      Color(0xFFB7CCFF)),
];

const List<Color> _buildingColors = [
  Color(0xFFC97B4A),
  Color(0xFFE0B47A),
  Color(0xFF5E8C8A),
  Color(0xFFB76E79),
  Color(0xFF6E86A3),
  Color(0xFFD4A24C),
  Color(0xFF8A9A5B),
];

class _SubwayPainter extends CustomPainter {
  final _Game g;
  _SubwayPainter(this.g) : super(repaint: g);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 40 || size.height < 40) return;
    final cam = _Cam(size, g);

    canvas.save();
    if (g.shake > 0) {
      canvas.translate(
        sin(g.time * 61) * g.shake * 9,
        cos(g.time * 47) * g.shake * 6,
      );
    }
    _sky(canvas, cam);
    _ground(canvas, cam);
    _tracks(canvas, cam);
    _buildings(canvas, cam);
    _fences(canvas, cam);
    _lamps(canvas, cam);
    _wires(canvas, cam);
    _arches(canvas, cam);
    _haze(canvas, cam);
    _entities(canvas, cam);
    _player(canvas, cam);
    _speedFx(canvas, cam);
    canvas.restore();

    _vignette(canvas, size);
    if (g.dead && g.deathT < 0.45) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = Colors.red.withOpacity((0.45 - g.deathT) * 0.9),
      );
    }
  }

  // ── Himmel ────────────────────────────────────────────────────────────────

  void _sky(Canvas canvas, _Cam cam) {
    final w = cam.size.width;
    final h = cam.size.height;
    final hz = cam.horizon;

    canvas.drawRect(
      Rect.fromLTRB(0, 0, w, hz + 2),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF1D4E89),
            Color(0xFF4C9EE0),
            Color(0xFFB9E4FA),
            Color(0xFFFFE3B3),
          ],
          stops: [0.0, 0.42, 0.78, 1.0],
        ).createShader(Rect.fromLTRB(0, 0, w, hz)),
    );

    // Sonne mit Glow
    final sun = Offset(w * 0.78, hz - h * 0.23);
    final sunR = h * 0.1;
    canvas.drawCircle(
      sun,
      sunR,
      Paint()
        ..shader = RadialGradient(
          colors: const [
            Color(0xFFFFF8D6),
            Color(0xFFFFD180),
            Color(0x00FFD180),
          ],
          stops: const [0.0, 0.35, 1.0],
        ).createShader(Rect.fromCircle(center: sun, radius: sunR)),
    );
    canvas.drawCircle(sun, h * 0.034, Paint()..color = const Color(0xFFFFFDE7));

    // Wolken (langsam driftend)
    for (var i = 0; i < 4; i++) {
      final base = _hash(i, 3);
      final x = ((base * w * 1.4) - g.dist * 0.5) % (w * 1.4) - w * 0.2;
      final y = hz * (0.08 + _hash(i, 7) * 0.42);
      _cloud(canvas, Offset(x, y), h * (0.02 + _hash(i, 11) * 0.018), 0.4);
    }

    // ferne Skyline (Parallaxe)
    final off = (g.dist * 0.7) % 54;
    final base = Path()..moveTo(0, hz + 2);
    for (var i = -1; i < (w / 54).ceil() + 2; i++) {
      final idx = i + (g.dist * 0.7 / 54).floor();
      final bh = hz * (0.05 + _hash(idx, 5) * 0.13);
      final x = i * 54 - off;
      base
        ..lineTo(x, hz - bh)
        ..lineTo(x + 40, hz - bh)
        ..lineTo(x + 40, hz);
    }
    base
      ..lineTo(w, hz + 2)
      ..close();
    canvas.drawPath(
        base, Paint()..color = const Color(0xFF8FB4CF).withOpacity(0.55));

    final off2 = (g.dist * 1.1) % 38;
    final base2 = Path()..moveTo(0, hz + 2);
    for (var i = -1; i < (w / 38).ceil() + 2; i++) {
      final idx = i + (g.dist * 1.1 / 38).floor();
      final bh = hz * (0.03 + _hash(idx, 9) * 0.08);
      final x = i * 38 - off2;
      base2
        ..lineTo(x, hz - bh)
        ..lineTo(x + 26, hz - bh)
        ..lineTo(x + 26, hz);
    }
    base2
      ..lineTo(w, hz + 2)
      ..close();
    canvas.drawPath(
        base2, Paint()..color = const Color(0xFF6E93AF).withOpacity(0.55));
  }

  void _cloud(Canvas canvas, Offset p, double r, double alpha) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [Colors.white.withOpacity(alpha), Colors.white.withOpacity(0)],
      ).createShader(Rect.fromCircle(center: p, radius: r * 2.4));
    canvas.drawOval(
      Rect.fromCenter(center: p, width: r * 3.8, height: r * 1.4),
      paint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: p.translate(-r * 0.9, r * 0.05),
        width: r * 2.0,
        height: r * 1.1,
      ),
      paint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: p.translate(r * 0.8, -r * 0.05),
        width: r * 2.2,
        height: r,
      ),
      paint,
    );
  }

  // ── Boden & Gleise ────────────────────────────────────────────────────────

  void _ground(Canvas canvas, _Cam cam) {
    final w = cam.size.width;
    final h = cam.size.height;
    final hz = cam.horizon;

    canvas.drawRect(
      Rect.fromLTRB(0, hz, w, h),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF8A919B), Color(0xFF5B626B)],
        ).createShader(Rect.fromLTRB(0, hz, w, h)),
    );

    // Gehwege an beiden Seiten
    for (final side in [-1.0, 1.0]) {
      final inner = side * 2.08;
      final outer = side * 3.6;
      final a = cam.p(inner, 0.14, 2.0);
      final b = cam.p(outer, 0.14, 2.0);
      final c = cam.p(outer, 0.14, 90);
      final d = cam.p(inner, 0.14, 90);
      canvas.drawPath(
        _quad(a, b, c, d),
        Paint()..color = const Color(0xFFBDB6A8),
      );
      // Bordsteinkante
      final e = cam.p(inner, 0.0, 2.0);
      final f = cam.p(inner, 0.0, 90);
      canvas.drawPath(
        _quad(e, f, d, a),
        Paint()..color = const Color(0xFF8F887C),
      );
    }

    // Schotterbett pro Gleis
    for (var lane = 0; lane < 3; lane++) {
      final cx = (lane - 1) * _laneW;
      final a = cam.p(cx - 0.64, 0.01, 1.7);
      final b = cam.p(cx + 0.64, 0.01, 1.7);
      final c = cam.p(cx + 0.64, 0.01, 120);
      final d = cam.p(cx - 0.64, 0.01, 120);
      canvas.drawPath(
        _quad(a, b, c, d),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF4B4E52), Color(0xFF64676B)],
          ).createShader(Rect.fromLTRB(a.dx, c.dy, b.dx, a.dy)),
      );
      // Betonkanten
      for (final s in [-1.0, 1.0]) {
        final x = cx + s * 0.64;
        final p0 = cam.p(x - 0.035, 0.05, 1.7);
        final p1 = cam.p(x + 0.035, 0.05, 1.7);
        final p2 = cam.p(x + 0.035, 0.05, 110);
        final p3 = cam.p(x - 0.035, 0.05, 110);
        canvas.drawPath(
            _quad(p0, p1, p2, p3), Paint()..color = const Color(0xFF9A948A));
      }
    }
  }

  void _tracks(Canvas canvas, _Cam cam) {
    // Schwellen (scrollen mit der Distanz)
    const gap = 1.15;
    final off = g.dist % gap;
    for (var lane = 0; lane < 3; lane++) {
      final cx = (lane - 1) * _laneW;
      for (double z = 2.1 - off; z < 58; z += gap) {
        if (z < 1.7) continue;
        final a = cam.p(cx - 0.56, 0.035, z);
        final b = cam.p(cx + 0.56, 0.035, z);
        final c = cam.p(cx + 0.56, 0.035, z + 0.24);
        final d = cam.p(cx - 0.56, 0.035, z + 0.24);
        final fade = (1.0 - z / 90).clamp(0.35, 1.0);
        canvas.drawPath(
          _quad(a, b, c, d),
          Paint()..color = const Color(0xFF5B4433).withOpacity(0.9 * fade),
        );
        canvas.drawPath(
          _quad(a, b, c, d),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.7
            ..color = Colors.black.withOpacity(0.18 * fade),
        );
      }
    }

    // Schienen
    for (var lane = 0; lane < 3; lane++) {
      final cx = (lane - 1) * _laneW;
      for (final s in [-1.0, 1.0]) {
        final x = cx + s * 0.34;
        final a = cam.p(x - 0.03, 0.09, 1.7);
        final b = cam.p(x + 0.03, 0.09, 1.7);
        final c = cam.p(x + 0.03, 0.09, 110);
        final d = cam.p(x - 0.03, 0.09, 110);
        canvas.drawPath(
          _quad(a, b, c, d),
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF2F4F6), Color(0xFFB0B6BC)],
            ).createShader(Rect.fromLTRB(a.dx, c.dy, b.dx, a.dy)),
        );
        canvas.drawLine(
          Offset(a.dx, a.dy),
          Offset(d.dx, d.dy),
          Paint()
            ..color = Colors.black.withOpacity(0.35)
            ..strokeWidth = 1.1,
        );
      }
      // Stromschiene
      final tx = cx + 0.47;
      canvas.drawLine(
        cam.p(tx, 0.12, 2.0),
        cam.p(tx, 0.12, 70),
        Paint()
          ..color = const Color(0xFF8D6E3A)
          ..strokeWidth = 2.2,
      );
    }
  }

  // ── Stadt ─────────────────────────────────────────────────────────────────

  void _buildings(Canvas canvas, _Cam cam) {
    const gap = 9.5;
    final k0 = ((g.dist + 1.5) / gap).floor();
    for (var k = k0 + 14; k >= k0; k--) {
      final z = k * gap - g.dist;
      if (z < 1.6) continue;
      for (final side in [-1.0, 1.0]) {
        if (_hash(k, (side * 3).round() + 1) < 0.12) continue;
        final h = 7.0 + _hash(k, (side * 5).round() + 2) * 11.0;
        final w = 4.5 + _hash(k, (side * 7).round() + 3) * 3.0;
        _building(canvas, cam, side, z, w, h, k);
      }
    }
  }

  void _building(
    Canvas canvas,
    _Cam cam,
    double side,
    double z,
    double w,
    double h,
    int k,
  ) {
    const depth = 7.0;
    final inner = side * 2.85;
    final outer = inner + side * w;
    final body = _buildingColors[
        (_hash(k, (side * 11).round() + 5) * _buildingColors.length).floor() %
            _buildingColors.length];
    final dark = Color.lerp(body, Colors.black, 0.28)!;
    final light = Color.lerp(body, Colors.white, 0.18)!;

    final b0 = cam.p(inner, 0, z);
    final b1 = cam.p(outer, 0, z);
    final t0 = cam.p(inner, h, z);
    final t1 = cam.p(outer, h, z);
    final sb = cam.p(inner, 0, z + depth);
    final st = cam.p(inner, h, z + depth);

    // Innere Seitenfläche (zeigt zu den Gleisen)
    final sideRect = Rect.fromPoints(b0, st);
    if (sideRect.width.abs() > 0.5 && sideRect.height.abs() > 0.5) {
      canvas.drawPath(
        _quad(b0, sb, st, t0),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: side < 0 ? [dark, body] : [body, dark],
          ).createShader(sideRect),
      );

      // Fenster auf der Seitenfläche
      if (z < 70) {
        final rows = min(8, ((h - 2.0) / 1.35).floor());
        final cols = min(6, (depth / 1.25).floor());
        for (var r = 0; r < rows; r++) {
          for (var c = 0; c < cols; c++) {
            final wz = z + 0.6 + c * 1.2;
            final wy = 1.5 + r * 1.3;
            final lit =
                _hash(k * 13 + r * 31 + c * 7, side.round() + 17) > 0.45;
            final x = inner - side * 0.01;
            final wa = cam.p(x, wy, wz);
            final wb = cam.p(x, wy, wz + 0.75);
            final wc = cam.p(x, wy + 0.8, wz + 0.75);
            final wd = cam.p(x, wy + 0.8, wz);
            canvas.drawPath(
              _quad(wa, wb, wc, wd),
              Paint()
                ..color = lit
                    ? const Color(0xFFFFE082).withOpacity(0.9)
                    : const Color(0xFF243447).withOpacity(0.55),
            );
          }
        }
      }
    }

    // Vorderfront
    final front = Rect.fromLTRB(
      min(b0.dx, b1.dx),
      min(t0.dy, t1.dy),
      max(b0.dx, b1.dx),
      max(b0.dy, b1.dy),
    );
    if (front.width < 0.5 || front.height < 0.5) return;
    canvas.drawPath(
      _quad(b0, b1, t1, t0),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [light, body, dark],
        ).createShader(front),
    );

    // Fenster auf der Front
    final cols = front.width > 40 ? 3 : 2;
    final rows = min(6, max(2, (front.height / 46).floor()));
    final cw = front.width / (cols * 2 + 1);
    final rh = front.height / (rows + 2.2);
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final lit = _hash(k * 7 + r * 11 + c * 3, 23) > 0.5;
        final rect = Rect.fromLTWH(
          front.left + cw * (c * 2 + 1),
          front.top + rh * (r + 0.8),
          cw,
          rh * 0.62,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(1.5)),
          Paint()
            ..color = lit
                ? const Color(0xFFFFE082).withOpacity(0.95)
                : const Color(0xFF1E2C3C).withOpacity(0.65),
        );
      }
    }

    // Erdgeschoss / Laden
    final groundH = min(front.height * 0.22, 34.0);
    canvas.drawRect(
      Rect.fromLTRB(
          front.left, front.bottom - groundH, front.right, front.bottom),
      Paint()..color = dark.withOpacity(0.85),
    );
    final doorW = front.width * 0.28;
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(front.center.dx, front.bottom - groundH * 0.45),
        width: doorW,
        height: groundH * 0.7,
      ),
      Paint()..color = const Color(0xFF101820).withOpacity(0.8),
    );
    // Markise
    canvas.drawRect(
      Rect.fromLTWH(front.left, front.bottom - groundH, front.width, 3),
      Paint()..color = light.withOpacity(0.9),
    );

    // Dachkante
    canvas.drawLine(
      t0,
      t1,
      Paint()
        ..color = Colors.white.withOpacity(0.35)
        ..strokeWidth = 1.5,
    );
  }

  void _fences(Canvas canvas, _Cam cam) {
    for (final side in [-1.0, 1.0]) {
      final x = side * 2.22;
      for (final y in [0.55, 1.0]) {
        final a = cam.p(x, y, 1.8);
        final b = cam.p(x, y + 0.045, 1.8);
        final c = cam.p(x, y + 0.045, 70);
        final d = cam.p(x, y, 70);
        canvas.drawPath(
          _quad(a, b, c, d),
          Paint()..color = const Color(0xFF98A2AE).withOpacity(0.8),
        );
      }
      for (double z = 2.0; z < 55; z += 2.4) {
        final p0 = cam.p(x, 0, z);
        final p1 = cam.p(x, 1.05, z);
        canvas.drawLine(
          p0,
          p1,
          Paint()
            ..color = const Color(0xFF7E8894)
            ..strokeWidth = max(1.0, 0.035 * cam.scale(z)),
        );
      }
    }
  }

  void _lamps(Canvas canvas, _Cam cam) {
    const gap = 20.0;
    final k0 = (g.dist / gap).floor();
    for (var k = k0 + 4; k >= k0; k--) {
      final z = k * gap - g.dist;
      if (z < 2.5) continue;
      for (final side in [-1.0, 1.0]) {
        final base = cam.p(side * 2.55, 0, z);
        final top = cam.p(side * 2.55, 4.6, z);
        final arm = cam.p(side * 1.95, 4.75, z);
        final width = max(1.2, 0.05 * cam.scale(z));
        canvas.drawLine(
          base,
          top,
          Paint()
            ..color = const Color(0xFF3B4450)
            ..strokeWidth = width,
        );
        canvas.drawLine(
          top,
          arm,
          Paint()
            ..color = const Color(0xFF3B4450)
            ..strokeWidth = width,
        );
        final r = max(1.5, 0.09 * cam.scale(z));
        canvas.drawCircle(
          arm.translate(0, r * 0.4),
          r * 2.4,
          Paint()
            ..shader = RadialGradient(
              colors: [
                const Color(0xFFFFF3C4).withOpacity(0.55),
                const Color(0x00FFF3C4),
              ],
            ).createShader(Rect.fromCircle(center: arm, radius: r * 2.4)),
        );
        canvas.drawCircle(arm, r, Paint()..color = const Color(0xFFFFF8E1));
      }
    }
  }

  void _wires(Canvas canvas, _Cam cam) {
    // durchgehende Fahrleitungen
    for (var lane = 0; lane < 3; lane++) {
      final x = (lane - 1) * _laneW;
      canvas.drawLine(
        cam.p(x, 5.05, 2.2),
        cam.p(x, 5.05, 100),
        Paint()
          ..color = Colors.black.withOpacity(0.45)
          ..strokeWidth = 1.2,
      );
    }

    // Querträger
    const gap = 30.0;
    final k0 = (g.dist / gap).floor();
    for (var k = k0 + 3; k >= k0; k--) {
      final z = k * gap - g.dist;
      if (z < 3) continue;
      final w = max(1.2, 0.05 * cam.scale(z));
      final beam = Paint()
        ..color = const Color(0xFF2F3742)
        ..strokeWidth = w;
      canvas.drawLine(cam.p(-2.7, 0, z), cam.p(-2.7, 5.55, z), beam);
      canvas.drawLine(cam.p(2.7, 0, z), cam.p(2.7, 5.55, z), beam);
      canvas.drawLine(cam.p(-2.8, 5.45, z), cam.p(2.8, 5.45, z), beam);
      for (var lane = 0; lane < 3; lane++) {
        final x = (lane - 1) * _laneW;
        canvas.drawLine(
          cam.p(x, 5.45, z),
          cam.p(x, 5.05, z),
          Paint()
            ..color = const Color(0xFF2F3742)
            ..strokeWidth = max(0.8, w * 0.5),
        );
      }
    }
  }

  void _arches(Canvas canvas, _Cam cam) {
    final list = [...g.arches]..sort((a, b) => b.compareTo(a));
    for (final z in list) {
      if (z < 2) continue;
      _arch(canvas, cam, z);
    }
  }

  void _arch(Canvas canvas, _Cam cam, double z) {
    const px = 2.6;
    const pillarW = 0.42;
    const height = 5.0;
    const depth = 0.6;
    final s = cam.scale(z);

    for (final side in [-1.0, 1.0]) {
      final x = side * px;
      final front = Rect.fromLTRB(
        cam.p(x - pillarW / 2, height, z).dx,
        cam.p(x - pillarW / 2, height, z).dy,
        cam.p(x + pillarW / 2, 0, z).dx,
        cam.p(x + pillarW / 2, 0, z).dy,
      );
      final sideQuad = _quad(
        cam.p(x - side * pillarW / 2, 0, z),
        cam.p(x - side * pillarW / 2, 0, z + depth),
        cam.p(x - side * pillarW / 2, height, z + depth),
        cam.p(x - side * pillarW / 2, height, z),
      );
      canvas.drawPath(sideQuad, Paint()..color = const Color(0xFF7D7266));
      canvas.drawRect(front, Paint()..color = const Color(0xFF9A8E80));
      canvas.drawRect(
        Rect.fromLTRB(
            front.left, front.bottom - 0.6 * s, front.right, front.bottom),
        Paint()..color = const Color(0xFF6A5F55),
      );
    }

    // Querbalken
    final beam = Rect.fromLTRB(
      cam.p(-px - 0.25, height + 0.55, z).dx,
      cam.p(0, height + 0.55, z).dy,
      cam.p(px + 0.25, height - 0.1, z).dx,
      cam.p(0, height - 0.1, z).dy,
    );
    canvas.drawRect(beam, Paint()..color = const Color(0xFF8C8073));
    canvas.drawRect(
      Rect.fromLTRB(
          beam.left, beam.top, beam.right, beam.top + max(1.5, 0.08 * s)),
      Paint()..color = const Color(0xFFB4A899),
    );

    // Schild
    final sign = Rect.fromCenter(
      center: Offset(beam.center.dx, beam.bottom + 0.42 * s),
      width: 2.3 * s,
      height: 0.62 * s,
    );
    if (sign.width > 8) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(sign, Radius.circular(0.08 * s)),
        Paint()..color = const Color(0xFF0E2233),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(sign, Radius.circular(0.08 * s)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1.0, 0.025 * s)
          ..color = const Color(0xFF00E5FF),
      );
      _text(
        canvas,
        'INFINITY',
        sign.center,
        sign.height * 0.5,
        const Color(0xFF00E5FF),
        letterSpacing: 2,
      );
    }

    // Warnleuchten
    for (final side in [-1.0, 1.0]) {
      final p = cam.p(side * (px - 0.15), height + 0.62, z);
      final blink = 0.5 + 0.5 * sin(g.time * 5 + z);
      canvas.drawCircle(
        p,
        max(1.5, 0.07 * s),
        Paint()..color = const Color(0xFFFF5252).withOpacity(0.4 + blink * 0.6),
      );
    }
  }

  void _haze(Canvas canvas, _Cam cam) {
    final hz = cam.horizon;
    final top = hz - cam.size.height * 0.13;
    final rect = Rect.fromLTRB(0, top, cam.size.width, hz + 2);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFFFE3B3).withOpacity(0),
            const Color(0xFFFFE3B3).withOpacity(0.28),
            const Color(0xFFFFE3B3).withOpacity(0.12),
          ],
          stops: const [0.0, 0.75, 1.0],
        ).createShader(rect),
    );
  }

  // ── Objekte ───────────────────────────────────────────────────────────────

  void _entities(Canvas canvas, _Cam cam) {
    final items = <_DrawItem>[];
    for (final t in g.trains) {
      items.add(_DrawItem(t.z + t.length, () => _train(canvas, cam, t)));
    }
    for (final b in g.barriers) {
      items.add(_DrawItem(b.z, () => _barrier(canvas, cam, b)));
    }
    for (final c in g.coinList) {
      items.add(_DrawItem(c.z, () => _coin(canvas, cam, c)));
    }
    for (final p in g.powers) {
      items.add(_DrawItem(p.z, () => _powerUp(canvas, cam, p)));
    }
    items.sort((a, b) => b.z.compareTo(a.z));
    for (final it in items) {
      it.draw();
    }
  }

  void _train(Canvas canvas, _Cam cam, _Train t) {
    final x = (t.lane - 1) * _laneW;
    final z0 = t.z;
    final z1 = t.z + t.length;
    if (z0 > 130) return;
    final w = 0.58;
    const h = 2.55;
    final cols = _trainColors[t.color % _trainColors.length];

    final nbl = cam.p(x - w, 0, z0);
    final nbr = cam.p(x + w, 0, z0);
    final ntl = cam.p(x - w, h, z0);
    final ntr = cam.p(x + w, h, z0);
    final fbl = cam.p(x - w, 0, z1);
    final fbr = cam.p(x + w, 0, z1);
    final ftl = cam.p(x - w, h, z1);
    final ftr = cam.p(x + w, h, z1);
    final s = cam.scale(z0);

    // Schatten
    final shadowCenter = cam.p(x, 0, min(z0 + 2.0, z1));
    canvas.drawOval(
      Rect.fromCenter(
        center: shadowCenter,
        width: 1.5 * s,
        height: 0.22 * s,
      ),
      Paint()..color = Colors.black.withOpacity(0.28),
    );

    // Dach
    if (cam.camH > h) {
      canvas.drawPath(
        _quad(ntl, ntr, ftr, ftl),
        Paint()..color = cols.roof,
      );
      // Dachlüfter
      for (var i = 0; i < 3; i++) {
        final vz = z0 + t.length * (0.25 + i * 0.25);
        final a = cam.p(x - 0.16, h + 0.16, vz);
        final b = cam.p(x + 0.16, h + 0.16, vz);
        final c = cam.p(x + 0.16, h, vz + 0.3);
        final d = cam.p(x - 0.16, h, vz + 0.3);
        canvas.drawPath(_quad(a, b, c, d), Paint()..color = cols.dark);
      }
    }

    // Seitenfläche
    final side = x >= cam.camX ? -1.0 : 1.0;
    if ((x - cam.camX).abs() > 0.04 && z0 < 60) {
      final sb = side < 0 ? nbl : nbr;
      final st = side < 0 ? ntl : ntr;
      final fb = side < 0 ? fbl : fbr;
      final ft = side < 0 ? ftl : ftr;
      final rect = Rect.fromPoints(sb, ft);
      if (rect.width.abs() > 1 && rect.height.abs() > 1) {
        canvas.drawPath(
          _quad(sb, fb, ft, st),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: side < 0
                  ? [cols.dark, cols.body, cols.light]
                  : [cols.light, cols.body, cols.dark],
            ).createShader(rect),
        );

        final xw = x + side * w;
        // Fensterband
        final n = max(2, (t.length / 2.4).floor());
        for (var i = 0; i < n; i++) {
          final wz = z0 + t.length * (0.08 + i * 0.84 / n);
          final wa = cam.p(xw, 2.02, wz);
          final wb = cam.p(xw, 2.02, wz + t.length * 0.55 / n);
          final wc = cam.p(xw, 1.42, wz + t.length * 0.55 / n);
          final wd = cam.p(xw, 1.42, wz);
          canvas.drawPath(
            _quad(wa, wb, wc, wd),
            Paint()
              ..shader = const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFD9F5FF), Color(0xFF5FA8C9)],
              ).createShader(Rect.fromPoints(wa, wc)),
          );
        }
        // Türen
        for (final f in [0.42, 0.56]) {
          final wz = z0 + t.length * f;
          final a = cam.p(xw, 2.1, wz);
          final b = cam.p(xw, 2.1, wz + 0.7);
          final c = cam.p(xw, 0.1, wz + 0.7);
          final d = cam.p(xw, 0.1, wz);
          canvas.drawPath(
            _quad(a, b, c, d),
            Paint()..color = cols.light.withOpacity(0.75),
          );
          canvas.drawLine(
            cam.p(xw, 2.1, wz),
            cam.p(xw, 0.1, wz),
            Paint()
              ..color = cols.dark
              ..strokeWidth = max(1.0, 0.02 * s),
          );
        }
        // Zierstreifen
        final a = cam.p(xw, 0.72, z0 + 0.2);
        final b = cam.p(xw, 0.72, z1 - 0.2);
        final c = cam.p(xw, 0.55, z1 - 0.2);
        final d = cam.p(xw, 0.55, z0 + 0.2);
        canvas.drawPath(
          _quad(a, b, c, d),
          Paint()..color = cols.light.withOpacity(0.9),
        );
        // Unterbau
        final ua = cam.p(xw, 0.32, z0);
        final ub = cam.p(xw, 0.32, z1);
        final uc = cam.p(xw, 0.0, z1);
        final ud = cam.p(xw, 0.0, z0);
        canvas.drawPath(
          _quad(ua, ub, uc, ud),
          Paint()..color = const Color(0xFF1B1B1B),
        );
      }
    }

    // Rückfront (zeigt zum Spieler)
    final rear = Rect.fromLTRB(nbl.dx, ntl.dy, nbr.dx, nbl.dy);
    if (rear.width > 1 && rear.height > 1) {
      final rr = RRect.fromRectAndRadius(
        rear,
        Radius.circular(min(6.0, 0.09 * s)),
      );
      canvas.drawRRect(
        rr,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [cols.light, cols.body, cols.dark],
            stops: const [0.0, 0.45, 1.0],
          ).createShader(rear),
      );

      // Dachkante
      canvas.drawRect(
        Rect.fromLTRB(
            rear.left, rear.top, rear.right, rear.top + rear.height * 0.07),
        Paint()..color = cols.roof,
      );

      // Zielschild
      final sign = Rect.fromCenter(
        center: Offset(rear.center.dx, rear.top + rear.height * 0.105),
        width: rear.width * 0.42,
        height: rear.height * 0.065,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(sign, Radius.circular(sign.height * 0.3)),
        Paint()..color = const Color(0xFF1A1A1A),
      );
      if (sign.width > 18) {
        _text(
          canvas,
          '∞',
          sign.center,
          sign.height * 0.8,
          const Color(0xFFFFC107),
        );
      }

      // Fenster
      for (final f in [0.12, 0.55]) {
        final wr = Rect.fromLTWH(
          rear.left + rear.width * f,
          rear.top + rear.height * 0.18,
          rear.width * 0.33,
          rear.height * 0.3,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(wr, Radius.circular(wr.height * 0.18)),
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFE3F8FF), Color(0xFF4A93B8)],
            ).createShader(wr),
        );
      }

      // Türnaht
      canvas.drawLine(
        Offset(rear.center.dx, rear.top + rear.height * 0.55),
        Offset(rear.center.dx, rear.bottom - rear.height * 0.06),
        Paint()
          ..color = cols.dark.withOpacity(0.8)
          ..strokeWidth = max(1.0, rear.width * 0.012),
      );

      // Rückleuchten
      for (final f in [0.16, 0.84]) {
        final p =
            Offset(rear.left + rear.width * f, rear.top + rear.height * 0.62);
        final r = rear.width * 0.035;
        canvas.drawCircle(
          p,
          r * 2.4,
          Paint()
            ..shader = RadialGradient(
              colors: [
                const Color(0xFFFF5252).withOpacity(0.55),
                const Color(0x00FF5252),
              ],
            ).createShader(Rect.fromCircle(center: p, radius: r * 2.4)),
        );
        canvas.drawCircle(p, r, Paint()..color = const Color(0xFFFF1744));
      }

      // Stoßstange
      canvas.drawRect(
        Rect.fromLTRB(
          rear.left,
          rear.bottom - rear.height * 0.07,
          rear.right,
          rear.bottom,
        ),
        Paint()..color = const Color(0xFF222222),
      );

      // Nummer
      if (rear.width > 26) {
        _text(
          canvas,
          '∞',
          Offset(rear.center.dx, rear.top + rear.height * 0.53),
          rear.height * 0.1,
          Colors.white.withOpacity(0.85),
        );
      }
    }
  }

  void _barrier(Canvas canvas, _Cam cam, _Barrier b) {
    final x = (b.lane - 1) * _laneW;
    final z = b.z;
    if (z < 1.5) return;
    final s = cam.scale(z);

    // Schatten
    canvas.drawOval(
      Rect.fromCenter(
        center: cam.p(x, 0, z + 0.15),
        width: 1.15 * s,
        height: 0.16 * s,
      ),
      Paint()..color = Colors.black.withOpacity(0.3),
    );

    if (b.low) {
      // Beine
      for (final side in [-1.0, 1.0]) {
        canvas.drawLine(
          cam.p(x + side * 0.45, 0, z),
          cam.p(x + side * 0.45, 0.95, z),
          Paint()
            ..color = const Color(0xFF37474F)
            ..strokeWidth = max(1.5, 0.06 * s),
        );
      }
      // Schild
      final top = cam.p(x - 0.55, 0.96, z);
      final bottom = cam.p(x + 0.55, 0.5, z);
      final rect = Rect.fromLTRB(top.dx, top.dy, bottom.dx, bottom.dy);
      if (rect.width > 2 && rect.height > 2) {
        final rr = RRect.fromRectAndRadius(
          rect,
          Radius.circular(rect.height * 0.12),
        );
        canvas.save();
        canvas.clipRRect(rr);
        canvas.drawRect(rect, Paint()..color = const Color(0xFFF5F5F5));
        final stripe = max(3.0, rect.height * 0.28);
        var sx = rect.left - rect.height;
        while (sx < rect.right + rect.height) {
          final path = Path()
            ..moveTo(sx, rect.bottom)
            ..lineTo(sx + rect.height, rect.top)
            ..lineTo(sx + rect.height + stripe * 0.6, rect.top)
            ..lineTo(sx + stripe * 0.6, rect.bottom)
            ..close();
          canvas.drawPath(path, Paint()..color = const Color(0xFFE53935));
          sx += stripe;
        }
        canvas.restore();
        canvas.drawRRect(
          rr,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = max(1.0, rect.height * 0.05)
            ..color = Colors.black.withOpacity(0.35),
        );
        // Warnleuchten
        for (final f in [0.12, 0.88]) {
          final p = Offset(rect.left + rect.width * f, rect.top);
          canvas.drawCircle(
            p,
            max(1.5, rect.height * 0.12),
            Paint()..color = const Color(0xFFFFC107),
          );
        }
      }
    } else {
      // Seitliche Pfosten
      for (final side in [-1.0, 1.0]) {
        canvas.drawLine(
          cam.p(x + side * 0.58, 0, z),
          cam.p(x + side * 0.58, 2.15, z),
          Paint()
            ..color = const Color(0xFF546E7A)
            ..strokeWidth = max(2.0, 0.095 * s),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: cam.p(x + side * 0.58, 0.035, z),
              width: max(3.0, 0.22 * s),
              height: max(2.0, 0.07 * s),
            ),
            const Radius.circular(1.5),
          ),
          Paint()..color = const Color(0xFF37474F),
        );
      }
      // Querbalken mit Gefahrenstreifen
      final top = cam.p(x - 0.62, 2.1, z);
      final bottom = cam.p(x + 0.62, 1.15, z);
      final rect = Rect.fromLTRB(top.dx, top.dy, bottom.dx, bottom.dy);
      if (rect.width > 2 && rect.height > 2) {
        final rr = RRect.fromRectAndRadius(
          rect,
          Radius.circular(rect.height * 0.1),
        );
        canvas.save();
        canvas.clipRRect(rr);
        canvas.drawRect(rect, Paint()..color = const Color(0xFF212121));
        final stripe = max(4.0, rect.height * 0.4);
        var sx = rect.left - rect.height;
        while (sx < rect.right + rect.height) {
          final path = Path()
            ..moveTo(sx, rect.bottom)
            ..lineTo(sx + rect.height, rect.top)
            ..lineTo(sx + rect.height + stripe * 0.55, rect.top)
            ..lineTo(sx + stripe * 0.55, rect.bottom)
            ..close();
          canvas.drawPath(path, Paint()..color = const Color(0xFFFFC107));
          sx += stripe;
        }
        canvas.restore();
        _text(
          canvas,
          'ROLLEN',
          rect.center,
          rect.height * 0.4,
          Colors.white,
          letterSpacing: 1,
        );
        // Blinkleuchten
        for (final f in [0.08, 0.92]) {
          final p = Offset(rect.left + rect.width * f, rect.top);
          final blink = 0.5 + 0.5 * sin(g.time * 6 + z);
          canvas.drawCircle(
            p,
            max(1.5, rect.height * 0.14),
            Paint()
              ..color =
                  const Color(0xFFFF5252).withOpacity(0.35 + blink * 0.65),
          );
        }
      }
    }
  }

  void _coin(Canvas canvas, _Cam cam, _Coin c) {
    if (c.taken || c.z < 6.2) return;
    final p = cam.p(c.x, c.y, c.z);
    final s = cam.scale(c.z);
    final spin = (sin(g.time * 5.5 + c.z * 0.7)).abs();
    final rx = 0.2 * s * (0.22 + 0.78 * spin);
    final ry = 0.2 * s;
    if (rx < 0.4) return;

    // Glow
    canvas.drawCircle(
      p,
      0.45 * s,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFD54F).withOpacity(0.3),
            const Color(0x00FFD54F),
          ],
        ).createShader(Rect.fromCircle(center: p, radius: 0.45 * s)),
    );

    final rect = Rect.fromCenter(center: p, width: rx * 2, height: ry * 2);
    canvas.drawOval(
      rect,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFFFF59D), Color(0xFFFFC107), Color(0xFFB8860B)],
          stops: [0.0, 0.55, 1.0],
        ).createShader(rect),
    );
    canvas.drawOval(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.0, 0.025 * s)
        ..color = const Color(0xFF8D6E00),
    );
    if (rx > 4) {
      canvas.drawOval(
        Rect.fromCenter(
          center: p.translate(-rx * 0.22, -ry * 0.25),
          width: rx * 0.55,
          height: ry * 0.5,
        ),
        Paint()..color = Colors.white.withOpacity(0.55),
      );
      if (rx > 8) {
        _text(
          canvas,
          '∞',
          p,
          ry * 0.75,
          const Color(0xFF8D5A00),
          weight: FontWeight.w900,
        );
      }
    }
  }

  void _powerUp(Canvas canvas, _Cam cam, _Power pw) {
    if (pw.taken || pw.z < 1.6) return;
    final y = 1.15 + 0.07 * sin(g.time * 3 + pw.z);
    final p = cam.p(pw.x, y, pw.z);
    final s = cam.scale(pw.z);
    final r = 0.48 * s;
    final color = pw.magnet ? const Color(0xFF40C4FF) : const Color(0xFF69F0AE);
    if (r < 1) return;

    canvas.drawCircle(
      p,
      r * 1.9,
      Paint()
        ..shader = RadialGradient(
          colors: [color.withOpacity(0.4), color.withOpacity(0)],
        ).createShader(Rect.fromCircle(center: p, radius: r * 1.9)),
    );
    canvas.drawCircle(
      p,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.white.withOpacity(0.95), color.withOpacity(0.35)],
        ).createShader(Rect.fromCircle(center: p, radius: r)),
    );
    canvas.drawCircle(
      p,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.5, 0.05 * s)
        ..color = color,
    );

    if (pw.magnet) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.12 * s
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF1565C0);
      final arc =
          Rect.fromCircle(center: p.translate(0, -0.06 * s), radius: 0.18 * s);
      canvas.drawArc(arc, pi, pi, false, paint);
      canvas.drawLine(
        p.translate(-0.18 * s, -0.06 * s),
        p.translate(-0.18 * s, 0.16 * s),
        paint,
      );
      canvas.drawLine(
        p.translate(0.18 * s, -0.06 * s),
        p.translate(0.18 * s, 0.16 * s),
        paint,
      );
      final tip = Paint()..color = const Color(0xFFE53935);
      canvas.drawRect(
        Rect.fromCenter(
          center: p.translate(-0.18 * s, 0.17 * s),
          width: 0.12 * s,
          height: 0.09 * s,
        ),
        tip,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: p.translate(0.18 * s, 0.17 * s),
          width: 0.12 * s,
          height: 0.09 * s,
        ),
        tip,
      );
    } else {
      _text(
        canvas,
        '2×',
        p,
        0.42 * s,
        const Color(0xFF1B5E20),
        weight: FontWeight.w900,
      );
    }
  }

  // ── Spieler ───────────────────────────────────────────────────────────────

  void _player(Canvas canvas, _Cam cam) {
    final ground = cam.p(g.laneX, 0, _playerZ);
    final s = cam.scale(_playerZ);
    final feet = ground.translate(0, -g.jumpY * s);
    final k = (1 - g.jumpY / 2.6).clamp(0.45, 1.0);

    // Schatten
    canvas.drawOval(
      Rect.fromCenter(
        center: ground,
        width: 1.0 * s * k,
        height: 0.26 * s * k,
      ),
      Paint()..color = Colors.black.withOpacity(0.32 * k),
    );

    canvas.save();
    canvas.translate(feet.dx, feet.dy);
    canvas.scale(s, s);

    if (g.dead) {
      final t = min(1.0, g.deathT * 2.2);
      canvas.translate(0, -0.8);
      canvas.rotate(t * 1.35);
      canvas.translate(0, 0.8);
    }

    final air = g.jumpY > 0.06;
    final roll = g.rollT > 0;
    final phase = g.runPhase;

    if (roll) {
      final rp = 1 - g.rollT / _rollTime;
      canvas.translate(0, -0.42);
      canvas.rotate(0.28 * sin(rp * pi * 2));
      canvas.translate(0, 0.42);
      _runnerRolling(canvas, phase);
    } else if (air) {
      _runnerNormal(canvas, phase, air: true);
    } else {
      _runnerNormal(canvas, phase, air: false);
    }
    canvas.restore();
  }

  void _runnerNormal(Canvas canvas, double phase, {required bool air}) {
    const skin = Color(0xFFF3C9A2);
    const skinDark = Color(0xFFD9A57C);
    const hoodie = Color(0xFF2F6BE0);
    const hoodieDark = Color(0xFF1E4AA8);
    const hoodieLight = Color(0xFF5A8DF2);
    const pants = Color(0xFF24324F);
    const pantsDark = Color(0xFF18223A);
    const shoe = Color(0xFFF7F7F7);
    const sole = Color(0xFFFF7043);
    const cap = Color(0xFFE53935);
    const capDark = Color(0xFFB71C1C);
    const hair = Color(0xFF3B2314);
    const backpack = Color(0xFFFF9F43);

    if (!air) {
      canvas.translate(0.01 * sin(phase), -0.018 * sin(phase * 2).abs());
    }

    final hipY = air ? -0.98 : -0.9;
    final shoulderY = air ? -1.46 : -1.38;
    final headY = air ? -1.63 : -1.56;

    // Beine
    void leg(double side, double ph) {
      final hip = Offset(side * 0.115, hipY);
      double lift;
      double swing;
      if (air) {
        lift = 0.3 + (side < 0 ? 0.08 : 0.0);
        swing = side < 0 ? 0.03 : -0.02;
      } else {
        final sw = sin(ph);
        lift = max(0.0, cos(ph)) * 0.17;
        swing = sw * 0.05;
      }
      final knee = Offset(
        hip.dx + side * 0.015 + swing,
        hip.dy + 0.45 - lift * 0.55,
      );
      final foot = Offset(
        hip.dx + side * 0.02,
        hip.dy + (air ? 0.62 : 0.88) - lift,
      );
      final paint = Paint()
        ..color = side < 0 ? pantsDark : pants
        ..strokeWidth = 0.115
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(hip, knee, paint);
      canvas.drawLine(knee, foot, paint);
      // Schuh
      final shoeRect = Rect.fromCenter(
        center: foot.translate(0, -0.005),
        width: 0.15,
        height: 0.075,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(shoeRect, const Radius.circular(0.03)),
        Paint()..color = shoe,
      );
      canvas.drawRect(
        Rect.fromLTRB(
          shoeRect.left,
          shoeRect.bottom - 0.016,
          shoeRect.right,
          shoeRect.bottom,
        ),
        Paint()..color = sole,
      );
      canvas.drawLine(
        foot.translate(-0.055, -0.028),
        foot.translate(0.03, -0.028),
        Paint()
          ..color = const Color(0xFFBDBDBD)
          ..strokeWidth = 0.008,
      );
    }

    final leftFirst = sin(phase) >= 0;
    if (leftFirst) {
      leg(-1, phase);
      leg(1, phase + pi);
    } else {
      leg(1, phase);
      leg(-1, phase + pi);
    }

    // Torso (Hoodie)
    final torso = RRect.fromRectAndRadius(
      Rect.fromLTRB(-0.225, shoulderY, 0.225, hipY + 0.06),
      const Radius.circular(0.1),
    );
    canvas.drawRRect(
      torso,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [hoodieDark, hoodie, hoodieLight, hoodie, hoodieDark],
          stops: [0.0, 0.25, 0.55, 0.8, 1.0],
        ).createShader(torso.outerRect),
    );
    // Kapuze
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, shoulderY + 0.02),
        width: 0.36,
        height: 0.14,
      ),
      Paint()..color = hoodieLight,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, shoulderY + 0.035),
        width: 0.28,
        height: 0.09,
      ),
      Paint()..color = hoodieDark,
    );
    // Kordeln
    for (final side in [-1.0, 1.0]) {
      canvas.drawLine(
        Offset(side * 0.06, shoulderY + 0.09),
        Offset(side * 0.075, shoulderY + 0.24),
        Paint()
          ..color = Colors.white.withOpacity(0.85)
          ..strokeWidth = 0.018
          ..strokeCap = StrokeCap.round,
      );
    }

    // Rucksack
    final bp = RRect.fromRectAndRadius(
      Rect.fromLTRB(-0.16, shoulderY + 0.12, 0.16, hipY - 0.06),
      const Radius.circular(0.07),
    );
    canvas.drawRRect(
      bp,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFB74D), backpack, Color(0xFFE67E22)],
        ).createShader(bp.outerRect),
    );
    canvas.drawRRect(
      bp,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.015
        ..color = const Color(0xFFB85C00),
    );
    canvas.drawLine(
      Offset(-0.14, hipY - 0.28),
      Offset(0.14, hipY - 0.28),
      Paint()
        ..color = const Color(0xFFB85C00)
        ..strokeWidth = 0.018,
    );
    // Rucksack-Träger
    for (final side in [-1.0, 1.0]) {
      canvas.drawLine(
        Offset(side * 0.17, shoulderY + 0.04),
        Offset(side * 0.14, hipY - 0.02),
        Paint()
          ..color = const Color(0xFFE67E22)
          ..strokeWidth = 0.045,
      );
    }

    // Arme
    void arm(double side, double ph) {
      final shoulder = Offset(side * 0.215, shoulderY + 0.06);
      Offset elbow;
      Offset hand;
      if (air) {
        elbow = shoulder.translate(side * 0.1, 0.02);
        hand = elbow.translate(side * 0.07, -0.12);
      } else {
        final sw = sin(ph);
        elbow = shoulder.translate(side * 0.045, 0.2);
        hand = elbow.translate(side * 0.02, 0.16 - sw * 0.09);
      }
      canvas.drawLine(
        shoulder,
        elbow,
        Paint()
          ..color = side < 0 ? hoodieDark : hoodie
          ..strokeWidth = 0.085
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        elbow,
        hand,
        Paint()
          ..color = side < 0 ? skinDark : skin
          ..strokeWidth = 0.065
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(hand, 0.035, Paint()..color = skinDark);
    }

    arm(-1, phase + pi);
    arm(1, phase);

    // Hals
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(0, headY + 0.15),
        width: 0.09,
        height: 0.08,
      ),
      Paint()..color = skinDark,
    );

    // Kopf (von hinten)
    canvas.drawCircle(Offset(0, headY), 0.155, Paint()..color = skin);
    // Haare im Nacken (unter der Kappe)
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, headY + 0.07),
        width: 0.28,
        height: 0.15,
      ),
      Paint()..color = hair,
    );
    // Ohren
    for (final side in [-1.0, 1.0]) {
      canvas.drawCircle(
        Offset(side * 0.15, headY + 0.03),
        0.032,
        Paint()..color = skin,
      );
    }

    // Kappe (verkehrt herum)
    final capRect = Rect.fromLTRB(-0.17, headY - 0.22, 0.17, headY + 0.02);
    final dome = Path()
      ..moveTo(-0.17, headY + 0.02)
      ..arcTo(capRect, pi, pi, false)
      ..close();
    canvas.drawPath(
      dome,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [cap, capDark],
        ).createShader(capRect),
    );
    // Schirm nach hinten (unten sichtbar)
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, headY + 0.032),
        width: 0.23,
        height: 0.042,
      ),
      Paint()..color = capDark,
    );
    // Naht + Knopf
    canvas.drawArc(
      Rect.fromLTRB(-0.1, headY - 0.16, 0.1, headY - 0.01),
      0,
      pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.008
        ..color = Colors.black.withOpacity(0.25),
    );
    canvas.drawCircle(
      Offset(0, headY - 0.185),
      0.018,
      Paint()..color = const Color(0xFFEF5350),
    );
  }

  void _runnerRolling(Canvas canvas, double phase) {
    // Kompakte Rolle mit Schwungbögen
    const hoodie = Color(0xFF2F6BE0);
    const hoodieDark = Color(0xFF1E4AA8);
    const pants = Color(0xFF24324F);
    const skin = Color(0xFFF3C9A2);
    const cap = Color(0xFFE53935);
    const shoe = Color(0xFFF7F7F7);

    final arcPaint = Paint()
      ..color = Colors.white.withOpacity(0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.022
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: const Offset(0, -0.5), radius: 0.4 + i * 0.055),
        phase * 1.4 + i * 1.1,
        0.9,
        false,
        arcPaint,
      );
    }
    // Staub
    for (final side in [-1.0, 1.0]) {
      canvas.drawCircle(
        Offset(side * 0.28, -0.05),
        0.07,
        Paint()..color = Colors.white.withOpacity(0.18),
      );
    }

    // Beine angezogen + Schuhe
    for (final side in [-1.0, 1.0]) {
      canvas.drawLine(
        Offset(side * 0.1, -0.38),
        Offset(side * 0.19, -0.16),
        Paint()
          ..color = pants
          ..strokeWidth = 0.12
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(side * 0.21, -0.13),
            width: 0.13,
            height: 0.06,
          ),
          const Radius.circular(0.025),
        ),
        Paint()..color = shoe,
      );
    }

    // Körper
    final body = RRect.fromRectAndRadius(
      Rect.fromLTRB(-0.23, -0.78, 0.23, -0.3),
      const Radius.circular(0.2),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [hoodie, hoodieDark],
        ).createShader(body.outerRect),
    );

    // Kopf + Kappe
    canvas.drawCircle(const Offset(0, -0.86), 0.13, Paint()..color = skin);
    canvas.drawCircle(
      const Offset(0, -0.865),
      0.128,
      Paint()..color = const Color(0xFF3B2314),
    );
    final capRect = Rect.fromLTRB(-0.135, -1.02, 0.135, -0.8);
    canvas.drawArc(capRect, pi, pi, true, Paint()..color = cap);
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(0, -0.805),
        width: 0.18,
        height: 0.03,
      ),
      Paint()..color = const Color(0xFFB71C1C),
    );

    // Arme um die Knie
    for (final side in [-1.0, 1.0]) {
      canvas.drawLine(
        Offset(side * 0.2, -0.72),
        Offset(side * 0.24, -0.36),
        Paint()
          ..color = hoodie
          ..strokeWidth = 0.085
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        Offset(side * 0.24, -0.34),
        0.038,
        Paint()..color = skin,
      );
    }
  }

  // ── Effekte ───────────────────────────────────────────────────────────────

  void _speedFx(Canvas canvas, _Cam cam) {
    final w = cam.size.width;
    final h = cam.size.height;
    final k = ((g.speed - 10) / 20).clamp(0.0, 1.0);
    if (k <= 0.01) return;
    for (var i = 0; i < 14; i++) {
      final side = i.isEven ? 1.0 : -1.0;
      final y = (h * (0.15 + _hash(i, 21) * 0.75) +
              g.time * 60 * (0.5 + _hash(i, 5))) %
          h;
      final len = 40 + _hash(i, 9) * 110 * k;
      final x =
          side < 0 ? _hash(i, 13) * w * 0.12 : w - _hash(i, 13) * w * 0.12;
      canvas.drawLine(
        Offset(x, y),
        Offset(x + side * len * 0.25, y + len),
        Paint()
          ..color = Colors.white.withOpacity(0.05 + 0.07 * k)
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _vignette(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          radius: 0.85,
          colors: [Colors.transparent, Colors.black.withOpacity(0.32)],
          stops: const [0.55, 1.0],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _SubwayPainter old) => false;
}

class _DrawItem {
  final double z;
  final void Function() draw;
  _DrawItem(this.z, this.draw);
}

// ─────────────────────────────────────────────────────────────────────────────
// Zeichen-Helfer
// ─────────────────────────────────────────────────────────────────────────────

Path _quad(Offset a, Offset b, Offset c, Offset d) {
  return Path()
    ..moveTo(a.dx, a.dy)
    ..lineTo(b.dx, b.dy)
    ..lineTo(c.dx, c.dy)
    ..lineTo(d.dx, d.dy)
    ..close();
}

double _hash(int a, int b) {
  final x = sin(a * 127.1 + b * 311.7) * 43758.5453;
  return x - x.floor();
}

void _text(
  Canvas canvas,
  String text,
  Offset center,
  double size,
  Color color, {
  FontWeight weight = FontWeight.w900,
  double letterSpacing = 0,
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontSize: size,
        color: color,
        fontWeight: weight,
        letterSpacing: letterSpacing,
        height: 1,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
}
