import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Widget, WidgetsFlutterBinding;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// Describes native view and glass support on the current platform.
///
/// ```dart
/// final capabilities = await BloomNativeUi.capabilities();
/// if (capabilities.nativeGlass) print('Native glass is available');
/// ```
class BloomNativeUiCapabilities {
  /// Creates a capabilities value.
  const BloomNativeUiCapabilities({
    required this.platform,
    required this.nativeViews,
    required this.nativeGlass,
    required this.osVersion,
  });

  /// The platform name, such as `ios`, `android`, or `unknown`.
  final String platform;

  /// Whether this platform can host native views.
  final bool nativeViews;

  /// Whether native system glass effects are available.
  final bool nativeGlass;

  /// The major OS version, or Android SDK level.
  final int osVersion;

  /// Creates capabilities from a platform channel map, tolerating bad values.
  factory BloomNativeUiCapabilities.fromMap(Map<Object?, Object?>? map) {
    final platformValue = map?['platform'];
    final viewsValue = map?['nativeViews'];
    final glassValue = map?['nativeGlass'];
    final versionValue = map?['osVersion'];
    return BloomNativeUiCapabilities(
      platform: platformValue is String ? platformValue : 'unknown',
      nativeViews: viewsValue is bool ? viewsValue : false,
      nativeGlass: glassValue is bool ? glassValue : false,
      osVersion: versionValue is int ? versionValue : 0,
    );
  }

  /// Capabilities returned when the native plugin is unavailable.
  static const unsupported = BloomNativeUiCapabilities(
    platform: 'unknown',
    nativeViews: false,
    nativeGlass: false,
    osVersion: 0,
  );
}

/// Controls native view use and reports platform capabilities.
abstract final class BloomNativeUi {
  static const MethodChannel _channel = MethodChannel('dev.bloom.native_ui');
  static Future<BloomNativeUiCapabilities>? _capabilitiesFuture;

  /// Prepares the Flutter glass renderer without blocking app startup.
  ///
  /// Call once before [runApp]; native views render immediately while optional
  /// Flutter glass shaders warm up asynchronously in the background. On iOS 26
  /// and later, where glass is drawn natively, the shaders are not preloaded:
  /// a Flutter glass widget that does mount still loads them on first use.
  static Future<void> initialize() {
    WidgetsFlutterBinding.ensureInitialized();
    unawaited(_initializeFlutterGlass());
    return Future<void>.value();
  }

  static Future<void> _initializeFlutterGlass() async {
    try {
      var warmUp = GlassWarmUpMode.auto;
      if (isNativeSupported) {
        final caps = await capabilities();
        if (caps.platform == 'ios' && caps.nativeGlass && useNativeViews) {
          warmUp = GlassWarmUpMode.never;
        }
      }
      await LiquidGlassWidgets.initialize(warmUpMode: warmUp);
    } catch (_) {
      // Warm-up is best effort; glass widgets load their shaders on mount.
    }
  }

  /// Pre-warms and caches the leading bytes of [urls] on the native video
  /// engine so playback starts immediately when a [BloomNativeVideo] mounts.
  ///
  /// Android only for now: on iOS this call does nothing and playback streams
  /// as usual.
  static Future<void> preloadVideos(List<Uri> urls) async {
    if (urls.isEmpty || kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('preloadVideos', {
        'urls': [for (final u in urls) u.toString()],
      });
    } on MissingPluginException {
      // Safe no-op in widget tests or unsupported platforms.
    } on PlatformException {
      // Best-effort preload; playback still streams normally.
    }
  }

  /// Wraps the app so glass panels and tab bars get the full blur and
  /// refraction instead of the flat fallback. Put it around the root widget.
  static Widget wrap(Widget app) => LiquidGlassWidgets.wrap(child: app);

  /// Set false in widget tests or to force the Flutter fallback everywhere.
  static bool useNativeViews = true;

  /// Whether native platform views can be used on this target.
  static bool get isNativeSupported =>
      useNativeViews &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  /// Returns native capabilities, caching the first result.
  static Future<BloomNativeUiCapabilities> capabilities() {
    return _capabilitiesFuture ??= _loadCapabilities();
  }

  static Future<BloomNativeUiCapabilities> _loadCapabilities() async {
    try {
      final result = await _channel.invokeMapMethod<Object?, Object?>(
        'capabilities',
      );
      return BloomNativeUiCapabilities.fromMap(result);
    } on MissingPluginException {
      return BloomNativeUiCapabilities.unsupported;
    } on PlatformException {
      return BloomNativeUiCapabilities.unsupported;
    } catch (_) {
      return BloomNativeUiCapabilities.unsupported;
    }
  }

  /// Clears the cached result for tests.
  @visibleForTesting
  static void resetCapabilitiesCache() {
    _capabilitiesFuture = null;
  }
}
