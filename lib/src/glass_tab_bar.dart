import 'package:flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'native_host.dart';
import 'glass_symbols.dart';
import 'glass_palette.dart';
import 'renderer.dart';

/// One item in a [BloomGlassTabBar].
class BloomGlassTabItem {
  /// Creates a tab item.
  const BloomGlassTabItem({
    required this.id,
    required this.label,
    this.icon,
  });

  /// Stable identifier returned by the selection callback.
  final String id;

  /// Visible item label.
  final String label;

  /// SF Symbol name on iOS or Android icon table name.
  final String? icon;
}

/// A native tab bar with a Flutter fallback.
///
/// ```dart
/// BloomGlassTabBar(
///   items: const [BloomGlassTabItem(id: 'home', label: 'Home')],
///   selectedId: tab,
///   onSelected: (id) => setState(() => tab = id),
/// );
/// ```
class BloomGlassTabBar extends StatelessWidget {
  /// Creates a tab bar.
  const BloomGlassTabBar({
    super.key,
    required this.items,
    required this.selectedId,
    this.onSelected,
    this.height = 80,
    this.renderer = BloomGlassRenderer.auto,
  });

  /// Tabs to display.
  final List<BloomGlassTabItem> items;

  /// Currently selected tab identifier.
  final String? selectedId;

  /// Called with the tapped tab identifier.
  final ValueChanged<String>? onSelected;

  /// Height reserved for the tab bar in logical pixels.
  ///
  /// The visible bar is shorter: on iOS the selection lifts out of the bar
  /// while pressed, and needs the extra room above and below it.
  final double? height;

  /// Which renderer draws this widget; see [BloomGlassRenderer].
  final BloomGlassRenderer renderer;

  /// Returns the props sent to the native view.
  @visibleForTesting
  Map<String, Object?> debugProps() => pruneNulls({
        'items': [
          for (final item in items)
            pruneNulls({
              'id': item.id,
              'label': item.label,
              'icon': item.icon,
            }),
        ],
        'selectedId': selectedId,
      });

  @override
  Widget build(BuildContext context) {
    final activeId = items.any((item) => item.id == selectedId)
        ? selectedId
        : (items.isEmpty ? null : items.first.id);
    return SizedBox(
      height: height,
      child: renderer.resolveNative(androidPrefersFlutter: true)
          ? NativeViewHost(
              viewType: 'dev.bloom.native_ui/glass_tab_bar',
              props: debugProps(),
              onEvent: (name, payload) {
                if (name == 'select' && payload is String) {
                  onSelected?.call(payload);
                }
              },
            )
          : _FlutterGlassTabBar(
              items: items,
              selectedId: activeId,
              onSelected: onSelected,
              height: (height ?? 80) - 16,
            ),
    );
  }
}

class _FlutterGlassTabBar extends StatelessWidget {
  const _FlutterGlassTabBar({
    required this.items,
    required this.selectedId,
    required this.onSelected,
    required this.height,
  });

  final List<BloomGlassTabItem> items;
  final String? selectedId;
  final ValueChanged<String>? onSelected;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final palette = GlassPalette.of(context);
    final selected = items.indexWhere((item) => item.id == selectedId);
    return Center(
      child: GlassTabBar.bottom(
        tabs: [
          for (final item in items)
            GlassTab(
              label: item.label,
              icon: item.icon == null
                  ? null
                  : GlassSymbol(item.icon!, color: palette.secondaryLabel),
              activeIcon: item.icon == null
                  ? null
                  : GlassSymbol(item.icon!,
                      color: palette.accent, filled: true),
            ),
        ],
        selectedIndex: selected < 0 ? 0 : selected,
        onTabSelected: (index) => onSelected?.call(items[index].id),
        barHeight: height,
        horizontalPadding: 0,
        verticalPadding: 0,
        selectedIconColor: palette.accent,
        unselectedIconColor: palette.secondaryLabel,
        selectedLabelColor: palette.accent,
        unselectedLabelColor: palette.secondaryLabel,
      ),
    );
  }
}
