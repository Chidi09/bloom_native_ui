import 'package:flutter/widgets.dart';

import 'frosted_fallback.dart';
import 'native_host.dart';
import 'renderer.dart';

/// A native segmented selector with a Flutter fallback.
///
/// ```dart
/// BloomGlassSegmentedControl(
///   segments: const ['Day', 'Week'],
///   selectedIndex: selected,
///   onSelected: (index) => setState(() => selected = index),
/// );
/// ```
class BloomGlassSegmentedControl extends StatelessWidget {
  /// Creates a segmented selector.
  const BloomGlassSegmentedControl({
    super.key,
    required this.segments,
    required this.selectedIndex,
    this.onSelected,
    this.enabled = true,
    this.height = 44,
    this.renderer = BloomGlassRenderer.auto,
  });

  /// Segment labels.
  final List<String> segments;

  /// Index of the selected segment.
  final int selectedIndex;

  /// Called with the tapped segment index.
  final ValueChanged<int>? onSelected;

  /// Whether segments can be selected.
  final bool enabled;

  /// Selector height in logical pixels.
  final double? height;

  /// Selects native rendering or the Flutter fallback.
  final BloomGlassRenderer renderer;

  /// Returns the props sent to the native view.
  @visibleForTesting
  Map<String, Object?> debugProps() => {
        'segments': segments,
        'selectedIndex': selectedIndex,
        'enabled': enabled,
      };

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: renderer.resolveNative(androidPrefersFlutter: false)
            ? NativeViewHost(
                viewType: 'dev.bloom.native_ui/glass_segmented',
                props: debugProps(),
                onEvent: (name, payload) {
                  if (name == 'select' && payload is int && enabled) {
                    onSelected?.call(payload);
                  }
                },
              )
            : FrostedGlass(
                borderRadius: 16,
                child: Row(
                  children: [
                    for (var index = 0; index < segments.length; index++)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: index == selectedIndex,
                          enabled: enabled,
                          label: segments[index],
                          child: GestureDetector(
                            onTap:
                                enabled ? () => onSelected?.call(index) : null,
                            child: Center(
                              child: Text(
                                segments[index],
                                style: TextStyle(
                                  fontWeight: index == selectedIndex
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
      );
}
