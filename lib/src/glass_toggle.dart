import 'package:flutter/widgets.dart';

import 'frosted_fallback.dart';
import 'native_host.dart';
import 'renderer.dart';

/// A controlled native toggle with a tappable Flutter fallback.
///
/// ```dart
/// BloomGlassToggle(label: 'Airplane mode', value: enabled,
///   onChanged: (next) => setState(() => enabled = next));
/// ```
class BloomGlassToggle extends StatelessWidget {
  /// Creates a toggle.
  const BloomGlassToggle({
    super.key,
    required this.label,
    required this.value,
    this.onChanged,
    this.enabled = true,
    this.height = 52,
    this.renderer = BloomGlassRenderer.auto,
  });

  /// Toggle label.
  final String label;

  /// Current controlled value.
  final bool value;

  /// Called with the newly selected value.
  final ValueChanged<bool>? onChanged;

  /// Whether the toggle can be changed.
  final bool enabled;

  /// Toggle height in logical pixels.
  final double? height;

  /// Selects native rendering or the Flutter fallback.
  final BloomGlassRenderer renderer;

  /// Returns the props sent to the native view.
  @visibleForTesting
  Map<String, Object?> debugProps() => {
        'label': label,
        'value': value,
        'enabled': enabled,
      };

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: renderer.resolveNative(androidPrefersFlutter: false)
            ? NativeViewHost(
                viewType: 'dev.bloom.native_ui/glass_toggle',
                props: debugProps(),
                onEvent: (name, payload) {
                  if (name == 'change' && payload is bool && enabled) {
                    onChanged?.call(payload);
                  }
                },
              )
            : Semantics(
                label: label,
                toggled: value,
                enabled: enabled,
                child: GestureDetector(
                  onTap: enabled ? () => onChanged?.call(!value) : null,
                  child: FrostedGlass(
                    borderRadius: 16,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(label),
                        Text(value ? 'On' : 'Off'),
                      ],
                    ),
                  ),
                ),
              ),
      );
}
