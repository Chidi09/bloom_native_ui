import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'navigation.dart';
import 'node.dart';

/// One selectable filter in a native search field's scope picker.
class BloomNativeSearchScope {
  const BloomNativeSearchScope({required this.id, required this.label});

  final String id;
  final String label;
}

/// A native search suggestion. Choosing it completes the search with [query].
class BloomNativeSearchSuggestion extends BloomNativeNode {
  BloomNativeSearchSuggestion({
    String? key,
    required String query,
    required BloomNativeNode child,
  }) : super(
          type: 'searchSuggestion',
          key: key ?? query,
          props: {'query': query},
          slots: {'content': child},
        ) {
    if (query.isEmpty) {
      throw ArgumentError.value(query, 'query', 'Must not be empty.');
    }
  }
}

class _BloomNativeSearchSuggestions extends BloomNativeNode {
  _BloomNativeSearchSuggestions(List<BloomNativeSearchSuggestion> suggestions)
      : super(type: 'searchSuggestions', children: suggestions) {
    if (suggestions.isEmpty) {
      throw ArgumentError('Search suggestions must not be empty.');
    }
  }
}

class BloomNativeNavigation extends BloomNativeNode {
  BloomNativeNavigation({
    super.key,
    required String title,
    String? subtitle,
    required BloomNativeNode child,
    BloomNativeNode? leading,
    BloomNativeNode? trailing,
    BloomNativeNode? bottomBar,
    List<BloomNativeNode> toolbarItems = const [],
    List<BloomNativeNode> titleMenuItems = const [],
    bool largeTitle = true,
    String? searchText,
    String searchPrompt = 'Search',
    List<BloomNativeSearchSuggestion> searchSuggestions = const [],
    List<BloomNativeSearchScope> searchScopes = const [],
    String? searchScope,
    bool? searchPresented,
    bool? searchFocused,
    BloomNativeSearchToolbarBehavior searchToolbarBehavior =
        BloomNativeSearchToolbarBehavior.automatic,
    BloomNativeToolbarRole toolbarRole = BloomNativeToolbarRole.automatic,
    BloomNativeBarVisibility toolbarVisibility =
        BloomNativeBarVisibility.automatic,
    BloomNativeBarBackgroundVisibility toolbarBackgroundVisibility =
        BloomNativeBarBackgroundVisibility.automatic,
    BloomNativeToolbarMinimizeBehavior toolbarMinimizeBehavior =
        BloomNativeToolbarMinimizeBehavior.automatic,
    ValueChanged<String>? onSearchChanged,
    ValueChanged<String>? onSearchSubmitted,
    ValueChanged<String>? onSearchScopeChanged,
    ValueChanged<bool>? onSearchPresentedChanged,
    ValueChanged<bool>? onSearchFocusChanged,
    VoidCallback? onSearchCancelled,
  }) : super(
            type: 'navigation',
            props: {
              'title': title,
              'subtitle': subtitle,
              'largeTitle': largeTitle,
              'searchText': searchText,
              'searchPrompt': searchPrompt,
              'searchScopes': [
                for (final scope in searchScopes)
                  {'id': scope.id, 'label': scope.label},
              ],
              'searchScope': searchScope,
              'searchPresented': searchPresented,
              'searchFocused': searchFocused,
              'searchToolbarBehavior': searchToolbarBehavior.name,
              'toolbarRole': toolbarRole.name,
              'toolbarVisibility': toolbarVisibility.name,
              'toolbarBackgroundVisibility': toolbarBackgroundVisibility.name,
              'toolbarMinimizeBehavior': toolbarMinimizeBehavior.name,
            },
            slots: {
              'content': child,
              if (leading != null) 'leading': leading,
              if (trailing != null) 'trailing': trailing,
              if (bottomBar != null) 'bottomBar': bottomBar,
              if (titleMenuItems.isNotEmpty)
                'titleMenu': BloomNativeTitleMenuItems(titleMenuItems),
              if (searchSuggestions.isNotEmpty)
                'searchSuggestions':
                    _BloomNativeSearchSuggestions(searchSuggestions),
            },
            children: toolbarItems,
            events: {
              if (onSearchChanged != null)
                'search': (v) {
                  if (v is String) onSearchChanged(v);
                },
              if (onSearchSubmitted != null)
                'searchSubmit': (v) {
                  if (v is String) onSearchSubmitted(v);
                },
              if (onSearchScopeChanged != null)
                'searchScope': (v) {
                  if (v is String &&
                      searchScopes.any((scope) => scope.id == v)) {
                    onSearchScopeChanged(v);
                  }
                },
              if (onSearchPresentedChanged != null)
                'searchPresented': (v) {
                  if (v is bool) onSearchPresentedChanged(v);
                },
              if (onSearchFocusChanged != null)
                'searchFocused': (v) {
                  if (v is bool) onSearchFocusChanged(v);
                },
              if (onSearchCancelled != null)
                'searchCancelled': (v) {
                  if (v == null) onSearchCancelled();
                },
            }) {
    for (final scope in searchScopes) {
      if (scope.id.isEmpty) {
        throw ArgumentError.value(
            scope.id, 'searchScopes.id', 'Must not be empty.');
      }
      if (scope.label.isEmpty) {
        throw ArgumentError.value(
            scope.label, 'searchScopes.label', 'Must not be empty.');
      }
    }
    final scopeIds = searchScopes.map((scope) => scope.id).toSet();
    if (scopeIds.length != searchScopes.length) {
      throw ArgumentError('Search scope ids must be unique.');
    }
    if (searchScope != null && !scopeIds.contains(searchScope)) {
      throw ArgumentError.value(searchScope, 'searchScope',
          'Must match one of the configured scopes.');
    }
  }
}

/// Native menu actions attached to a navigation title on iOS and iPadOS.
///
/// Use buttons, dividers, sections, or pickers as children. This is rendered
/// with SwiftUI's `toolbarTitleMenu` so the system supplies the title menu
/// interaction and appearance.
class BloomNativeTitleMenuItems extends BloomNativeNode {
  BloomNativeTitleMenuItems(List<BloomNativeNode> items)
      : super(type: 'titleMenuItems', children: items) {
    if (items.isEmpty) {
      throw ArgumentError('A title menu must contain at least one item.');
    }
  }
}

class BloomNativeNavigationLink extends BloomNativeNode {
  BloomNativeNavigationLink({
    super.key,
    required BloomNativeNode label,
    required BloomNativeNode destination,
    String? routeId,
  }) : super(
          type: 'navigationLink',
          props: {'value': routeId},
          slots: {'label': label, 'destination': destination},
        ) {
    if (routeId != null && routeId.isEmpty) {
      throw ArgumentError.value(routeId, 'routeId', 'Must not be empty.');
    }
  }
}

class BloomNativeTab extends BloomNativeNode {
  BloomNativeTab({
    required String id,
    required String label,
    String? icon,
    int badge = 0,
    BloomNativeTabRole role = BloomNativeTabRole.normal,
    bool customizable = true,
    required BloomNativeNode child,
  }) : super(type: 'tab', key: id, props: {
          'value': id,
          'label': label,
          'icon': icon,
          'badge': badge,
          'role': role.name,
          'customizable': customizable,
        }, slots: {
          'content': child
        });
}

/// How compact Android screens draw the tab bar. iOS always uses the system
/// tab bar, and wide Android screens use a navigation rail.
enum BloomNativeAndroidTabBarStyle {
  /// A flat rounded capsule with icon-over-label tabs and a soft pill behind
  /// the selected tab, as in Samsung One UI. A search-role tab becomes a round
  /// button beside it.
  capsule,

  /// The Material 3 Expressive `HorizontalFloatingToolbar`.
  floatingToolbar,
}

class BloomNativeTabs extends BloomNativeNode {
  BloomNativeTabs({
    super.key,
    required String selectedId,
    required List<BloomNativeNode> tabs,
    ValueChanged<String>? onSelected,
    BloomNativeTabBarMinimizeBehavior minimizeBehavior =
        BloomNativeTabBarMinimizeBehavior.automatic,
    BloomNativeTabSearchActivation searchActivation =
        BloomNativeTabSearchActivation.automatic,
    BloomNativeNode? bottomAccessory,
    BloomNativeNode? inlineAccessory,
    BloomNativeNode? sidebarHeader,
    BloomNativeNode? sidebarFooter,
    BloomNativeNode? sidebarBottomBar,
    bool sidebarAdaptable = false,
    String? customizationKey,
    BloomNativeBarVisibility tabBarVisibility =
        BloomNativeBarVisibility.automatic,
    BloomNativeBarBackgroundVisibility tabBarBackgroundVisibility =
        BloomNativeBarBackgroundVisibility.automatic,
    BloomNativeAndroidTabBarStyle androidTabBarStyle =
        BloomNativeAndroidTabBarStyle.capsule,
  }) : super(
            type: 'tabs',
            props: {
              'value': selectedId,
              'minimizeBehavior': minimizeBehavior.name,
              'searchActivation': searchActivation.name,
              'sidebarAdaptable': sidebarAdaptable,
              'customizationKey': customizationKey,
              'tabBarVisibility': tabBarVisibility.name,
              'tabBarBackgroundVisibility': tabBarBackgroundVisibility.name,
              'androidTabBarStyle': androidTabBarStyle.name,
            },
            slots: {
              if (bottomAccessory != null) 'bottomAccessory': bottomAccessory,
              if (inlineAccessory != null) 'inlineAccessory': inlineAccessory,
              if (sidebarHeader != null) 'sidebarHeader': sidebarHeader,
              if (sidebarFooter != null) 'sidebarFooter': sidebarFooter,
              if (sidebarBottomBar != null)
                'sidebarBottomBar': sidebarBottomBar,
            },
            children: tabs,
            events: {
              if (onSelected != null)
                'select': (v) {
                  if (v is String) onSelected(v);
                }
            }) {
    final tabNodes = tabs.expand((node) =>
        node.type == 'tabSection' ? node.children : <BloomNativeNode>[node]);
    final ids = tabNodes.map((tab) => tab.key).toSet();
    if (tabs.isEmpty ||
        ids.length != tabNodes.length ||
        tabNodes.any((tab) => tab.type != 'tab' || tab.key == null) ||
        !ids.contains(selectedId)) {
      throw ArgumentError('Tabs require unique ids and a valid selectedId.');
    }
    if (customizationKey != null && customizationKey.trim().isEmpty) {
      throw ArgumentError.value(
          customizationKey, 'customizationKey', 'Must not be empty.');
    }
    if (customizationKey != null && !sidebarAdaptable) {
      throw ArgumentError('A customizationKey requires sidebarAdaptable tabs.');
    }
    if (sidebarAdaptable) {
      final customizationIds = <String>[
        for (final tab in tabNodes)
          if (tab.props['customizable'] != false) tab.key!,
        for (final section in tabs)
          if (section.type == 'tabSection' &&
              section.props['customizable'] != false &&
              section.props['customizationId'] is String)
            section.props['customizationId'] as String,
      ];
      if (customizationIds.toSet().length != customizationIds.length) {
        throw ArgumentError('Customizable tab and section ids must be unique.');
      }
    }
  }
}

enum BloomNativePresentationStyle { sheet, fullScreen, popover }

/// A native sheet detent. Fractions are in the inclusive range 0 to 1;
/// heights are points. `medium` and `large` use system detents.
class BloomNativePresentationDetent {
  const BloomNativePresentationDetent._(this.type, [this.value]);

  const BloomNativePresentationDetent.medium() : this._('medium');
  const BloomNativePresentationDetent.large() : this._('large');

  factory BloomNativePresentationDetent.fraction(double value) {
    if (!value.isFinite || value <= 0 || value > 1) {
      throw ArgumentError.value(
          value, 'value', 'Must be greater than 0 and at most 1.');
    }
    return BloomNativePresentationDetent._('fraction', value);
  }

  factory BloomNativePresentationDetent.height(double value) {
    if (!value.isFinite || value <= 0) {
      throw ArgumentError.value(value, 'value', 'Must be finite and positive.');
    }
    return BloomNativePresentationDetent._('height', value);
  }

  final String type;
  final double? value;

  Map<String, Object?> toMap() => {'type': type, 'value': value};

  static BloomNativePresentationDetent? fromValue(Object? value) {
    if (value is! Map || value['type'] is! String) return null;
    final type = value['type'] as String;
    final amount = value['value'];
    switch (type) {
      case 'medium':
        return const BloomNativePresentationDetent.medium();
      case 'large':
        return const BloomNativePresentationDetent.large();
      case 'fraction':
        return amount is num
            ? BloomNativePresentationDetent.fraction(amount.toDouble())
            : null;
      case 'height':
        return amount is num
            ? BloomNativePresentationDetent.height(amount.toDouble())
            : null;
      default:
        return null;
    }
  }
}

enum BloomNativePresentationBackground {
  automatic,
  clear,
  ultraThinMaterial,
  thinMaterial,
  regularMaterial,
  thickMaterial,
  ultraThickMaterial,
}

enum BloomNativePresentationBackgroundInteraction {
  automatic,
  disabled,
  enabled
}

enum BloomNativeCompactPresentationAdaptation {
  automatic,
  none,
  sheet,
  popover,
  fullScreenCover
}

enum BloomNativePresentationSizing { automatic, form, page, fitted }

class BloomNativePresentation extends BloomNativeNode {
  /// Presents native [content] from [child]. Update [isPresented] in [onDismiss].
  BloomNativePresentation({
    super.key,
    required BloomNativeNode child,
    required BloomNativeNode content,
    required bool isPresented,
    required VoidCallback onDismiss,
    BloomNativePresentationStyle style = BloomNativePresentationStyle.sheet,
    bool mediumDetent = true,
    bool largeDetent = true,
    bool showDragIndicator = true,
    bool dismissible = true,
    List<BloomNativePresentationDetent>? detents,
    BloomNativePresentationDetent? selectedDetent,
    ValueChanged<BloomNativePresentationDetent>? onSelectedDetentChanged,
    double? cornerRadius,
    BloomNativePresentationBackground background =
        BloomNativePresentationBackground.automatic,
    Color? backgroundColor,
    BloomNativePresentationBackgroundInteraction backgroundInteraction =
        BloomNativePresentationBackgroundInteraction.automatic,
    BloomNativeCompactPresentationAdaptation compactAdaptation =
        BloomNativeCompactPresentationAdaptation.automatic,
    BloomNativePresentationSizing sizing =
        BloomNativePresentationSizing.automatic,
  }) : super(type: 'presentation', props: {
          'presented': isPresented,
          'style': style.name,
          'mediumDetent': mediumDetent,
          'largeDetent': largeDetent,
          'showDragIndicator': showDragIndicator,
          'dismissible': dismissible,
          'detents': detents?.map((detent) => detent.toMap()).toList(),
          'selectedDetent': selectedDetent?.toMap(),
          'cornerRadius': cornerRadius,
          'background': background.name,
          'backgroundColor': backgroundColor?.toARGB32(),
          'backgroundInteraction': backgroundInteraction.name,
          'compactAdaptation': compactAdaptation.name,
          'sizing': sizing.name,
        }, slots: {
          'content': child,
          'presented': content
        }, events: {
          'dismiss': (_) => onDismiss(),
          if (onSelectedDetentChanged != null)
            'detent': (value) {
              final detent = BloomNativePresentationDetent.fromValue(value);
              if (detent != null) onSelectedDetentChanged(detent);
            }
        }) {
    final effectiveDetents = detents ??
        [
          if (mediumDetent) const BloomNativePresentationDetent.medium(),
          if (largeDetent) const BloomNativePresentationDetent.large(),
        ];
    if (effectiveDetents.isEmpty) {
      throw ArgumentError('At least one sheet detent must be enabled.');
    }
    if (effectiveDetents
            .map((detent) => '${detent.type}:${detent.value}')
            .toSet()
            .length !=
        effectiveDetents.length) {
      throw ArgumentError('Presentation detents must be unique.');
    }
    if (selectedDetent != null &&
        !effectiveDetents.any((detent) =>
            detent.type == selectedDetent.type &&
            detent.value == selectedDetent.value)) {
      throw ArgumentError('selectedDetent must be included in detents.');
    }
    if (cornerRadius != null && (!cornerRadius.isFinite || cornerRadius < 0)) {
      throw ArgumentError.value(
          cornerRadius, 'cornerRadius', 'Must be finite and non-negative.');
    }
  }
}

class BloomNativeAlert extends BloomNativeNode {
  /// Actions use [BloomNativeButtonRole] and ordinary native button callbacks.
  BloomNativeAlert({
    super.key,
    required BloomNativeNode child,
    required String title,
    String? message,
    required bool isPresented,
    required VoidCallback onDismiss,
    required List<BloomNativeNode> actions,
    bool confirmationDialog = false,
  }) : super(
            type: 'alert',
            props: {
              'title': title,
              'message': message,
              'presented': isPresented,
              'confirmationDialog': confirmationDialog,
            },
            slots: {'content': child},
            children: actions,
            events: {'dismiss': (_) => onDismiss()});
}
