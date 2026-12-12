import 'package:flutter/foundation.dart';

import 'node.dart';

enum BloomNativeTabRole { normal, search }

enum BloomNativeTabBarMinimizeBehavior {
  automatic,
  never,
  onScrollDown,
  onScrollUp,
}

enum BloomNativeTabSearchActivation { automatic, searchTabSelection }

/// Groups tabs in the sidebar-adaptable tab view on iOS 18 and later.
class BloomNativeTabSection extends BloomNativeNode {
  BloomNativeTabSection({
    super.key,
    required String title,
    required List<BloomNativeNode> tabs,
    bool customizable = true,
    String? customizationId,
  }) : super(
          type: 'tabSection',
          props: {
            'title': title,
            'customizationId': customizationId,
            'customizable': customizable,
          },
          children: tabs,
        ) {
    if (tabs.isEmpty) {
      throw ArgumentError('A tab section must contain at least one tab.');
    }
    if (customizationId != null && customizationId.trim().isEmpty) {
      throw ArgumentError.value(
          customizationId, 'customizationId', 'Must not be empty.');
    }
  }
}

enum BloomNativeToolbarRole { automatic, navigationStack, browser, editor }

enum BloomNativeSearchToolbarBehavior { automatic, minimize }

enum BloomNativeToolbarPlacement {
  automatic,
  leading,
  trailing,
  pinnedTrailing,
  principal,
  bottomBar,
}

/// iOS 27 `toolbarMinimizationBehavior(_:for: .navigationBar)`; ignored earlier.
enum BloomNativeToolbarMinimizeBehavior {
  automatic,
  never,
  onScrollDown,
  onScrollUp,
}

enum BloomNativeToolbarSpacerSizing { flexible, fixed }

/// Preferred visibility for a native navigation or tab bar.
enum BloomNativeBarVisibility { automatic, visible, hidden }

/// Preferred visibility of the native bar's system background, including
/// Liquid Glass backgrounds on iOS 26.
enum BloomNativeBarBackgroundVisibility { automatic, visible, hidden }

/// A toolbar group rendered at a native SwiftUI toolbar placement.
class BloomNativeToolbarGroup extends BloomNativeNode {
  BloomNativeToolbarGroup({
    super.key,
    required BloomNativeToolbarPlacement placement,
    BloomNativeBarBackgroundVisibility sharedBackgroundVisibility =
        BloomNativeBarBackgroundVisibility.automatic,
    int? visibilityPriority,
    required super.children,
  }) : super(type: 'toolbarGroup', props: {
          'placement': placement.name,
          'sharedBackgroundVisibility': sharedBackgroundVisibility.name,
          'visibilityPriority': visibilityPriority,
        });
}

/// Adds a native visual break between toolbar groups on iOS 26.
class BloomNativeToolbarSpacer extends BloomNativeNode {
  BloomNativeToolbarSpacer({
    super.key,
    BloomNativeToolbarSpacerSizing sizing =
        BloomNativeToolbarSpacerSizing.flexible,
  }) : super(type: 'toolbarSpacer', props: {'sizing': sizing.name});
}

/// A native NavigationStack whose path is a list of route identifiers.
/// [destinations] maps each route identifier to its rendered destination.
class BloomNativeNavigationStack extends BloomNativeNode {
  BloomNativeNavigationStack({
    super.key,
    required BloomNativeNode root,
    required Map<String, BloomNativeNode> destinations,
    List<String> path = const [],
    ValueChanged<List<String>>? onPathChanged,
    BloomNativeToolbarRole toolbarRole = BloomNativeToolbarRole.automatic,
  }) : super(
          type: 'navigationStack',
          props: {
            'path': path,
            'routes': destinations.keys.toList(),
            'toolbarRole': toolbarRole.name,
          },
          slots: {
            'root': root,
            for (final entry in destinations.entries)
              'route:${entry.key}': entry.value,
          },
          events: {
            if (onPathChanged != null)
              'path': (value) {
                if (value is List && value.every((item) => item is String)) {
                  onPathChanged(
                      List<String>.unmodifiable(value.cast<String>()));
                }
              },
          },
        ) {
    if (destinations.keys.any((route) => route.isEmpty) ||
        path.any((route) => !destinations.containsKey(route))) {
      throw ArgumentError('Navigation paths must reference known route ids.');
    }
  }
}

enum BloomNativeNavigationSplitVisibility {
  automatic,
  all,
  doubleColumn,
  detailOnly,
}

/// A native adaptive NavigationSplitView with an optional detail inspector.
class BloomNativeNavigationSplitView extends BloomNativeNode {
  BloomNativeNavigationSplitView({
    super.key,
    required BloomNativeNode sidebar,
    BloomNativeNode? content,
    required BloomNativeNode detail,
    BloomNativeNavigationSplitVisibility visibility =
        BloomNativeNavigationSplitVisibility.automatic,
    ValueChanged<String>? onVisibilityChanged,
    BloomNativeNode? inspector,
    bool inspectorPresented = false,
    ValueChanged<bool>? onInspectorPresentedChanged,
    double? sidebarWidth,
    double? inspectorWidth,
  }) : super(
          type: 'navigationSplitView',
          props: {
            'visibility': visibility.name,
            'inspectorPresented': inspectorPresented,
            'sidebarWidth': sidebarWidth,
            'inspectorWidth': inspectorWidth,
          },
          slots: {
            'sidebar': sidebar,
            if (content != null) 'content': content,
            'detail': detail,
            if (inspector != null) 'inspector': inspector,
          },
          events: {
            if (onVisibilityChanged != null)
              'visibility': (value) {
                if (value is String) onVisibilityChanged(value);
              },
            if (onInspectorPresentedChanged != null)
              'inspector': (value) {
                if (value is bool) onInspectorPresentedChanged(value);
              },
          },
        ) {
    if ((sidebarWidth != null &&
            (!sidebarWidth.isFinite || sidebarWidth <= 0)) ||
        (inspectorWidth != null &&
            (!inspectorWidth.isFinite || inspectorWidth <= 0))) {
      throw ArgumentError('Split view widths must be finite and positive.');
    }
  }
}
