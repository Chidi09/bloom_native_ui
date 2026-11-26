import 'package:flutter/foundation.dart';

import 'capabilities.dart';

/// Chooses whether a glass widget is drawn by a native platform view or by
/// Flutter.
enum BloomGlassRenderer {
  /// Picks the best renderer for the platform. This is the default.
  ///
  /// On iOS every widget is a real SwiftUI view (Liquid Glass on iOS 26).
  /// On Android the panel and tab bar use the Flutter renderer, because
  /// Material 3 has no glass, while buttons, toggles and segmented controls
  /// are real Jetpack Compose. Web and desktop use the Flutter renderer.
  auto,

  /// Always a native SwiftUI or Jetpack Compose view. Falls back to the
  /// Flutter renderer where native views are unavailable.
  native,

  /// Always drawn by Flutter, using a Liquid Glass refraction shader on
  /// Impeller. It samples the live Flutter content behind it on every
  /// platform, but it approximates the system look rather than being it.
  flutter,
}

/// Resolves a [BloomGlassRenderer] to "use the native view?".
extension BloomGlassRendererResolution on BloomGlassRenderer {
  /// Whether this widget should be a native platform view right now.
  ///
  /// [androidPrefersFlutter] is true for floating glass chrome (panel, tab
  /// bar), which looks better as Flutter glass than as Compose on Android.
  bool resolveNative({required bool androidPrefersFlutter}) {
    if (!BloomNativeUi.isNativeSupported) return false;
    switch (this) {
      case BloomGlassRenderer.native:
        return true;
      case BloomGlassRenderer.flutter:
        return false;
      case BloomGlassRenderer.auto:
        return defaultTargetPlatform == TargetPlatform.iOS ||
            !androidPrefersFlutter;
    }
  }
}
