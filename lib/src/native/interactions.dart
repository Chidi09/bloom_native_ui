import 'package:flutter/foundation.dart';

import 'content.dart';
import 'controls.dart' show BloomNativeWritingToolsBehavior;
import 'node.dart';

/// A UTF-16 range in a native text view, matching UIKit's NSRange convention.
@immutable
class BloomNativeTextSelection {
  const BloomNativeTextSelection({
    required this.location,
    required this.length,
    required this.text,
  });

  final int location;
  final int length;
  final String text;
}

/// Additional text-system actions shown alongside UIKit's standard edit menu.
@immutable
class BloomNativeEditMenuAction {
  const BloomNativeEditMenuAction({
    required this.id,
    required this.title,
    this.systemImage,
  })  : assert(id != ''),
        assert(title != '');

  final String id;
  final String title;
  final String? systemImage;

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'systemImage': systemImage,
      };
}

enum BloomNativeDataDetector { link, phoneNumber, address, calendarEvent }

/// A platform-native text view backed by UIKit's UITextView.
class BloomNativeTextView extends BloomNativeNode {
  BloomNativeTextView({
    super.key,
    required String value,
    List<BloomNativeTextSpan>? spans,
    String? markdown,
    BloomNativeTextStyle style = BloomNativeTextStyle.body,
    bool editable = false,
    bool selectable = true,
    bool dataDetectorsEnabled = true,
    List<BloomNativeDataDetector> dataDetectors = const [
      BloomNativeDataDetector.link,
      BloomNativeDataDetector.phoneNumber,
    ],
    List<BloomNativeEditMenuAction> editMenuActions = const [],
    String? accessibilityLabel,
    BloomNativeWritingToolsBehavior writingToolsBehavior =
        BloomNativeWritingToolsBehavior.automatic,
    ValueChanged<String>? onChanged,
    ValueChanged<BloomNativeTextSelection>? onSelectionChanged,
    ValueChanged<List<BloomNativeTextSelection>>? onSelectionsChanged,
    ValueChanged<String>? onEditAction,
    ValueChanged<String>? onLinkTapped,
  }) : super(
          type: 'nativeTextView',
          props: {
            'value': value,
            if (spans != null)
              'spans': spans.map((item) => item.toMap()).toList(),
            if (markdown != null) 'markdown': markdown,
            'style': style.name,
            'editable': editable,
            'selectable': selectable,
            'dataDetectorsEnabled': dataDetectorsEnabled,
            'dataDetectors': dataDetectors.map((item) => item.name).toList(),
            'editMenuActions':
                editMenuActions.map((item) => item.toMap()).toList(),
            'accessibilityLabel': accessibilityLabel,
            'writingToolsBehavior': writingToolsBehavior.name,
          },
          events: {
            if (onChanged != null)
              'change': (event) {
                if (event is String) onChanged(event);
              },
            if (onSelectionChanged != null || onSelectionsChanged != null)
              'selection': (event) {
                final selections = _decodeSelections(event);
                if (selections.isNotEmpty) {
                  if (onSelectionChanged != null) {
                    onSelectionChanged(selections.first);
                  }
                  onSelectionsChanged?.call(selections);
                }
              },
            if (onEditAction != null)
              'editAction': (event) {
                if (event is String) onEditAction(event);
              },
            if (onLinkTapped != null)
              'link': (event) {
                if (event is String) onLinkTapped(event);
              },
          },
        ) {
    if (!editable &&
        !selectable &&
        dataDetectorsEnabled &&
        dataDetectors.isNotEmpty) {
      throw ArgumentError(
          'Disable data detectors when text is neither editable nor selectable.');
    }
    final actionIds = editMenuActions.map((action) => action.id).toSet();
    if (actionIds.length != editMenuActions.length ||
        editMenuActions
            .any((action) => action.id.isEmpty || action.title.isEmpty)) {
      throw ArgumentError(
          'Edit menu actions require unique, non-empty ids and titles.');
    }
  }

  BloomNativeTextView.rich({
    String? key,
    required List<BloomNativeTextSpan> spans,
    BloomNativeTextStyle style = BloomNativeTextStyle.body,
    bool editable = false,
    bool selectable = true,
    bool dataDetectorsEnabled = true,
    List<BloomNativeDataDetector> dataDetectors = const [
      BloomNativeDataDetector.link,
      BloomNativeDataDetector.phoneNumber,
    ],
    List<BloomNativeEditMenuAction> editMenuActions = const [],
    String? accessibilityLabel,
    BloomNativeWritingToolsBehavior writingToolsBehavior =
        BloomNativeWritingToolsBehavior.automatic,
    ValueChanged<String>? onChanged,
    ValueChanged<BloomNativeTextSelection>? onSelectionChanged,
    ValueChanged<List<BloomNativeTextSelection>>? onSelectionsChanged,
    ValueChanged<String>? onEditAction,
    ValueChanged<String>? onLinkTapped,
  }) : this(
          key: key,
          value: spans.map((s) => s.plainText).join(),
          spans: spans,
          style: style,
          editable: editable,
          selectable: selectable,
          dataDetectorsEnabled: dataDetectorsEnabled,
          dataDetectors: dataDetectors,
          editMenuActions: editMenuActions,
          accessibilityLabel: accessibilityLabel,
          onChanged: onChanged,
          onSelectionChanged: onSelectionChanged,
          onSelectionsChanged: onSelectionsChanged,
          onEditAction: onEditAction,
          onLinkTapped: onLinkTapped,
        );

  BloomNativeTextView.markdown({
    String? key,
    required String markdown,
    BloomNativeTextStyle style = BloomNativeTextStyle.body,
    bool editable = false,
    bool selectable = true,
    bool dataDetectorsEnabled = true,
    List<BloomNativeDataDetector> dataDetectors = const [
      BloomNativeDataDetector.link,
      BloomNativeDataDetector.phoneNumber,
    ],
    List<BloomNativeEditMenuAction> editMenuActions = const [],
    String? accessibilityLabel,
    BloomNativeWritingToolsBehavior writingToolsBehavior =
        BloomNativeWritingToolsBehavior.automatic,
    ValueChanged<String>? onChanged,
    ValueChanged<BloomNativeTextSelection>? onSelectionChanged,
    ValueChanged<List<BloomNativeTextSelection>>? onSelectionsChanged,
    ValueChanged<String>? onEditAction,
    ValueChanged<String>? onLinkTapped,
  }) : this(
          key: key,
          value: markdown,
          markdown: markdown,
          style: style,
          editable: editable,
          selectable: selectable,
          dataDetectorsEnabled: dataDetectorsEnabled,
          dataDetectors: dataDetectors,
          editMenuActions: editMenuActions,
          accessibilityLabel: accessibilityLabel,
          onChanged: onChanged,
          onSelectionChanged: onSelectionChanged,
          onSelectionsChanged: onSelectionsChanged,
          onEditAction: onEditAction,
          onLinkTapped: onLinkTapped,
        );
}

List<BloomNativeTextSelection> _decodeSelections(Object? event) {
  final rawRanges = event is List ? event : [event];
  return [
    for (final item in rawRanges)
      if (item is Map &&
          item['location'] is int &&
          item['length'] is int &&
          item['text'] is String)
        BloomNativeTextSelection(
          location: item['location'] as int,
          length: item['length'] as int,
          text: item['text'] as String,
        ),
  ];
}

enum BloomNativeMenuKeyModifier { command, shift, alternate, control }

/// A menu command rendered into an iPadOS system menu, with an optional key
/// equivalent such as `n` plus the Command modifier.
class BloomNativeMenuBarCommand extends BloomNativeNode {
  BloomNativeMenuBarCommand({
    required String id,
    required String title,
    String? systemImage,
    String? shortcut,
    Set<BloomNativeMenuKeyModifier> modifiers = const {
      BloomNativeMenuKeyModifier.command,
    },
    bool enabled = true,
    bool wantsPriorityOverSystemBehavior = false,
  }) : super(
          type: 'menuBarCommand',
          key: id,
          props: {
            'id': id,
            'title': title,
            'systemImage': systemImage,
            'shortcut': shortcut,
            'modifiers': modifiers.map((item) => item.name).toList(),
            'enabled': enabled,
            'priority': wantsPriorityOverSystemBehavior,
          },
        ) {
    if (id.isEmpty || title.isEmpty) {
      throw ArgumentError('Menu commands require non-empty ids and titles.');
    }
    if (shortcut != null && shortcut.isEmpty) {
      throw ArgumentError.value(
          shortcut, 'shortcut', 'Must not be empty when provided.');
    }
  }
}

class BloomNativeMenuBarMenu extends BloomNativeNode {
  BloomNativeMenuBarMenu({
    required String id,
    required String title,
    String? systemImage,
    required List<BloomNativeMenuBarCommand> commands,
  }) : super(
          type: 'menuBarMenu',
          key: id,
          props: {'id': id, 'title': title, 'systemImage': systemImage},
          children: commands,
        ) {
    if (id.isEmpty || title.isEmpty || commands.isEmpty) {
      throw ArgumentError(
          'Menu bar menus require an id, title, and at least one command.');
    }
    final ids = commands.map((command) => command.key).toSet();
    if (ids.length != commands.length) {
      throw ArgumentError('Menu command ids must be unique within each menu.');
    }
  }
}

/// Contributes real UIKit commands to the iPadOS main menu system. iPhone and
/// pre-iPadOS 26 runtimes do not display a simulated in-app substitute.
class BloomNativeMenuBar extends BloomNativeNode {
  BloomNativeMenuBar({
    super.key,
    required String namespace,
    required List<BloomNativeMenuBarMenu> menus,
    ValueChanged<String>? onCommand,
  }) : super(
          type: 'nativeMenuBar',
          props: {'namespace': namespace},
          children: menus,
          events: {
            if (onCommand != null)
              'command': (event) {
                if (event is String) onCommand(event);
              },
          },
        ) {
    if (namespace.isEmpty || menus.isEmpty) {
      throw ArgumentError(
          'A menu bar needs a namespace and at least one menu.');
    }
    final ids = menus.map((menu) => menu.key).toSet();
    if (ids.length != menus.length) {
      throw ArgumentError('Menu ids must be unique within a menu bar.');
    }
  }
}

/// Controls the application's status bar while this native content is visible.
/// The most recently activated wrapper wins across hosts. Removing the final
/// wrapper restores a visible status bar; the home indicator remains visible.
class BloomNativeStatusBar extends BloomNativeNode {
  BloomNativeStatusBar({
    super.key,
    required BloomNativeNode child,
    bool visible = true,
  }) : super(
          type: 'nativeStatusBar',
          props: {'visible': visible},
          slots: {'content': child},
        );
}

/// Preferences for the actual system chrome while native content is active.
/// Omitted preferences inherit the preceding active wrapper. iOS decides when
/// to hide the home indicator and can reveal it after user interaction.
class BloomNativeSystemUi extends BloomNativeNode {
  BloomNativeSystemUi({
    super.key,
    required BloomNativeNode child,
    bool? statusBarVisible,
    bool? homeIndicatorAutoHidden,
  }) : super(
          type: 'nativeStatusBar',
          props: {
            'visible': statusBarVisible,
            'homeIndicatorAutoHidden': homeIndicatorAutoHidden,
          },
          slots: {'content': child},
        );
}
