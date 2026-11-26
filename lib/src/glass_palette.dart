import 'package:flutter/widgets.dart';

/// Foreground colors for content drawn on glass, following the system
/// light/dark appearance.
class GlassPalette {
  const GlassPalette._({
    required this.label,
    required this.secondaryLabel,
    required this.accent,
    required this.dark,
  });

  /// Primary text and icon color.
  final Color label;

  /// Secondary, de-emphasised text color.
  final Color secondaryLabel;

  /// Selection and tint accent (the iOS system blue).
  final Color accent;

  /// Whether the dark appearance is active.
  final bool dark;

  /// Palette for the current platform brightness.
  static GlassPalette of(BuildContext context) {
    final dark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    return dark ? _dark : _light;
  }

  static const _light = GlassPalette._(
    label: Color(0xFF111114),
    secondaryLabel: Color(0xA0111114),
    accent: Color(0xFF007AFF),
    dark: false,
  );

  static const _dark = GlassPalette._(
    label: Color(0xFFFFFFFF),
    secondaryLabel: Color(0xB3FFFFFF),
    accent: Color(0xFF0A84FF),
    dark: true,
  );
}
