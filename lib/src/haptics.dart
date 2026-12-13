import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A haptic from the platform's own feedback vocabulary.
///
/// | Haptic | iOS | Android |
/// | --- | --- | --- |
/// | [tap] | light impact | `CONTEXT_CLICK` |
/// | [selection] | selection changed | `SEGMENT_TICK` (API 34+), else `CLOCK_TICK` |
/// | [toggleOn], [toggleOff] | selection changed | `TOGGLE_ON` / `TOGGLE_OFF` (API 34+), else `CLOCK_TICK` |
/// | [confirm] | success notification | `CONFIRM` (API 30+), else `CONTEXT_CLICK` |
/// | [reject] | error notification | `REJECT` (API 30+), else `LONG_PRESS` |
/// | [longPress] | medium impact | `LONG_PRESS` |
enum BloomHaptic { tap, selection, toggleOn, toggleOff, confirm, reject, longPress }

/// Plays native haptics without a platform view.
///
/// Usable from any Flutter widget. iOS keeps its feedback generators alive
/// between calls; Android plays through the activity window and honors the
/// user's touch-feedback setting.
///
/// ```dart
/// onPressed: () => BloomNativeHaptics.play(BloomHaptic.confirm),
/// ```
abstract final class BloomNativeHaptics {
  static const MethodChannel _channel = MethodChannel('dev.bloom.native_ui');

  /// Plays [haptic]. Does nothing on web, desktop, or in widget tests.
  static Future<void> play(BloomHaptic haptic) async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.iOS &&
            defaultTargetPlatform != TargetPlatform.android)) {
      return;
    }
    try {
      await _channel.invokeMethod<void>('haptic', {'kind': haptic.name});
    } on MissingPluginException {
      // No plugin in widget tests or unsupported embedders.
    } on PlatformException {
      // Haptics are best effort.
    }
  }
}
