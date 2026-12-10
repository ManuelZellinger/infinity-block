import 'dart:math';

import 'package:flutter/material.dart';

/// Warmer Herbsthintergrund mit fallenden, sich drehenden Blättern
/// (Ahorn, Eiche, Birke, Ginkgo), Glow-Flächen und Vignette.
class AutumnBackground extends StatefulWidget {
  final double intensity;
  final bool glow;

  const AutumnBackground({
    super.key,
    this.intensity = 1,
    this.glow = true,
  });

  @override
  State<AutumnBackground> createState() => _AutumnBackgroundState();
}

class _AutumnBackgroundState extends State<AutumnBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final List<_LeafSpec> _leaves;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 40),
    )..repeat();
    final rnd = Random(11);
    final count = (24 * widget.intensity).round().clamp(0, 30);
    _leaves = List.generate(count, (i) => _LeafSpec.random(rnd));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          return CustomPaint(
            painter: _AutumnPainter(
              leaves: _leaves,
              progress: _ctrl.value,
              glow: widget.glow,
            ),
            size: Size.infinite,
          );
        },
      ),
    );
  }
}

class _LeafSpec {
  final int type;
  final double x0;
  final double y0;
  final double speed;
  final double sway;
  final double freq;
  final double phase;
  final double size;
  final double spin;
  final Color color;
  final double opacity;
  final double blur;

  _LeafSpec({
    required this.type,
    required this.x0,
    required this.y0,
    required this.speed,
    required this.sway,
    required this.freq,
    required this.phase,
    required this.size,
    required this.spin,
    required this.color,
    required this.opacity,
    required this.blur,
  });

  static const _colors = [
    Color(0xFFB45309),
    Color(0xFFD97706),
    Color(0xFFEA580C),
    Color(0xFFDC2626),
    Color(0xFFF59E0B),
    Color(0xFF9A3412),
    Color(0xFFCA8A04),
    Color(0xFF7C2D12),
  ];

  factory _LeafSpec.random(Random rnd) {
    return _LeafSpec(
      type: rnd.nextInt(4),
      x0: rnd.nextDouble(),
      y0: rnd.nextDouble(),
      speed: 0.012 + rnd.nextDouble() * 0.03,
      sway: 0.015 + rnd.nextDouble() * 0.06,
      freq: 0.2 + rnd.nextDouble() * 0.6,
      phase: rnd.nextDouble() * pi * 2,
      size: 14 + rnd.nextDouble() * 22,
      spin: (rnd.nextDouble() - 0.5) * 0.9,
      color: _colors[rnd.nextInt(_colors.length)],
      opacity: 0.5 + rnd.nextDouble() * 0.38,
      blur: rnd.nextDouble() < 0.3 ? 0.8 + rnd.nextDouble() * 1.4 : 0,
    );
  }
}

class _AutumnPainter extends CustomPainter {
  final List<_LeafSpec> leaves;
  final double progress;
  final bool glow;

  _AutumnPainter({
    required this.leaves,
    required this.progress,
    required this.glow,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    if (glow) {
      _orb(canvas, size, const Color(0xFFF59E0B), 0.18, Alignment.topRight,
          size.width * 0.55);
      _orb(canvas, size, const Color(0xFFB91C1C), 0.14, Alignment.bottomLeft,
          size.width * 0.6);
      _orb(canvas, size, const Color(0xFF7C2D12), 0.1, Alignment.center,
          size.width * 0.5);
    }

    // Vignette
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.transparent, Colors.black.withOpacity(0.35)],
          stops: const [0.55, 1.0],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    final t = progress * 40;
    final scale = (size.width / 420).clamp(0.7, 1.9);
    for (final leaf in leaves) {
      final y = ((leaf.y0 + leaf.speed * t) % 1.3 - 0.15) * size.height;
      final x = leaf.x0 * size.width +
          sin(t * leaf.freq + leaf.phase) * leaf.sway * size.width;
      final rot = leaf.phase + t * leaf.spin;
      final fade = (y / size.height * 6).clamp(0.0, 1.0) *
          ((1 - y / size.height) * 8).clamp(0.0, 1.0);
      if (fade <= 0.01) continue;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(rot);
      canvas.scale(leaf.size * scale);
      _drawLeaf(canvas, leaf, fade);
      canvas.restore();
    }
  }

  void _orb(Canvas canvas, Size size, Color color, double alpha,
      Alignment align, double radius) {
    final center = align.alongSize(size);
    final rect = Rect.fromCircle(center: Offset(center.dx, center.dy), radius: radius);
    canvas.drawCircle(
      rect.center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [color.withOpacity(alpha), color.withOpacity(0)],
        ).createShader(rect),
    );
  }

  void _drawLeaf(Canvas canvas, _LeafSpec leaf, double fade) {
    final path = _leafPath(leaf.type);
    final rect = Rect.fromLTWH(-0.55, -0.55, 1.1, 1.1);
    final a = (leaf.opacity * fade).clamp(0.0, 1.0);

    // Schatten
    canvas.drawPath(
      path.shift(const Offset(0.05, 0.06)),
      Paint()
        ..color = Colors.black.withOpacity(0.22 * a)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.06),
    );

    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(leaf.color, Colors.white, 0.35)!,
          leaf.color,
          Color.lerp(leaf.color, Colors.black, 0.35)!,
        ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(rect)
      ..maskFilter = leaf.blur > 0
          ? MaskFilter.blur(BlurStyle.normal, leaf.blur * 0.02)
          : null;
    canvas.drawPath(path, paint..color = paint.color.withOpacity(a));

    // Blattadern
    final vein = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.014
      ..strokeCap = StrokeCap.round
      ..color = Colors.black.withOpacity(0.22 * a);
    final veinLight = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.008
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withOpacity(0.2 * a);

    canvas.drawLine(const Offset(0, 0.42), const Offset(0, -0.38), vein);
    for (var i = 0; i < 4; i++) {
      final y = 0.2 - i * 0.16;
      final spread = 0.16 + i * 0.05;
      canvas.drawLine(
        Offset(0, y),
        Offset(-spread, y - 0.16),
        vein,
      );
      canvas.drawLine(
        Offset(0, y),
        Offset(spread, y - 0.16),
        vein,
      );
      canvas.drawLine(
        Offset(0.006, y + 0.005),
        Offset(-spread + 0.01, y - 0.15),
        veinLight,
      );
    }

    // Stiel
    canvas.drawLine(
      const Offset(0, 0.4),
      const Offset(0.03, 0.55),
      Paint()
        ..strokeWidth = 0.035
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF5D4037).withOpacity(0.8 * a),
    );
  }

  Path _leafPath(int type) {
    switch (type) {
      case 0:
        final pts = <Offset>[
          const Offset(0, -0.52),
          const Offset(0.1, -0.2),
          const Offset(0.3, -0.36),
          const Offset(0.26, -0.08),
          const Offset(0.5, -0.02),
          const Offset(0.22, 0.1),
          const Offset(0.24, 0.34),
          const Offset(0, 0.2),
          const Offset(-0.24, 0.34),
          const Offset(-0.22, 0.1),
          const Offset(-0.5, -0.02),
          const Offset(-0.26, -0.08),
          const Offset(-0.3, -0.36),
          const Offset(-0.1, -0.2),
        ];
        return _smooth(pts);
      case 1:
        final pts = <Offset>[];
        for (var i = 0; i < 12; i++) {
          final a = -pi / 2 + i * 2 * pi / 12;
          final r = 0.34 + 0.12 * sin(i * pi * 1.5);
          pts.add(Offset(cos(a) * r * 0.72, sin(a) * r));
        }
        return _smooth(pts);
      case 2:
        return Path()
          ..moveTo(0, -0.5)
          ..cubicTo(0.42, -0.3, 0.45, 0.18, 0, 0.5)
          ..cubicTo(-0.45, 0.18, -0.42, -0.3, 0, -0.5)
          ..close();
      default:
        return Path()
          ..moveTo(0, 0.42)
          ..quadraticBezierTo(-0.5, 0.18, -0.42, -0.16)
          ..quadraticBezierTo(-0.22, -0.34, 0, -0.3)
          ..quadraticBezierTo(0.22, -0.34, 0.42, -0.16)
          ..quadraticBezierTo(0.5, 0.18, 0, 0.42)
          ..close();
    }
  }

  Path _smooth(List<Offset> pts) {
    final p = Path();
    final n = pts.length;
    final start = (pts[0] + pts[1]) / 2;
    p.moveTo(start.dx, start.dy);
    for (var i = 1; i <= n; i++) {
      final cur = pts[i % n];
      final next = pts[(i + 1) % n];
      final mid = (cur + next) / 2;
      p.quadraticBezierTo(cur.dx, cur.dy, mid.dx, mid.dy);
    }
    p.close();
    return p;
  }

  @override
  bool shouldRepaint(covariant _AutumnPainter old) => true;
}
