import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Infinity Block – Block-Blast-ähnliches 8×8 Puzzle.
/// Enge Abstände (1 px), glänzende 3D-Blöcke, Drag & Drop, kein Overflow.
class BlockPuzzleScreen extends StatefulWidget {
  const BlockPuzzleScreen({super.key});

  @override
  State<BlockPuzzleScreen> createState() => _BlockPuzzleScreenState();
}

const int _n = 8;
const double _gap = 1.0;

const List<Color> _palette = [
  Color(0xFF42A5F5),
  Color(0xFF66BB6A),
  Color(0xFFFFA726),
  Color(0xFFEF5350),
  Color(0xFFAB47BC),
  Color(0xFFFFEE58),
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
  double _cell = 40;
  Offset _boardOrigin = Offset.zero;
  Offset _stackOrigin = Offset.zero;

  late final AnimationController _clearAnim;
  List<int> _clearRows = [];
  List<int> _clearCols = [];
  String _banner = '';
  int _bannerKey = 0;

  static final List<List<List<int>>> _templates = [
    [[0, 0]],
    [[0, 0], [1, 0]],
    [[0, 0], [0, 1]],
    [[0, 0], [1, 0], [2, 0]],
    [[0, 0], [0, 1], [0, 2]],
    [[0, 0], [1, 0], [0, 1]],
    [[0, 0], [1, 0], [1, 1]],
    [[0, 0], [1, 0], [2, 0], [3, 0]],
    [[0, 0], [0, 1], [0, 2], [0, 3]],
    [[0, 0], [1, 0], [0, 1], [1, 1]],
    [[0, 0], [1, 0], [2, 0], [2, 1]],
    [[0, 1], [1, 1], [2, 1], [2, 0]],
    [[0, 0], [1, 0], [2, 0], [0, 1], [1, 1], [2, 1]],
    [[0, 0], [0, 1], [0, 2], [1, 0], [1, 1], [1, 2]],
    [
      [0, 0], [1, 0], [2, 0],
      [0, 1], [1, 1], [2, 1],
      [0, 2], [1, 2], [2, 2],
    ],
    [[0, 0], [0, 1], [0, 2], [1, 2]],
    [[1, 0], [1, 1], [1, 2], [0, 2]],
    [[0, 0], [1, 0], [2, 0], [0, 1]],
  ];

  @override
  void initState() {
    super.initState();
    _clearAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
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
    for (var attempt = 0; attempt < 10; attempt++) {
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
    final cells = p.cells.map((c) => Point(col + c.x, row + c.y)).toList();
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
    if (p != null && _ghostValid && _ghost.isNotEmpty) {
      for (final c in _ghost) {
        if (c.y >= 0 && c.y < _n && c.x >= 0 && c.x < _n) {
          _board[c.y][c.x] = p.color;
        }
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
    _banner = lines > 1 ? '${lines}× COMBO +$gained' : '+$gained';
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
    if (_tray.every((p) => p == null)) _refill();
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
      backgroundColor: const Color(0xFF1A1035),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF2A1B5E), Color(0xFF1A1035), Color(0xFF0D0820)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final reserved = 210.0;
                  final availH = max(200.0, constraints.maxHeight - reserved);
                  final availW = max(200.0, constraints.maxWidth - 24);
                  final boardSize = min(availW, min(availH, 420.0));
                  _cell = boardSize / _n;

                  return Stack(
                    key: _stackKey,
                    clipBehavior: Clip.none,
                    children: [
                      Column(
                        children: [
                          _topBar(),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  key: _boardKey,
                                  width: boardSize,
                                  height: boardSize,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.45),
                                        blurRadius: 24,
                                        offset: const Offset(0, 10),
                                      ),
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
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
                                ),
                                SizedBox(
                                  height: 40,
                                  child: Center(
                                    child: _banner.isEmpty
                                        ? const SizedBox.shrink()
                                        : Text(
                                            key: ValueKey(_bannerKey),
                                            _banner,
                                            style: const TextStyle(
                                              color: Color(0xFFFFD54F),
                                              fontSize: 20,
                                              fontWeight: FontWeight.w900,
                                              shadows: [
                                                Shadow(
                                                  color: Colors.black54,
                                                  blurRadius: 8,
                                                ),
                                              ],
                                            ),
                                          ),
                                  ),
                                ),
                                Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(12, 0, 12, 12),
                                  child: SizedBox(
                                    height: 100,
                                    child: Row(
                                      children: [
                                        for (var i = 0; i < 3; i++)
                                          Expanded(
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 4),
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
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 12, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: Colors.white70, size: 20),
          ),
          const Expanded(
            child: Text(
              'INFINITY BLOCK',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.4,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$_score',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'BEST $_best',
            style: const TextStyle(
              color: Color(0xFFFFD54F),
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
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
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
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
                opacity: _dragIndex == index ? 0.15 : 1,
                child: Center(
                  child: CustomPaint(
                    size: Size(
                      p.w * min(18.0, 64 / max(p.w, p.h)),
                      p.h * min(18.0, 64 / max(p.w, p.h)),
                    ),
                    painter: _PiecePainter(
                      piece: p,
                      cell: min(18.0, 64 / max(p.w, p.h)),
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
          opacity: 0.95,
          child: CustomPaint(
            size: Size(p.w * _cell, p.h * _cell),
            painter: _PiecePainter(piece: p, cell: _cell, floating: true),
          ),
        ),
      ),
    );
  }

  Widget _gameOver() {
    return Positioned.fill(
      child: Container(
        color: Colors.black54,
        child: Center(
          child: Container(
            width: 280,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF2A1B5E),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white24),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'GAME OVER',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Score $_score',
                  style: const TextStyle(color: Colors.white70, fontSize: 16),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF7C4DFF),
                  ),
                  onPressed: _restart,
                  child: const Text('Nochmal'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Block-Blast-ähnliche glänzende 3D-Zellen
void _drawGlossyBlock(Canvas canvas, RRect rr, Color color, {double opacity = 1}) {
  final c = color.withOpacity(opacity);
  canvas.drawRRect(rr, Paint()..color = c);

  // Highlight oben
  final highlight = Rect.fromLTWH(
    rr.left + 2,
    rr.top + 2,
    rr.width - 4,
    rr.height * 0.35,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(highlight, const Radius.circular(3)),
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withOpacity(0.45 * opacity),
          Colors.white.withOpacity(0.05 * opacity),
        ],
      ).createShader(highlight),
  );

  // dunkler Rand unten
  canvas.drawRRect(
    rr,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.black.withOpacity(0.25 * opacity),
  );
  canvas.drawRRect(
    rr,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.white.withOpacity(0.2 * opacity),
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
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)),
      Paint()..color = const Color(0xFF15102A),
    );

    final inner = cell - _gap;
    for (var r = 0; r < _n; r++) {
      for (var c = 0; c < _n; c++) {
        final rect = Rect.fromLTWH(
          c * cell + _gap / 2,
          r * cell + _gap / 2,
          inner,
          inner,
        );
        final rr = RRect.fromRectAndRadius(rect, const Radius.circular(5));
        final clearing = clearRows.contains(r) || clearCols.contains(c);
        final color = board[r][c];

        if (color != null) {
          if (clearing) {
            canvas.save();
            final cx = rect.center.dx;
            final cy = rect.center.dy;
            canvas.translate(cx, cy);
            canvas.scale(1 - t * 0.5);
            canvas.translate(-cx, -cy);
            _drawGlossyBlock(canvas, rr, color, opacity: 1 - t);
            canvas.restore();
          } else {
            _drawGlossyBlock(canvas, rr, color);
          }
        } else {
          canvas.drawRRect(
            rr,
            Paint()..color = Colors.white.withOpacity(0.045),
          );
        }
      }
    }

    for (final g in ghost) {
      if (g.x < 0 || g.x >= _n || g.y < 0 || g.y >= _n) continue;
      final rect = Rect.fromLTWH(
        g.x * cell + _gap / 2,
        g.y * cell + _gap / 2,
        inner,
        inner,
      );
      final rr = RRect.fromRectAndRadius(rect, const Radius.circular(5));
      canvas.drawRRect(
        rr,
        Paint()
          ..color = ghostValid
              ? ghostColor.withOpacity(0.4)
              : Colors.redAccent.withOpacity(0.35),
      );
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
    final inner = cell - _gap;
    for (final c in piece.cells) {
      final rect = Rect.fromLTWH(
        c.x * cell + _gap / 2,
        c.y * cell + _gap / 2,
        inner,
        inner,
      );
      final rr = RRect.fromRectAndRadius(rect, const Radius.circular(4));
      _drawGlossyBlock(canvas, rr, piece.color);
    }
  }

  @override
  bool shouldRepaint(covariant _PiecePainter old) => true;
}
