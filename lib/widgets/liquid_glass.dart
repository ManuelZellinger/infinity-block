import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Glas-Container im Apple-Liquid-Glass-Stil: Blur, Tönung, Lichtkante,
/// Specular-Highlight und weicher Schatten.
class LiquidGlass extends StatelessWidget {
  final Widget child;
  final bool isDark;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color? tint;
  final double blur;
  final double opacity;
  final bool shadow;
  final bool edge;

  const LiquidGlass({
    super.key,
    required this.child,
    required this.isDark,
    this.radius = 24,
    this.padding = const EdgeInsets.all(12),
    this.tint,
    this.blur = 22,
    this.opacity = 1,
    this.shadow = true,
    this.edge = true,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    final base = tint ?? Colors.white;
    final top = (isDark ? base : Colors.white)
        .withOpacity((isDark ? 0.15 : 0.62) * opacity);
    final bottom = (isDark ? base : Colors.white)
        .withOpacity((isDark ? 0.05 : 0.34) * opacity);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: Colors.black.withOpacity(0.35),
                  blurRadius: 26,
                  offset: const Offset(0, 12),
                ),
                BoxShadow(
                  color: base.withOpacity(0.08),
                  blurRadius: 2,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: CustomPaint(
            foregroundPainter:
                edge ? _GlassEdgePainter(radius: radius, tint: base) : null,
            child: Container(
              padding: padding,
              decoration: BoxDecoration(
                borderRadius: r,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [top, bottom],
                ),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Glas-Pille für kleine Labels und Zähler.
class GlassChip extends StatelessWidget {
  final Widget child;
  final bool isDark;
  final Color? tint;
  final EdgeInsetsGeometry padding;
  final double radius;

  const GlassChip({
    super.key,
    required this.child,
    this.isDark = true,
    this.tint,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    this.radius = 14,
  });

  @override
  Widget build(BuildContext context) {
    return LiquidGlass(
      isDark: isDark,
      radius: radius,
      padding: padding,
      tint: tint,
      blur: 14,
      shadow: false,
      child: child,
    );
  }
}

/// Druckbarer Glasbutton mit kurzer Feder-Animation.
class GlassButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool isDark;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color? tint;
  final bool expand;
  final bool shadow;

  const GlassButton({
    super.key,
    required this.child,
    this.onTap,
    this.isDark = true,
    this.radius = 18,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    this.tint,
    this.expand = false,
    this.shadow = true,
  });

  @override
  State<GlassButton> createState() => _GlassButtonState();
}

class _GlassButtonState extends State<GlassButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final content = AnimatedScale(
      scale: _down ? 0.96 : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: LiquidGlass(
        isDark: widget.isDark,
        radius: widget.radius,
        padding: widget.padding,
        tint: widget.tint,
        blur: 18,
        shadow: widget.shadow,
        opacity: enabled ? 1 : 0.4,
        child: widget.child,
      ),
    );
    final tappable = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTapCancel: enabled ? () => setState(() => _down = false) : null,
      onTap: enabled
          ? () {
              HapticFeedback.selectionClick();
              widget.onTap!();
            }
          : null,
      child: content,
    );
    return widget.expand ? SizedBox(width: double.infinity, child: tappable) : tappable;
  }
}

class _GlassEdgePainter extends CustomPainter {
  final double radius;
  final Color tint;

  _GlassEdgePainter({required this.radius, required this.tint});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    // Lichtkante mit Verlauf
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withOpacity(0.75),
          Colors.white.withOpacity(0.16),
          Colors.white.withOpacity(0.04),
          tint.withOpacity(0.25),
        ],
        stops: const [0.0, 0.35, 0.7, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect.deflate(0.6), border);

    // Innerer oberer Glanz
    final inner = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white.withOpacity(0.22), Colors.white.withOpacity(0)],
      ).createShader(
        Rect.fromLTWH(0, 0, size.width, size.height * 0.45),
      );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(2, 2, size.width - 4, size.height * 0.45),
        Radius.circular(radius),
      ),
      inner,
    );

    // Specular-Highlight oben links
    final spec = Rect.fromCircle(
      center: Offset(size.width * 0.22, -size.height * 0.1),
      radius: size.width * 0.55,
    );
    canvas.drawCircle(
      spec.center,
      spec.width / 2,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withOpacity(0.16),
            Colors.white.withOpacity(0),
          ],
        ).createShader(spec),
    );
  }

  @override
  bool shouldRepaint(covariant _GlassEdgePainter old) =>
      old.radius != radius || old.tint != tint;
}
