import 'package:flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// A Flutter-rendered Liquid Glass surface that bends and blurs the live
/// content behind it.
///
/// The glass samples Flutter content underneath, including scrolling content
/// and animations, on platforms where a Flutter renderer is preferred. Native
/// iOS 26 Liquid Glass can also sample Flutter content behind a platform view.
/// Flutter rendering is provided
/// by [liquid_glass_widgets](https://pub.dev/packages/liquid_glass_widgets):
/// a refraction shader on Impeller, and a lighter shader on Skia and the web.
///
/// ```dart
/// BloomLiquidGlass(
///   borderRadius: 28,
///   child: const Text('Floating glass'),
/// )
/// ```
class BloomLiquidGlass extends StatelessWidget {
  /// Creates a live Flutter glass surface.
  const BloomLiquidGlass({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.tint,
    this.padding = const EdgeInsets.all(16),
  });

  /// Content displayed above the glass.
  final Widget child;

  /// Corner radius in logical pixels.
  final double borderRadius;

  /// Optional translucent surface tint.
  final Color? tint;

  /// Padding around [child].
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => GlassContainer(
        useOwnLayer: true,
        shape: LiquidRoundedSuperellipse(borderRadius: borderRadius),
        padding: padding,
        settings: tint == null ? null : LiquidGlassSettings(glassColor: tint!),
        child: child,
      );
}
