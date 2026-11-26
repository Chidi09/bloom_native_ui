import 'package:flutter/widgets.dart';

import 'native_host.dart';
import 'glass_symbols.dart';
import 'glass_palette.dart';
import 'liquid_glass.dart';
import 'renderer.dart';

/// A native glass information panel, with a Flutter frosted fallback.
///
/// ```dart
/// const BloomGlassPanel(title: 'Now playing', subtitle: 'Quiet moments');
/// ```
class BloomGlassPanel extends StatelessWidget {
  /// Creates an information panel.
  const BloomGlassPanel({
    super.key,
    this.title,
    this.subtitle,
    this.icon,
    this.cornerRadius = 24,
    this.tint,
    this.height = 96,
    this.renderer = BloomGlassRenderer.auto,
  });

  /// Main panel text.
  final String? title;

  /// Secondary panel text.
  final String? subtitle;

  /// SF Symbol name on iOS or Android icon table name.
  final String? icon;

  /// Radius of the panel corners.
  final double cornerRadius;

  /// Optional panel tint.
  final Color? tint;

  /// Panel height in logical pixels.
  final double? height;

  /// Which renderer draws this widget; see [BloomGlassRenderer].
  final BloomGlassRenderer renderer;

  /// Returns the props sent to the native view.
  @visibleForTesting
  Map<String, Object?> debugProps() => pruneNulls({
        'title': title,
        'subtitle': subtitle,
        'icon': icon,
        'cornerRadius': cornerRadius,
        'tint': tint?.toARGB32(),
      });

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: renderer.resolveNative(androidPrefersFlutter: true)
            ? NativeViewHost(
                viewType: 'dev.bloom.native_ui/glass_panel',
                props: debugProps(),
              )
            : _FlutterGlassPanel(
                title: title,
                subtitle: subtitle,
                icon: icon,
                cornerRadius: cornerRadius,
                tint: tint,
              ),
      );
}

class _FlutterGlassPanel extends StatelessWidget {
  const _FlutterGlassPanel({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.cornerRadius,
    required this.tint,
  });

  final String? title;
  final String? subtitle;
  final String? icon;
  final double cornerRadius;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final palette = GlassPalette.of(context);
    final showIcon = icon != null && glassSymbolNames.contains(icon);
    return BloomLiquidGlass(
      borderRadius: cornerRadius,
      tint: tint,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          if (showIcon) ...[
            GlassSymbol(icon!, size: 28, color: palette.label),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Text(
                    title!,
                    style: TextStyle(
                      color: palette.label,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.none,
                    ),
                  ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: TextStyle(
                      color: palette.secondaryLabel,
                      fontSize: 15,
                      decoration: TextDecoration.none,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
