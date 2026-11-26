import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';

/// A Flutter-drawn frosted surface that can blur Flutter content behind it.
class FrostedGlass extends StatelessWidget {
  /// Creates a frosted surface.
  const FrostedGlass({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.tint,
    this.padding = const EdgeInsets.all(16),
  });

  /// Content placed over the frosted surface.
  final Widget child;

  /// Corner radius in logical pixels.
  final double borderRadius;

  /// Optional translucent color blended into the surface.
  final Color? tint;

  /// Padding around the frosted content.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final isDark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final baseFill = isDark ? const Color(0x1FFFFFFF) : const Color(0x8CFFFFFF);
    final fill = tint == null
        ? baseFill
        : Color.alphaBlend(tint!.withValues(alpha: 0.25), baseFill);
    final border = isDark ? const Color(0x33FFFFFF) : const Color(0x59FFFFFF);
    final radius = BorderRadius.circular(borderRadius);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: radius,
            border: Border.all(color: border, width: 1),
          ),
          child: Center(
            child: Padding(
              padding: padding,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
