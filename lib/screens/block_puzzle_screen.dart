import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/autumn_background.dart';
import '../widgets/liquid_glass.dart';

/// Infinity Block – Puzzle im Block-Blast-Stil
///
/// 8×8-Raster, drei Formen in der Ablage, Drag & Drop mit Geister-Vorschau.
/// Volle Reihen/Spalten platzen mit Animation, Combos geben Bonuspunkte.
class BlockPuzzleScreen extends StatefulWidget {
  const BlockPuzzleScreen({super.key});

  @override
  State<BlockPuzzleScreen> createState() => _BlockPuzzleScreenState();
}

const int _n = 8;

const List<Color> _palette = [
  Color(0xFF4FC3F7),
  Color(0xFF66BB6A),
  Color(0xFFFFA726),
  Color(0xFFEF5350),
  Color(0xFFAB47BC),
  Color(0xFFFFD54F),
  Color(0xFFEC407A),
  Color(0xFF26C6DA),
];

class _Piece {
  final List<Point<int>> cells;
  final Color color;
  _Piece(this.cells, this.color);

  int get w => cells.map((p) => p.x).reduce(max) + 1;
  int get h => cells.map((p) => p.y).reduce(max) + 1;
}

class _BlockPuzzleScreenState extends State<BlockPuzzleScreen>
    with SingleTickerProviderStateMixin {
  final Random _rng = Random();
  final List<List<Color?>> _board =
      List.generate(_n, (_) => List<Color?>.filled(_n, null));
  final List<_Piece?> _tray = [null, null, null];
  final GlobalKey _boardKey = GlobalKey();
  final GlobalKey _stackKey = GlobalKey();

  int _score = 0;
  int _best = 0;
  int _combo = 0;
  bool _over = false;

  int? _dragIndex;
  Offset _dragPos = Offset.zero;
  List<Point<int>> _ghost = [];
  bool _ghostValid = false;
  Color _ghostColor = Colors.white;
  double _cell = 44;
  Offset _boardOrigin = Offset.zero;
  Offset _stackOrigin = Offset.zero;

  late final AnimationController _clearAnim;
  List<int> _clearRows = [];
  List<int> _clearCols = [];
  String _banner = '';
  int _bannerKey = 0;

  @override
  void initState() {
    super.initState();
    _clearAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed) _finishClear();
      });
    _loadBest();
    _refill();
  }

  Future<void> _loadBest() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _best = p.getInt('block_best') ?? 0);
  }

  Future<void> _saveBest() async {
    if (_score <= _best) return;
    _best = _score;
    final p = await SharedPreferences.getInstance();
    await p.setInt('block_best', _best);
  }

  void _refill() {
    for (var i = 0; i < 3; i++) {
      _tray[i] = _randomPiece();
    }
    // Mindestens eine Form soll passen.
    for (var attempt = 0; attempt < 8; attempt++) {
      if (_tray.any((p) => p != null && _canPlaceAnywhere(p))) return;
      for (var i = 0; i < 3; i++) {
        _tray[i] = _randomPiece();
      }
    }
  }

  _Piece _randomPiece() {
    final raw = _templates[_rng.nextInt(_templates.length)];
    final cells = raw.map((c) => Point(c[0], c[1])).toList();
    return _Piece(cells, _palette[_rng.nextInt(_palette.length)]);
  }

  bool _canPlace(_Piece p, int row, int col) {
    for (final c in p.cells) {
      final r = row + c.y;
      final k = col + c.x;
      if (r < 0 || r >= _n || k < 0 || k >= _n) return false;
      if (_board[r][k] != null) return false;
    }
    return true;
  }

  bool _canPlaceAnywhere(_Piece p) {
    for (var r = 0; r < _n; r++) {
      for (var c = 0; c < _n; c++) {
        if (_canPlace(p, r, c)) return true;
      }
    }
    return false;
  }

  void _startDrag(int index, Offset global) {
    if (_over || _clearAnim.isAnimating) return;
    final p = _tray[index];
    if (p == null) return;
    final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    _boardOrigin = box.localToGlobal(Offset.zero);
    final stackBox = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (stackBox != null) {
      _stackOrigin = stackBox.localToGlobal(Offset.zero);
    }
    HapticFeedback.selectionClick();
    setState(() {
      _dragIndex = index;
      _dragPos = global - Offset(p.w * _cell / 2, p.h * _cell / 2);
      _ghostColor = p.color;
      _updateGhost(p, _dragPos);
    });
  }

  void _moveDrag(Offset delta) {
    final index = _dragIndex;
    if (index == null) return;
    final p = _tray[index];
    if (p == null) return;
    setState(() {
      _dragPos += delta;
      _updateGhost(p, _dragPos);
    });
  }

  void _updateGhost(_Piece p, Offset topLeft) {
    final local = topLeft - _boardOrigin;
    final col = (local.dx / _cell).round();
    final row = (local.dy / _cell).round();
    final cells = p.cells.map((c) => Point(row + c.y, col + c.x)).toList();
    var valid = true;
    for (final c in cells) {
      if (c.x < 0 || c.x >= _n || c.y < 0 || c.y >= _n) {
        valid = false;
        break;
      }
      if (_board[c.y][c.x] != null) {
        valid = false;
        break;
      }
    }
    _ghost = cells;
    _ghostValid = valid;
  }

  void _endDrag() {
    final index = _dragIndex;
    if (index == null) return;
    final p = _tray[index];
    if (p != null && _ghostValid && _ghost.length == p.cells.length) {
      final anchor = _ghost.first;
      final row = anchor.y - p.cells.first.y;
      final col = anchor.x - p.cells.first.x;
      for (final c in p.cells) {
        _board[row + c.y][col + c.x] = p.color;
      }
      _tray[index] = null;
      _score += p.cells.length * 10;
      HapticFeedback.mediumImpact();
      _checkLines();
    }
    setState(() {
      _dragIndex = null;
      _ghost = [];
      _ghostValid = false;
    });
  }

  void _checkLines() {
    final rows = <int>[];
    final cols = <int>[];
    for (var r = 0; r < _n; r++) {
      if (_board[r].every((c) => c != null)) rows.add(r);
    }
    for (var c = 0; c < _n; c++) {
      if (_board.every((row) => row[c] != null)) cols.add(c);
    }
    if (rows.isEmpty && cols.isEmpty) {
      _combo = 0;
      _afterMove();
      return;
    }
    _combo++;
    _clearRows = rows;
    _clearCols = cols;
    final lines = rows.length + cols.length;
    final gained = lines * 100 * _combo;
    _score += gained;
    _banner = lines > 1 ? '${lines}× COMBO! +$gained' : '+$gained';
    _bannerKey++;
    HapticFeedback.heavyImpact();
    _clearAnim.forward(from: 0);
  }

  void _finishClear() {
    for (final r in _clearRows) {
      for (var c = 0; c < _n; c++) {
        _board[r][c] = null;
      }
    }
    for (final c in _clearCols) {
      for (var r = 0; r < _n; r++) {
        _board[r][c] = null;
      }
    }
    _clearRows = [];
    _clearCols = [];
    _afterMove();
  }

  void _afterMove() {
    if (_tray.every((p) => p == null)) {
      _refill();
    }
    final anyMove = _tray.any((p) => p != null && _canPlaceAnywhere(p));
    if (!anyMove) {
      _over = true;
      _saveBest();
    }
    setState(() {});
  }

  void _restart() {
    setState(() {
      for (var r = 0; r < _n; r++) {
        for (var c = 0; c < _n; c++) {
          _board[r][c] = null;
        }
      }
      _score = 0;
      _combo = 0;
      _over = false;
      _clearRows = [];
      _clearCols = [];
      _banner = '';
      _dragIndex = null;
      _ghost = [];
      _refill();
    });
  }

  @override
  void dispose() {
    _clearAnim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF070B16),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0E1730), Color(0xFF070B16), Color(0xFF101A33)],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: AutumnBackground(intensity: 0.45, glow: false),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final boardSize = max(
                        220.0,
                        min(
                          min(constraints.maxWidth - 32, 440.0),
                          constraints.maxHeight - 330,
                        ),
                      );
                      _cell = boardSize / _n;
                      return Stack(
                        key: _stackKey,
                        clipBehavior: Clip.none,
                        children: [
                          Column(
                            children: [
                              _topBar(),
                              Expanded(
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        key: _boardKey,
                                        width: boardSize,
                                        height: boardSize,
                                        child: AnimatedBuilder(
                                          animation: _clearAnim,
                                          builder: (context, _) {
                                            return CustomPaint(
                                              painter: _BoardPainter(
                                                board: _board,
                                                ghost: _ghost,
                                                ghostValid: _ghostValid,
                                                ghostColor: _ghostColor,
                                                clearRows: _clearRows,
                                                clearCols: _clearCols,
                                                t: _clearAnim.value,
                                                cell: _cell,
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                      SizedBox(
                                        height: 54,
                                        child: Center(
                                          child: _banner.isEmpty
                                              ? const SizedBox.shrink()
                                              : TweenAnimationBuilder<double>(
                                                  key: ValueKey(_bannerKey),
                                                  tween:
                                                      Tween(begin: 0, end: 1),
                                                  duration: const Duration(
                                                      milliseconds: 900),
                                                  builder: (context, v, _) {
                                                    final opacity = v < 0.7
                                                        ? 1.0
                                                        : (1 - v) / 0.3;
                                                    return Opacity(
                                                      opacity: opacity.clamp(
                                                          0.0, 1.0),
                                                      child: Transform.scale(
                                                        scale: 0.8 +
                                                            0.3 * min(1, v * 3),
                                                        child: Text(
                                                          _banner,
                                                          style:
                                                              const TextStyle(
                                                            color: Color(
                                                                0xFFFFD54F),
                                                            fontSize: 20,
                                                            fontWeight:
                                                                FontWeight.w900,
                                                            letterSpacing: 1,
                                                            shadows: [
                                                              Shadow(
                                                                color: Colors
                                                                    .black54,
                                                                blurRadius: 8,
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                            18, 0, 18, 16),
                                        child: SizedBox(
                                          height: 118,
                                          child: Row(
                                            children: [
                                              for (var i = 0; i < 3; i++)
                                                Expanded(
                                                  child: Padding(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 6),
                                                    child: _traySlot(i),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_dragIndex != null) _floatingPiece(),
                          if (_over) _gameOver(),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 16, 0),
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
                'INFINITY BLOCK',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4,
                ),
              ),
              Text(
                'Block-Puzzle',
                style: TextStyle(
                  color: Colors.white38,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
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
                  fontSize: 28,
                  height: 1,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'BEST $_best',
                style: const TextStyle(
                  color: Color(0xFFFFD54F),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
          IconButton(
            onPressed: _restart,
            icon: const Icon(Icons.refresh_rounded, color: Colors.white54),
          ),
        ],
      ),
    );
  }

  Widget _traySlot(int index) {
    final p = _tray[index];
    return LiquidGlass(
      isDark: true,
      radius: 18,
      padding: EdgeInsets.zero,
      shadow: false,
      tint: const Color(0xFF7C4DFF),
      child: SizedBox(
        height: 118,
        child: p == null
            ? null
            : GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (d) => _startDrag(index, d.globalPosition),
                onPanUpdate: (d) => _moveDrag(d.delta),
                onPanEnd: (_) => _endDrag(),
                onPanCancel: () {
                  setState(() {
                    _dragIndex = null;
                    _ghost = [];
                    _ghostValid = false;
                  });
                },
                child: Opacity(
                  opacity: _dragIndex == index ? 0.25 : 1,
                  child: Center(
                    child: SizedBox(
                      width: p.w * min(22, 72 / max(p.w, p.h)),
                      height: p.h * min(22, 72 / max(p.w, p.h)),
                      child: CustomPaint(
                        painter: _PiecePainter(
                          piece: p,
                          cell: min(22, 72 / max(p.w, p.h)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _floatingPiece() {
    final p = _tray[_dragIndex!];
    if (p == null) return const SizedBox.shrink();
    return Positioned(
      left: _dragPos.dx - _stackOrigin.dx,
      top: _dragPos.dy - _stackOrigin.dy,
      child: IgnorePointer(
        child: Opacity(
          opacity: 0.92,
          child: SizedBox(
            width: p.w * _cell,
            height: p.h * _cell,
            child: CustomPaint(
              painter: _PiecePainter(piece: p, cell: _cell, floating: true),
            ),
          ),
        ),
      ),
    );
  }

  Widget _gameOver() {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withOpacity(0.62),
        child: Center(
          child: SizedBox(
            width: 340,
            child: LiquidGlass(
              isDark: true,
              radius: 28,
              padding: const EdgeInsets.all(24),
              tint: const Color(0xFF7C4DFF),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'KEIN PLATZ MEHR',
                    style: TextStyle(
                      color: Color(0xFFFF5252),
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    '$_score',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 54,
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
                  const SizedBox(height: 10),
                  Text(
                    'BEST $_best',
                    style: const TextStyle(
                      color: Color(0xFFFFD54F),
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: _restart,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF7C4DFF),
                        foregroundColor: Colors.white,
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
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Zeichnen
// ─────────────────────────────────────────────────────────────────────────────

Color _light(Color c) => Color.lerp(c, Colors.white, 0.35)!;
Color _dark(Color c) => Color.lerp(c, Colors.black, 0.32)!;

void _drawBlock(Canvas canvas, Rect rect, Color color, double scale) {
  final r = Rect.fromCenter(
    center: rect.center,
    width: rect.width * scale,
    height: rect.height * scale,
  );
  final rr = RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.22));
  canvas.drawRRect(
    rr,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_light(color), color, _dark(color)],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(r),
  );
  // Glanz
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(
        r.left + r.width * 0.12,
        r.top + r.height * 0.1,
        r.width * 0.76,
        r.height * 0.3,
      ),
      Radius.circular(r.width * 0.12),
    ),
    Paint()..color = Colors.white.withOpacity(0.28),
  );
  // Unterkante
  canvas.drawLine(
    Offset(r.left + r.width * 0.18, r.bottom - r.height * 0.1),
    Offset(r.right - r.width * 0.18, r.bottom - r.height * 0.1),
    Paint()
      ..color = Colors.black.withOpacity(0.18)
      ..strokeWidth = max(1.0, r.height * 0.05),
  );
}

class _BoardPainter extends CustomPainter {
  final List<List<Color?>> board;
  final List<Point<int>> ghost;
  final bool ghostValid;
  final Color ghostColor;
  final List<int> clearRows;
  final List<int> clearCols;
  final double t;
  final double cell;

  _BoardPainter({
    required this.board,
    required this.ghost,
    required this.ghostValid,
    required this.ghostColor,
    required this.clearRows,
    required this.clearCols,
    required this.t,
    required this.cell,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(24));
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF16213E), Color(0xFF0B1224)],
        ).createShader(rect),
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withOpacity(0.08),
    );

    for (var r = 0; r < _n; r++) {
      for (var c = 0; c < _n; c++) {
        final cr = Rect.fromLTWH(
          c * cell + cell * 0.08,
          r * cell + cell * 0.08,
          cell * 0.84,
          cell * 0.84,
        );
        final cellRR = RRect.fromRectAndRadius(
          cr,
          Radius.circular(cell * 0.2),
        );
        canvas.drawRRect(
          cellRR,
          Paint()..color = const Color(0xFF1B2748),
        );
        canvas.drawRRect(
          cellRR,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = const Color(0xFF2A3A63).withOpacity(0.7),
        );
      }
    }

    // Geister-Vorschau
    for (final p in ghost) {
      if (p.x < 0 || p.x >= _n || p.y < 0 || p.y >= _n) continue;
      final cr = Rect.fromLTWH(
        p.x * cell + cell * 0.08,
        p.y * cell + cell * 0.08,
        cell * 0.84,
        cell * 0.84,
      );
      final rr2 = RRect.fromRectAndRadius(cr, Radius.circular(cell * 0.2));
      canvas.drawRRect(
        rr2,
        Paint()
          ..color = ghostValid
              ? ghostColor.withOpacity(0.35)
              : Colors.redAccent.withOpacity(0.3),
      );
      canvas.drawRRect(
        rr2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = ghostValid
              ? Colors.white.withOpacity(0.7)
              : Colors.redAccent.withOpacity(0.8),
      );
    }

    // Blöcke
    for (var r = 0; r < _n; r++) {
      for (var c = 0; c < _n; c++) {
        final color = board[r][c];
        if (color == null) continue;
        final clearing = clearRows.contains(r) || clearCols.contains(c);
        final scale = clearing ? (1 - t).clamp(0.0, 1.0) : 1.0;
        if (scale <= 0.02) continue;
        final cr = Rect.fromLTWH(
          c * cell + cell * 0.04,
          r * cell + cell * 0.04,
          cell * 0.92,
          cell * 0.92,
        );
        _drawBlock(canvas, cr, color, scale);
        if (clearing) {
          canvas.drawRect(
            cr,
            Paint()..color = Colors.white.withOpacity(0.5 * (1 - t)),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BoardPainter old) => true;
}

class _PiecePainter extends CustomPainter {
  final _Piece piece;
  final double cell;
  final bool floating;

  _PiecePainter({
    required this.piece,
    required this.cell,
    this.floating = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (floating) {
      canvas.drawShadow(
        Path()
          ..addRRect(RRect.fromRectAndRadius(
            Rect.fromLTWH(0, 0, size.width, size.height),
            Radius.circular(cell * 0.2),
          )),
        Colors.black,
        10,
        true,
      );
    }
    for (final p in piece.cells) {
      final cr = Rect.fromLTWH(
        p.x * cell + cell * 0.04,
        p.y * cell + cell * 0.04,
        cell * 0.92,
        cell * 0.92,
      );
      _drawBlock(canvas, cr, piece.color, 1);
    }
  }

  @override
  bool shouldRepaint(covariant _PiecePainter old) =>
      old.piece != piece || old.cell != cell;
}

const List<List<List<int>>> _templates = [
  [
    [0, 0]
  ],
  [
    [0, 0],
    [0, 1]
  ],
  [
    [0, 0],
    [0, 1],
    [0, 2]
  ],
  [
    [0, 0],
    [0, 1],
    [0, 2],
    [0, 3]
  ],
  [
    [0, 0],
    [0, 1],
    [0, 2],
    [0, 3],
    [0, 4]
  ],
  [
    [0, 0],
    [1, 0]
  ],
  [
    [0, 0],
    [1, 0],
    [2, 0]
  ],
  [
    [0, 0],
    [1, 0],
    [2, 0],
    [3, 0]
  ],
  [
    [0, 0],
    [1, 0],
    [2, 0],
    [3, 0],
    [4, 0]
  ],
  [
    [0, 0],
    [0, 1],
    [1, 0],
    [1, 1]
  ],
  [
    [0, 0],
    [0, 1],
    [0, 2],
    [1, 0],
    [1, 1],
    [1, 2],
    [2, 0],
    [2, 1],
    [2, 2]
  ],
  [
    [0, 0],
    [1, 0],
    [2, 0],
    [2, 1]
  ],
  [
    [0, 0],
    [0, 1],
    [0, 2],
    [1, 2]
  ],
  [
    [0, 0],
    [0, 1],
    [1, 1],
    [2, 1]
  ],
  [
    [0, 0],
    [1, 0],
    [1, 1],
    [1, 2]
  ],
  [
    [0, 0],
    [0, 1],
    [0, 2],
    [1, 0]
  ],
  [
    [0, 0],
    [0, 1],
    [1, 0],
    [2, 0]
  ],
  [
    [0, 1],
    [1, 0],
    [1, 1],
    [1, 2]
  ],
  [
    [0, 0],
    [0, 1],
    [0, 2],
    [1, 1]
  ],
  [
    [0, 0],
    [1, 0],
    [1, 1],
    [2, 0]
  ],
  [
    [0, 1],
    [1, 0],
    [1, 1],
    [2, 1]
  ],
  [
    [0, 0],
    [0, 1],
    [1, 1],
    [1, 2]
  ],
  [
    [0, 1],
    [0, 2],
    [1, 0],
    [1, 1]
  ],
  [
    [0, 1],
    [1, 0],
    [1, 1],
    [1, 2],
    [2, 1]
  ],
];
