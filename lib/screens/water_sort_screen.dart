import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/autumn_background.dart';

/// Infinity Water – Water-Sort-Puzzle
///
/// Reagenzgläser mit je 4 Farbschichten. Antippen zum Aufnehmen, zweites
/// Glas zum Umfüllen. Mit Gießstrahl-Animation, Undo, Neustart und +1 Glas.
class WaterSortScreen extends StatefulWidget {
  const WaterSortScreen({super.key});

  @override
  State<WaterSortScreen> createState() => _WaterSortScreenState();
}

const int _cap = 4;

const List<Color> _water = [
  Color(0xFFE53935),
  Color(0xFF1E88E5),
  Color(0xFF43A047),
  Color(0xFFFDD835),
  Color(0xFF8E24AA),
  Color(0xFFFB8C00),
  Color(0xFF00ACC1),
  Color(0xFFEC407A),
  Color(0xFF7CB342),
];

class _Pour {
  final int from;
  final int to;
  final int color;
  final int amount;
  _Pour(this.from, this.to, this.color, this.amount);
}

class _WaterSortScreenState extends State<WaterSortScreen>
    with TickerProviderStateMixin {
  final Random _rng = Random();
  int level = 1;
  List<List<int>> tubes = [];
  List<List<int>> _initial = [];
  final List<List<List<int>>> _history = [];
  int? selected;
  int moves = 0;
  int bestLevel = 1;
  int extraTubes = 1;
  _Pour? _pour;

  late final AnimationController _pourCtrl;
  late final AnimationController _winCtrl;

  @override
  void initState() {
    super.initState();
    _pourCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed) _commitPour();
      });
    _winCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _loadBest();
    _generate();
  }

  Future<void> _loadBest() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => bestLevel = p.getInt('water_best') ?? 1);
  }

  @override
  void dispose() {
    _pourCtrl.dispose();
    _winCtrl.dispose();
    super.dispose();
  }

  // ── Level-Erzeugung ──────────────────────────────────────────────────────

  int get _colors => min(7, 4 + (level - 1) ~/ 2);

  void _generate() {
    for (var attempt = 0; attempt < 30; attempt++) {
      final t = _randomLayout(_colors);
      if (t != null && _isSolvable(t)) {
        tubes = t;
        _initial = _copy(t);
        _resetRound();
        return;
      }
    }
    // Fallback (immer lösbar): gestapelte Mischung
    final n = _colors;
    final t = <List<int>>[];
    for (var i = 0; i < n; i++) {
      t.add([for (var k = 0; k < 4; k++) (i + k) % n]);
    }
    t.add([]);
    t.add([]);
    tubes = t;
    _initial = _copy(t);
    _resetRound();
  }

  void _resetRound() {
    selected = null;
    moves = 0;
    extraTubes = 1;
    _pour = null;
    _history.clear();
    _pourCtrl.reset();
    _winCtrl.reset();
  }

  List<List<int>>? _randomLayout(int colors) {
    final balls = <int>[];
    for (var c = 0; c < colors; c++) {
      balls.addAll([c, c, c, c]);
    }
    balls.shuffle(_rng);
    final t = <List<int>>[];
    for (var i = 0; i < colors; i++) {
      final tube = balls.sublist(i * 4, i * 4 + 4);
      if (tube.toSet().length == 1) return null; // schon fertig
      t.add(tube);
    }
    t.add([]);
    t.add([]);
    return t;
  }

  List<List<int>> _copy(List<List<int>> src) =>
      src.map((t) => List<int>.from(t)).toList();

  bool _isSolvable(List<List<int>> start) {
    final seen = <String>{};
    var nodes = 0;

    bool solved(List<List<int>> s) => s.every(
          (t) => t.isEmpty || (t.length == _cap && t.toSet().length == 1),
        );

    String key(List<List<int>> s) {
      final parts = s.map((t) => t.join(',')).toList()..sort();
      return parts.join('|');
    }

    bool dfs(List<List<int>> s, int depth) {
      if (solved(s)) return true;
      if (++nodes > 60000 || depth > 220) return false;
      if (!seen.add(key(s))) return false;
      for (var i = 0; i < s.length; i++) {
        if (s[i].isEmpty) continue;
        final color = s[i].last;
        var run = 0;
        for (var k = s[i].length - 1; k >= 0 && s[i][k] == color; k--) {
          run++;
        }
        for (var j = 0; j < s.length; j++) {
          if (i == j || s[j].length >= _cap) continue;
          if (s[j].isNotEmpty && s[j].last != color) continue;
          // sinnloses Umfüllen in ein leeres Glas vermeiden
          if (s[j].isEmpty && s[i].toSet().length == 1) continue;
          final ns = _copy(s);
          var moved = 0;
          while (moved < run && ns[j].length < _cap) {
            ns[j].add(ns[i].removeLast());
            moved++;
          }
          if (dfs(ns, depth + 1)) return true;
        }
      }
      return false;
    }

    return dfs(_copy(start), 0);
  }

  // ── Spielzug ─────────────────────────────────────────────────────────────

  void _tapTube(int index) {
    if (_pour != null) return;
    if (selected == null) {
      if (tubes[index].isNotEmpty) {
        setState(() => selected = index);
        HapticFeedback.selectionClick();
      }
      return;
    }
    if (selected == index) {
      setState(() => selected = null);
      return;
    }
    final from = selected!;
    final src = tubes[from];
    final dst = tubes[index];
    if (src.isEmpty || dst.length >= _cap) {
      setState(() => selected = index);
      return;
    }
    final color = src.last;
    if (dst.isNotEmpty && dst.last != color) {
      setState(() => selected = index);
      HapticFeedback.lightImpact();
      return;
    }
    var run = 0;
    for (var k = src.length - 1; k >= 0 && src[k] == color; k--) {
      run++;
    }
    final amount = min(run, _cap - dst.length);
    if (amount <= 0) return;
    _history.add(_copy(tubes));
    if (_history.length > 30) _history.removeAt(0);
    setState(() {
      _pour = _Pour(from, index, color, amount);
      selected = null;
      moves++;
    });
    HapticFeedback.mediumImpact();
    _pourCtrl.forward(from: 0);
  }

  void _commitPour() {
    final p = _pour;
    if (p == null) return;
    for (var k = 0; k < p.amount; k++) {
      tubes[p.from].removeLast();
      tubes[p.to].add(p.color);
    }
    setState(() => _pour = null);
    if (_isWon()) _win();
  }

  bool _isWon() => tubes.every(
        (t) => t.isEmpty || (t.length == _cap && t.toSet().length == 1),
      );

  Future<void> _win() async {
    HapticFeedback.heavyImpact();
    if (level + 1 > bestLevel) {
      bestLevel = level + 1;
      final p = await SharedPreferences.getInstance();
      await p.setInt('water_best', bestLevel);
    }
    if (!mounted) return;
    _winCtrl.forward(from: 0);
  }

  void _nextLevel() {
    setState(() {
      level++;
      _generate();
    });
  }

  void _restart() {
    setState(() {
      tubes = _copy(_initial);
      _resetRound();
    });
  }

  void _undo() {
    if (_history.isEmpty || _pour != null) return;
    setState(() {
      tubes = _history.removeLast();
      selected = null;
    });
    HapticFeedback.selectionClick();
  }

  void _addTube() {
    if (extraTubes <= 0 || _pour != null) return;
    setState(() {
      extraTubes--;
      tubes.add([]);
      _history.add(_copy(tubes));
    });
    HapticFeedback.mediumImpact();
  }

  // ── UI ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF071018),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0A2233), Color(0xFF071018), Color(0xFF0D2A3A)],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              const Positioned.fill(
                child: AutumnBackground(intensity: 0.35),
              ),
              Column(
                children: [
                  _topBar(),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 620),
                        child: _board(),
                      ),
                    ),
                  ),
                  _bottomBar(),
                ],
              ),
              if (_isWon()) _winOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 0),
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
                'INFINITY WATER',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
              Text(
                'Water Sort',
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withOpacity(0.12)),
            ),
            child: Column(
              children: [
                Text(
                  'LEVEL $level',
                  style: const TextStyle(
                    color: Color(0xFF4DD0E1),
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
                Text(
                  '$moves ZÜGE',
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _board() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final n = tubes.length;
        final perRow = (n / 2).ceil();
        final tubeW = min(
          140.0,
          (constraints.maxWidth - 40 - (perRow - 1) * 18) / perRow,
        );
        final tubeH = tubeW * 2.55;
        final rows = (n / perRow).ceil();
        final totalW = perRow * tubeW + (perRow - 1) * 18;
        final totalH = rows * tubeH + (rows - 1) * 26;
        final startX = (constraints.maxWidth - totalW) / 2;
        final startY = max(8.0, (constraints.maxHeight - totalH) / 2);

        final rects = <Rect>[
          for (var i = 0; i < n; i++)
            Rect.fromLTWH(
              startX + (i % perRow) * (tubeW + 18),
              startY + (i ~/ perRow) * (tubeH + 26),
              tubeW,
              tubeH,
            ),
        ];

        return AnimatedBuilder(
          animation: _pourCtrl,
          builder: (context, _) {
            final p = _pour;
            final t = _pourCtrl.value;
            return Stack(
              children: [
                for (var i = 0; i < n; i++)
                  Positioned.fromRect(
                    rect: rects[i],
                    child: AnimatedSlide(
                      offset: Offset(0, selected == i ? -0.06 : 0),
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOut,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _tapTube(i),
                        child: CustomPaint(
                          painter: _TubePainter(
                            colors: _visualColors(i),
                            topFraction: _topFraction(i),
                            topColor: _topColor(i),
                            selected: selected == i,
                            complete: tubes[i].length == _cap &&
                                tubes[i].toSet().length == 1,
                            glow:
                                p != null && (p.from == i || p.to == i) ? 1 : 0,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (p != null)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _StreamPainter(
                          from: rects[p.from],
                          to: rects[p.to],
                          color: _water[p.color % _water.length],
                          t: t,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  List<int> _visualColors(int index) {
    final p = _pour;
    if (p == null) return tubes[index];
    if (index == p.from) {
      return tubes[index].sublist(0, max(0, tubes[index].length - p.amount));
    }
    return tubes[index];
  }

  double _topFraction(int index) {
    final p = _pour;
    if (p == null) return 0;
    if (index == p.from) return 1 - _pourCtrl.value;
    if (index == p.to) return _pourCtrl.value;
    return 0;
  }

  Color? _topColor(int index) {
    final p = _pour;
    if (p == null) return null;
    if (index == p.from || index == p.to) {
      return _water[p.color % _water.length];
    }
    return null;
  }

  Widget _bottomBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      child: Column(
        children: [
          Text(
            selected == null
                ? 'Glas antippen und umfüllen'
                : 'Zielglas antippen',
            style: const TextStyle(
              color: Colors.white38,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _toolButton(
                icon: Icons.undo_rounded,
                label: 'Undo',
                onTap: _history.isEmpty ? null : _undo,
              ),
              const SizedBox(width: 10),
              _toolButton(
                icon: Icons.refresh_rounded,
                label: 'Neu',
                onTap: _restart,
              ),
              const SizedBox(width: 10),
              _toolButton(
                icon: Icons.add_circle_outline_rounded,
                label: '+ Glas',
                onTap: extraTubes > 0 ? _addTube : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _toolButton({
    required IconData icon,
    required String label,
    VoidCallback? onTap,
  }) {
    final enabled = onTap != null;
    return Material(
      color: Colors.white.withOpacity(enabled ? 0.07 : 0.03),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: enabled ? Colors.white70 : Colors.white24,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: enabled ? Colors.white70 : Colors.white24,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _winOverlay() {
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: false,
        child: Container(
          color: Colors.black.withOpacity(0.55),
          child: Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.85, end: 1),
              duration: const Duration(milliseconds: 500),
              curve: Curves.elasticOut,
              builder: (context, s, child) =>
                  Transform.scale(scale: s, child: child),
              child: Container(
                width: 310,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF12354A), Color(0xFF071018)],
                  ),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: const Color(0xFF4DD0E1)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.water_drop_rounded,
                      color: Color(0xFF4DD0E1),
                      size: 44,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'LEVEL $level GESCHAFFT',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$moves Züge',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: _nextLevel,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF4DD0E1),
                          foregroundColor: const Color(0xFF062A33),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon: const Icon(Icons.arrow_forward_rounded),
                        label: const Text(
                          'WEITER',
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
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Gläser zeichnen
// ─────────────────────────────────────────────────────────────────────────────

class _TubePainter extends CustomPainter {
  final List<int> colors;
  final double topFraction;
  final Color? topColor;
  final bool selected;
  final bool complete;
  final double glow;

  _TubePainter({
    required this.colors,
    required this.topFraction,
    this.topColor,
    required this.selected,
    required this.complete,
    required this.glow,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final inset = w * 0.12;
    final left = inset;
    final right = w - inset;
    final top = h * 0.04;
    final bottom = h * 0.96;
    final r = (right - left) / 2;

    final path = Path()
      ..moveTo(left, top)
      ..lineTo(left, bottom - r)
      ..quadraticBezierTo(left, bottom, left + r, bottom)
      ..lineTo(right - r, bottom)
      ..quadraticBezierTo(right, bottom, right, bottom - r)
      ..lineTo(right, top)
      ..close();

    if (selected || complete) {
      canvas.drawPath(
        path,
        Paint()
          ..color =
              (complete ? const Color(0xFFFFD54F) : const Color(0xFF4DD0E1))
                  .withOpacity(0.25)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
    }

    // Glas
    canvas.drawPath(path, Paint()..color = Colors.white.withOpacity(0.05));

    // Flüssigkeit
    final liquidTop = top + h * 0.06;
    final liquidBottom = bottom - h * 0.02;
    final usable = liquidBottom - liquidTop;
    final segH = usable / _cap;
    canvas.save();
    canvas.clipPath(path);

    void segment(double fromY, double toY, Color color,
        {bool surface = false}) {
      if (toY - fromY < 0.5) return;
      final rect = Rect.fromLTRB(left, fromY, right, toY);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              Color.lerp(color, Colors.black, 0.18)!,
              Color.lerp(color, Colors.white, 0.18)!,
              color,
            ],
          ).createShader(rect),
      );
      if (surface) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(rect.center.dx, fromY),
            width: rect.width * 0.92,
            height: segH * 0.14,
          ),
          Paint()..color = Color.lerp(color, Colors.white, 0.35)!,
        );
      }
      // Bläschen
      for (var b = 0; b < 3; b++) {
        final bx = left + (right - left) * (0.25 + 0.25 * b);
        final by = toY - segH * (0.25 + 0.2 * b);
        if (by > fromY + 2 && by < toY - 2) {
          canvas.drawCircle(
            Offset(bx, by),
            max(0.8, segH * 0.045),
            Paint()..color = Colors.white.withOpacity(0.18),
          );
        }
      }
    }

    final full = colors.length;
    for (var i = 0; i < full; i++) {
      final bottomY = liquidBottom - i * segH;
      final topY = bottomY - segH;
      final isTop = i == full - 1 && topFraction <= 0.01;
      segment(
        topY,
        bottomY,
        _water[colors[i] % _water.length],
        surface: isTop,
      );
    }
    if (topFraction > 0.01) {
      final bottomY = liquidBottom - full * segH;
      final topY = bottomY - segH * topFraction.clamp(0.0, 1.0);
      segment(
        topY,
        bottomY,
        topColor ?? _water[colors.isEmpty ? 0 : colors.last % _water.length],
        surface: true,
      );
    }
    canvas.restore();

    // Glasrand + Glanz
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withOpacity(0.4),
    );
    canvas.drawLine(
      Offset(left + (right - left) * 0.18, top + h * 0.08),
      Offset(left + (right - left) * 0.18, bottom - r * 0.9),
      Paint()
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withOpacity(0.25),
    );
    // Öffnung
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w / 2, top),
        width: right - left,
        height: h * 0.022,
      ),
      Paint()..color = const Color(0xFF0B1A22).withOpacity(0.8),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w / 2, top),
        width: right - left,
        height: h * 0.022,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withOpacity(0.45),
    );
  }

  @override
  bool shouldRepaint(covariant _TubePainter old) => true;
}

class _StreamPainter extends CustomPainter {
  final Rect from;
  final Rect to;
  final Color color;
  final double t;

  _StreamPainter({
    required this.from,
    required this.to,
    required this.color,
    required this.t,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0.05 || t >= 0.98) return;
    final start = Offset(from.center.dx, from.top + from.height * 0.06);
    final end = Offset(to.center.dx, to.top + to.height * 0.06);
    final lift = min(from.top, to.top) - 18;
    final control = Offset((start.dx + end.dx) / 2, lift);
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);
    final alpha = sin(t * pi).clamp(0.0, 1.0);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(3.0, from.width * 0.12)
        ..strokeCap = StrokeCap.round
        ..color = color.withOpacity(0.9 * alpha),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.0, from.width * 0.04)
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withOpacity(0.5 * alpha),
    );
    // Spritzer am Ziel
    for (var i = 0; i < 5; i++) {
      final a = i * 1.3;
      final rr = from.width * 0.16 * (0.4 + 0.6 * sin(t * pi));
      canvas.drawCircle(
        end.translate(cos(a) * rr, -sin(a).abs() * rr * 0.8),
        max(1.0, from.width * 0.018),
        Paint()..color = color.withOpacity(0.7 * alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StreamPainter old) => true;
}
