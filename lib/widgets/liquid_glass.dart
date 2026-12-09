import 'dart:ui';

import 'package:flutter/material.dart';

/// Glasiger Container im Liquid-Glass-Stil (Blur + feine Lichtkante).
class LiquidGlass extends StatelessWidget {
  final Widget child;
  final bool isDark;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color? tint;

  const LiquidGlass({
    super.key,
    required this.child,
    required this.isDark,
    this.radius = 24,
    this.padding = const EdgeInsets.all(12),
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final base = tint ?? (isDark ? Colors.white : Colors.white);
    final borderColor = isDark
        ? Colors.white.withOpacity(0.14)
        : Colors.white.withOpacity(0.65);
    final fillTop = isDark ? base.withOpacity(0.10) : base.withOpacity(0.72);
    final fillBottom = isDark ? base.withOpacity(0.04) : base.withOpacity(0.48);

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [fillTop, fillBottom],
            ),
            border: Border.all(color: borderColor, width: 1),
          ),
          child: child,
        ),
      ),
    );
  }
}
