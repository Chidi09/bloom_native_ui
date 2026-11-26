import 'package:flutter/widgets.dart';

import 'frosted_fallback.dart';
import 'native_host.dart';
import 'renderer.dart';

/// Visual style for [BloomGlassButton].
enum BloomGlassButtonStyle { glass, prominent, plain }

/// A button rendered in SwiftUI or Jetpack Compose when available.
///
/// ```dart
/// BloomGlassButton(label: 'Continue', onPressed: continueFlow);
/// ```
class BloomGlassButton extends StatelessWidget {
  /// Creates a native glass button.
  const BloomGlassButton({
    super.key,
    required this.label,
    this.icon,
    this.style = BloomGlassButtonStyle.glass,
    this.enabled = true,
    this.onPressed,
    this.height = 48,
    this.renderer = BloomGlassRenderer.auto,
  });

  /// Button label.
  final String label;

  /// SF Symbol name on iOS or Android icon table name.
  final String? icon;

  /// Button appearance.
  final BloomGlassButtonStyle style;

  /// Whether the button can be pressed.
  final bool enabled;

  /// Called when the button is pressed.
  final VoidCallback? onPressed;

  /// Button height in logical pixels.
  final double? height;

  /// Selects native rendering or the Flutter fallback.
  final BloomGlassRenderer renderer;

  /// Returns the props sent to the native view.
  @visibleForTesting
  Map<String, Object?> debugProps() => pruneNulls({
        'label': label,
        'icon': icon,
        'style': style.name,
        'enabled': enabled,
      });

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: renderer.resolveNative(androidPrefersFlutter: false)
            ? NativeViewHost(
                viewType: 'dev.bloom.native_ui/glass_button',
                props: debugProps(),
                onEvent: (name, payload) {
                  if (name == 'press' && payload == null && enabled) {
                    onPressed?.call();
                  }
                },
              )
            : Semantics(
                button: true,
                enabled: enabled,
                label: label,
                child: GestureDetector(
                  onTap: enabled ? onPressed : null,
                  child: FrostedGlass(
                    borderRadius: 16,
                    child: Text(label),
                  ),
                ),
              ),
      );
}
