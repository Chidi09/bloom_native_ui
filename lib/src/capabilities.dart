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

  /// Prepares the Flutter glass renderer (preloads its shaders).
  ///
  /// Call once before [runApp]; it never blocks the first frame.
  ///
  /// ```dart
  /// Future<void> main() async {
  ///   WidgetsFlutterBinding.ensureInitialized();
  ///   await BloomNativeUi.initialize();
  ///   runApp(BloomNativeUi.wrap(const MyApp()));
  /// }
  /// ```
  static Future<void> initialize() {
    WidgetsFlutterBinding.ensureInitialized();
    return LiquidGlassWidgets.initialize();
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
