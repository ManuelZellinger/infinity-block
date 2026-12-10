import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/autumn_background.dart';
import '../widgets/liquid_glass.dart';

/// Infinity World 2D: an original, endless block-world sandbox.
///
/// The world is generated from integer coordinates, so the player can keep
/// travelling without allocating a giant map. Tapping mines a visible block;
/// tapping an adjacent empty cell places the selected block.
class InfinityWorldScreen extends StatefulWidget {
  const InfinityWorldScreen({super.key});

  @override
  State<InfinityWorldScreen> createState() => _InfinityWorldScreenState();
}

class _InfinityWorldScreenState extends State<InfinityWorldScreen>
    with SingleTickerProviderStateMixin {
  final _worldKey = GlobalKey();
  late final AnimationController _dayCycle;

  Offset _camera = Offset.zero;
  Offset? _dragStart;
  Offset _cameraStart = Offset.zero;
  int _selected = 0;
  int _wood = 18;
  int _stone = 12;
  int _dirt = 24;
  int _ore = 2;
  int _day = 1;
  int _mined = 0;
  bool _inventoryOpen = false;

  final Map<_Cell, _Block> _changes = {};

  static const _hotbar = <_Block>[
    _Block.grass,
    _Block.dirt,
    _Block.sand,
    _Block.stone,
    _Block.wood,
    _Block.leaves,
    _Block.glow,
  ];

  @override
  void initState() {
    super.initState();
    _dayCycle = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 70),
    )..repeat();
  }

  @override
  void dispose() {
    _dayCycle.dispose();
    super.dispose();
  }

  _Block get _selectedBlock => _hotbar[_selected];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF09141B),
      body: Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _dayCycle,
              builder: (_, __) => CustomPaint(
                key: _worldKey,
                painter: _WorldPainter(
                  camera: _camera,
                  changes: _changes,
                  dayProgress: _dayCycle.value,
                  selected: _selectedBlock,
                ),
              ),
            ),
          ),
          const Positioned.fill(
            child: IgnorePointer(
              child: AutumnBackground(intensity: 0.16, glow: false),
            ),
          ),
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTapDown: _handleTap,
              onPanStart: (d) {
                _dragStart = d.localPosition;
                _cameraStart = _camera;
              },
              onPanUpdate: (d) {
                if (_dragStart == null) return;
                setState(() {
                  _camera =
                      _cameraStart + (d.localPosition - _dragStart!) * -1.0;
                });
              },
              onPanEnd: (_) => _dragStart = null,
              child: const SizedBox.expand(),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _topBar(),
                const Spacer(),
                if (_inventoryOpen) _inventoryPanel(),
                _controls(),
              ],
            ),
          ),
          // Keep the chrome above the world gesture layer.
          SafeArea(
            child: IgnorePointer(
              ignoring: false,
              child: Column(
                children: [
                  const SizedBox(height: 64),
                  const Spacer(),
                  IgnorePointer(child: _Crosshair()),
                  const SizedBox(height: 122),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 0),
      child: Row(
        children: [
          GlassButton(
            padding: const EdgeInsets.all(10),
            radius: 18,
            shadow: false,
            tint: const Color(0xFF2D8C9C),
            onTap: () => Navigator.of(context).pop(),
            child: const Icon(Icons.arrow_back_rounded,
                color: Colors.white, size: 20),
          ),
          const SizedBox(width: 10),
          LiquidGlass(
            isDark: true,
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            shadow: false,
            tint: const Color(0xFF2D8C9C),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.public_rounded,
                    color: Color(0xFFA7F3D0), size: 18),
                const SizedBox(width: 7),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'INFINITY WORLD 2D',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.1,
                      ),
                    ),
                    Text(
                      'Endlose Sandbox · Tag $_day',
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Spacer(),
          GlassButton(
            padding: const EdgeInsets.all(10),
            radius: 18,
            shadow: false,
            tint: const Color(0xFFF59E0B),
            onTap: () => setState(() => _inventoryOpen = !_inventoryOpen),
            child: Icon(
              _inventoryOpen
                  ? Icons.inventory_2_rounded
                  : Icons.backpack_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  Widget _controls() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: LiquidGlass(
        isDark: true,
        radius: 25,
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        shadow: true,
        tint: const Color(0xFF164E63),
        child: Row(
          children: [
            GlassButton(
              padding: const EdgeInsets.all(8),
              radius: 16,
              shadow: false,
              tint: const Color(0xFF1D4ED8),
              onTap: () => setState(() => _camera = Offset.zero),
              child: const Icon(Icons.my_location_rounded,
                  color: Colors.white, size: 18),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: SizedBox(
                height: 54,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _hotbar.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 5),
                  itemBuilder: (_, i) => _hotbarSlot(i),
                ),
              ),
            ),
            const SizedBox(width: 7),
            GlassButton(
              padding: const EdgeInsets.all(8),
              radius: 16,
              shadow: false,
              tint: const Color(0xFFDC6B19),
              onTap: _mineAtCenter,
              child: const Icon(Icons.handyman_rounded,
                  color: Colors.white, size: 18),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hotbarSlot(int index) {
    final block = _hotbar[index];
    final selected = index == _selected;
    return GestureDetector(
      onTap: () => setState(() => _selected = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 48,
        height: 54,
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: selected
              ? Colors.white.withValues(alpha: 0.22)
              : Colors.black.withValues(alpha: 0.20),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: selected ? const Color(0xFFFFD166) : Colors.white24,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Expanded(child: CustomPaint(painter: _BlockIconPainter(block))),
            Text(
              '${_countFor(block)}',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 9,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _inventoryPanel() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: LiquidGlass(
        isDark: true,
        radius: 22,
        padding: const EdgeInsets.all(16),
        tint: const Color(0xFF7C3AED),
        shadow: true,
        child: Row(
          children: [
            const Icon(Icons.inventory_2_rounded,
                color: Color(0xFFE9D5FF), size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Rucksack  ·  $_wood Holz  ·  $_stone Stein  ·  $_dirt Erde  ·  $_ore Kristall',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  int _countFor(_Block block) => switch (block) {
        _Block.air => 0,
        _Block.grass => _dirt,
        _Block.dirt => _dirt,
        _Block.sand => _dirt,
        _Block.stone => _stone,
        _Block.wood => _wood,
        _Block.leaves => _wood,
        _Block.glow => _ore,
        _Block.bedrock => 0,
      };

  void _handleTap(TapDownDetails details) {
    final box = _worldKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final center = box.size.center(Offset.zero);
    final p = details.localPosition - center + _camera;
    final cell = _Cell((p.dx / _WorldPainter.tile).floor(),
        (p.dy / _WorldPainter.tile).floor());
    final existing = _blockAt(cell);
    if (existing != _Block.air) {
      _mine(cell, existing);
    } else {
      final below = _blockAt(_Cell(cell.x, cell.y + 1));
      if (below != _Block.air) _place(cell);
    }
  }

  void _mineAtCenter() {
    final cell = _Cell((_camera.dx / _WorldPainter.tile).floor(),
        (_camera.dy / _WorldPainter.tile).floor());
    final block = _blockAt(cell);
    if (block != _Block.air) _mine(cell, block);
  }

  void _mine(_Cell cell, _Block block) {
    if (block == _Block.bedrock) return;
    setState(() {
      _changes[cell] = _Block.air;
      _mined++;
      if (block == _Block.wood) {
        _wood++;
      } else if (block == _Block.stone) {
        _stone++;
      } else if (block == _Block.glow) {
        _ore++;
      } else {
        _dirt++;
      }
      if (_mined > 0 && _mined % 24 == 0) _day++;
    });
    HapticFeedback.selectionClick();
  }

  void _place(_Cell cell) {
    final count = _countFor(_selectedBlock);
    if (count <= 0) return;
    setState(() {
      _changes[cell] = _selectedBlock;
      switch (_selectedBlock) {
        case _Block.wood:
          _wood--;
        case _Block.stone:
          _stone--;
        case _Block.glow:
          _ore--;
        default:
          _dirt--;
      }
    });
    HapticFeedback.lightImpact();
  }

  _Block _blockAt(_Cell c) {
    final changed = _changes[c];
    if (changed != null) return changed;
    return _WorldGenerator.blockAt(c.x, c.y);
  }
}

enum _Block { air, grass, dirt, sand, stone, wood, leaves, glow, bedrock }

class _Cell {
  final int x;
  final int y;
  const _Cell(this.x, this.y);

  @override
  bool operator ==(Object other) =>
      other is _Cell && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}

class _WorldGenerator {
  static int _hash(int x, int y) {
    var n = x * 374761393 + y * 668265263;
    n = (n ^ (n >> 13)) * 1274126177;
    return n ^ (n >> 16);
  }

  static int surfaceAt(int x) {
    final wave = math.sin(x * 0.055) * 2.8 +
        math.sin(x * 0.017 + 1.4) * 4.0 +
        math.sin(x * 0.11) * 1.1;
    return 8 + wave.round();
  }

  static _Block blockAt(int x, int y) {
    final surface = surfaceAt(x);
    if (y < surface) return _Block.air;
    if (y == surface - 1 && x % 23 == 0) return _Block.leaves;
    if (y == surface - 2 && x % 23 == 0) return _Block.wood;
    if (y == surface) return _Block.grass;
    if (y <= surface + 2 && (x.abs() + y.abs()) % 11 == 0) return _Block.sand;
    if (y <= surface + 3) return _Block.dirt;
    if (y > 38) return _Block.bedrock;

    final h = _hash(x, y).abs();
    if (h % 31 == 0 && y > surface + 5) return _Block.glow;
    if (h % 17 == 0 && y > surface + 2) return _Block.wood;
    return _Block.stone;
  }
}

class _WorldPainter extends CustomPainter {
  static const tile = 42.0;
  final Offset camera;
  final Map<_Cell, _Block> changes;
  final double dayProgress;
  final _Block selected;

  _WorldPainter({
    required this.camera,
    required this.changes,
    required this.dayProgress,
    required this.selected,
  });

  _Block blockAt(int x, int y) =>
      changes[_Cell(x, y)] ?? _WorldGenerator.blockAt(x, y);

  @override
  void paint(Canvas canvas, Size size) {
    final daylight =
        (math.sin(dayProgress * math.pi * 2 - math.pi / 2) + 1) / 2;
    final sky =
        Color.lerp(const Color(0xFF071522), const Color(0xFF70C9EF), daylight)!;
    canvas.drawRect(Offset.zero & size, Paint()..color = sky);

    final center = size.center(Offset.zero);
    final startX = ((camera.dx - size.width / 2) / tile).floor() - 1;
    final endX = ((camera.dx + size.width / 2) / tile).ceil() + 1;
    final startY = ((camera.dy - size.height / 2) / tile).floor() - 1;
    final endY = ((camera.dy + size.height / 2) / tile).ceil() + 1;

    _paintClouds(canvas, size, daylight);
    for (var y = startY; y <= endY; y++) {
      for (var x = startX; x <= endX; x++) {
        final block = blockAt(x, y);
        if (block == _Block.air) continue;
        final rect = Rect.fromLTWH(
          center.dx + x * tile - camera.dx,
          center.dy + y * tile - camera.dy,
          tile + 0.8,
          tile + 0.8,
        );
        _drawBlock(canvas, rect, block, x, y, daylight);
      }
    }

    // Soft player marker, kept separate from the mined world.
    final player = Offset(center.dx, center.dy - tile * 1.15);
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(center.dx, center.dy + 8), width: 28, height: 10),
      Paint()..color = Colors.black.withValues(alpha: 0.25),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: player, width: 23, height: 31),
        const Radius.circular(7),
      ),
      Paint()..color = const Color(0xFFEF8354),
    );
    canvas.drawCircle(
        player.translate(0, -19), 10, Paint()..color = const Color(0xFFFFD7A1));
    canvas.drawRect(
      Rect.fromLTWH(player.dx - 10, player.dy - 29, 20, 5),
      Paint()..color = const Color(0xFF3B82F6),
    );
  }

  void _paintClouds(Canvas canvas, Size size, double daylight) {
    final cloud = Paint()
      ..color = Colors.white.withValues(alpha: 0.10 + daylight * 0.12);
    for (var i = -1; i < 7; i++) {
      final x = (i * 210.0 - camera.dx * 0.12) % (size.width + 250) - 100;
      final y = 80.0 + (i % 3) * 66;
      canvas.drawOval(Rect.fromLTWH(x, y, 130, 28), cloud);
      canvas.drawOval(Rect.fromLTWH(x + 34, y - 14, 74, 32), cloud);
    }
  }

  void _drawBlock(
      Canvas canvas, Rect rect, _Block block, int x, int y, double daylight) {
    final colors = switch (block) {
      _Block.air => const [Colors.transparent, Colors.transparent],
      _Block.grass => const [Color(0xFF70C95A), Color(0xFF399447)],
      _Block.dirt => const [Color(0xFF9B633F), Color(0xFF71412D)],
      _Block.sand => const [Color(0xFFF6D477), Color(0xFFC79745)],
      _Block.stone => const [Color(0xFF89939B), Color(0xFF515A63)],
      _Block.wood => const [Color(0xFFB97943), Color(0xFF704020)],
      _Block.leaves => const [Color(0xFF71C96B), Color(0xFF287A4B)],
      _Block.glow => const [Color(0xFFB9F36A), Color(0xFF3E9D62)],
      _Block.bedrock => const [Color(0xFF4B4D51), Color(0xFF292B30)],
    };
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ).createShader(rect);
    canvas.drawRect(rect.deflate(1), paint);

    final shade = Paint()
      ..color = Colors.black.withValues(alpha: 0.12 + (1 - daylight) * 0.08);
    canvas.drawRect(Rect.fromLTWH(rect.left, rect.top, rect.width, 3), shade);
    canvas.drawRect(
        Rect.fromLTWH(rect.left, rect.bottom - 3, rect.width, 3), shade);

    final h = _WorldGenerator._hash(x, y).abs();
    final speck = Paint()..color = Colors.white.withValues(alpha: 0.10);
    if (block == _Block.stone || block == _Block.bedrock) {
      for (var i = 0; i < 3; i++) {
        final sx = rect.left + 7 + ((h >> (i * 4)) % 26);
        final sy = rect.top + 8 + ((h >> (i * 5 + 2)) % 22);
        canvas.drawCircle(Offset(sx.toDouble(), sy.toDouble()), 1.3, speck);
      }
    } else if (block == _Block.leaves) {
      for (var i = 0; i < 3; i++) {
        final sx = rect.left + 7 + ((h >> (i * 4)) % 26);
        final sy = rect.top + 8 + ((h >> (i * 5 + 2)) % 22);
        canvas.drawCircle(Offset(sx.toDouble(), sy.toDouble()), 1.5, speck);
      }
    } else if (block == _Block.glow) {
      canvas.drawCircle(
          rect.center, 4, Paint()..color = const Color(0xAAE7FF96));
    }
  }

  @override
  bool shouldRepaint(covariant _WorldPainter oldDelegate) =>
      oldDelegate.camera != camera ||
      oldDelegate.dayProgress != dayProgress ||
      oldDelegate.changes != changes ||
      oldDelegate.selected != selected;
}

class _BlockIconPainter extends CustomPainter {
  final _Block block;
  _BlockIconPainter(this.block);

  @override
  void paint(Canvas canvas, Size size) {
    final colors = switch (block) {
      _Block.air => const [Colors.transparent, Colors.transparent],
      _Block.grass => const [Color(0xFF70C95A), Color(0xFF399447)],
      _Block.dirt => const [Color(0xFF9B633F), Color(0xFF71412D)],
      _Block.sand => const [Color(0xFFF6D477), Color(0xFFC79745)],
      _Block.stone => const [Color(0xFF89939B), Color(0xFF515A63)],
      _Block.wood => const [Color(0xFFB97943), Color(0xFF704020)],
      _Block.leaves => const [Color(0xFF71C96B), Color(0xFF287A4B)],
      _Block.glow => const [Color(0xFFB9F36A), Color(0xFF3E9D62)],
      _ => const [Colors.grey, Colors.black54],
    };
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(5)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant _BlockIconPainter oldDelegate) =>
      oldDelegate.block != block;
}

class _Crosshair extends StatelessWidget {
  const _Crosshair();

  @override
  Widget build(BuildContext context) => const Center(
        child: Icon(Icons.add_rounded, color: Colors.white70, size: 27),
      );
}
