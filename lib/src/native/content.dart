import 'package:flutter/painting.dart';
import 'package:flutter/foundation.dart';

import 'node.dart';
import 'components.dart' show BloomNativeAvailabilityIssue;

enum BloomNativeAccessibilityChildren { combine, contain, ignore }

enum BloomNativeAccessibilityTrait {
  button,
  header,
  selected,
  link,
  image,
  staticText
}

enum BloomNativeAccessibilityAdjustment { increment, decrement }

class BloomNativeAccessibilityAction {
  const BloomNativeAccessibilityAction({
    required this.id,
    required this.label,
    required this.onPressed,
  });
  final String id;
  final String label;
  final VoidCallback onPressed;
}

/// Semantic system typography; responds to the user's Dynamic Type setting.
enum BloomNativeTextStyle {
  largeTitle,
  title,
  title2,
  title3,
  headline,
  subheadline,
  body,
  callout,
  footnote,
  caption,
  caption2,
}

/// A styled segment of text, supporting font styles, decoration, colors, and links.
/// Can contain nested child spans which inherit its properties.
@immutable
class BloomNativeTextSpan {
  const BloomNativeTextSpan({
    this.text,
    this.children,
    this.style,
    this.bold,
    this.italic,
    this.underline,
    this.strikethrough,
    this.color,
    this.backgroundColor,
    this.link,
  });

  final String? text;
  final List<BloomNativeTextSpan>? children;
  final BloomNativeTextStyle? style;
  final bool? bold;
  final bool? italic;
  final bool? underline;
  final bool? strikethrough;
  final Color? color;
  final Color? backgroundColor;
  final String? link;

  String get plainText {
    final buffer = StringBuffer();
    if (text != null) buffer.write(text);
    if (children != null) {
      for (final child in children!) {
        buffer.write(child.plainText);
      }
    }
    return buffer.toString();
  }

  Map<String, dynamic> toMap() => {
        if (text != null) 'text': text,
        if (children != null && children!.isNotEmpty)
          'children': children!.map((child) => child.toMap()).toList(),
        if (style != null) 'style': style!.name,
        if (bold != null) 'bold': bold,
        if (italic != null) 'italic': italic,
        if (underline != null) 'underline': underline,
        if (strikethrough != null) 'strikethrough': strikethrough,
        if (color != null) 'color': color!.toARGB32(),
        if (backgroundColor != null)
          'backgroundColor': backgroundColor!.toARGB32(),
        if (link != null) 'link': link,
      };
}

class BloomNativeText extends BloomNativeNode {
  BloomNativeText(
    String text, {
    super.key,
    BloomNativeTextStyle style = BloomNativeTextStyle.body,
    bool bold = false,
    bool secondary = false,
    Color? color,
    int? maxLines,
  }) : super(type: 'text', props: {
          'text': text,
          'style': style.name,
          'bold': bold,
          'secondary': secondary,
          'color': color?.toARGB32(),
          'maxLines': maxLines,
        });

  BloomNativeText.rich(
    List<BloomNativeTextSpan> spans, {
    super.key,
    BloomNativeTextStyle style = BloomNativeTextStyle.body,
    bool secondary = false,
    Color? color,
    int? maxLines,
  }) : super(type: 'text', props: {
          'text': spans.map((s) => s.plainText).join(),
          'spans': spans.map((s) => s.toMap()).toList(),
          'style': style.name,
          'secondary': secondary,
          'color': color?.toARGB32(),
          'maxLines': maxLines,
        });

  BloomNativeText.markdown(
    String markdown, {
    super.key,
    BloomNativeTextStyle style = BloomNativeTextStyle.body,
    bool secondary = false,
    Color? color,
    int? maxLines,
  }) : super(type: 'text', props: {
          'text': markdown,
          'markdown': markdown,
          'style': style.name,
          'secondary': secondary,
          'color': color?.toARGB32(),
          'maxLines': maxLines,
        });
}

class BloomNativeSymbol extends BloomNativeNode {
  BloomNativeSymbol(
    String name, {
    super.key,
    double size = 24,
    Color? color,
    String? accessibilityLabel,
  }) : super(type: 'symbol', props: {
          'name': name,
          'size': size,
          'color': color?.toARGB32(),
          'accessibilityLabel': accessibilityLabel,
        });
}

class BloomNativeColumn extends BloomNativeNode {
  BloomNativeColumn({
    super.key,
    double spacing = 12,
    BloomNativeAlignment alignment = BloomNativeAlignment.leading,
    required super.children,
  }) : super(
            type: 'column',
            props: {'spacing': spacing, 'alignment': alignment.name});
}

class BloomNativeRow extends BloomNativeNode {
  BloomNativeRow({
    super.key,
    double spacing = 12,
    required super.children,
  }) : super(type: 'row', props: {'spacing': spacing});
}

class BloomNativeStack extends BloomNativeNode {
  BloomNativeStack({
    super.key,
    String alignment = 'center',
    required super.children,
  }) : super(
          type: 'stack',
          props: {
            if (alignment != 'center') 'alignment': alignment,
          },
        );
}

class BloomNativeSpacer extends BloomNativeNode {
  BloomNativeSpacer({super.key, double? minLength})
      : super(type: 'spacer', props: {'minLength': minLength});
}

class BloomNativeDivider extends BloomNativeNode {
  BloomNativeDivider({super.key}) : super(type: 'divider');
}

class BloomNativeScrollView extends BloomNativeNode {
  BloomNativeScrollView({
    super.key,
    required BloomNativeNode child,
    BloomNativeAxis axis = BloomNativeAxis.vertical,
    bool showsIndicators = true,
    String? targetId,
    BloomNativeScrollTargetBehavior targetBehavior =
        BloomNativeScrollTargetBehavior.none,
    BloomNativeScrollAnchor? anchor,
    ValueChanged<String?>? onTargetChanged,
  }) : super(type: 'scroll', props: {
          'axis': axis.name,
          'showsIndicators': showsIndicators,
          'targetId': targetId,
          'targetBehavior': targetBehavior.name,
          'anchor': anchor?.name,
        }, slots: {
          'content': child
        }, events: {
          if (onTargetChanged != null)
            'target': (value) {
              if (value == null || value is String) {
                onTargetChanged(value as String?);
              }
            },
        }) {
    if (targetId != null && targetId.isEmpty) {
      throw ArgumentError.value(targetId, 'targetId', 'Must not be empty.');
    }
    _validateScrollTargetIds(child);
  }
}

void _validateScrollTargetIds(BloomNativeNode root) {
  final ids = <String>{};
  void visit(BloomNativeNode node) {
    if (node.type == 'scroll') return;
    if (node.type == 'scrollTarget') {
      final id = node.props['targetId'] as String;
      if (!ids.add(id)) {
        throw ArgumentError('Duplicate native scroll target ID "$id".');
      }
    }
    for (final child in node.children) {
      visit(child);
    }
    for (final child in node.slots.values) {
      visit(child);
    }
  }

  visit(root);
}

/// Native scroll snapping. Targets are declared with [BloomNativeScrollTarget].
enum BloomNativeScrollTargetBehavior { none, paging, viewAligned }

/// Anchor used when a native scroll target is brought into view.
enum BloomNativeScrollAnchor { leading, center, trailing, top, bottom }

/// Marks a child as a native scroll target and optionally reports visibility.
///
/// Use this inside a [BloomNativeScrollView] when setting [targetId] or a
/// snapping behavior. Visibility callbacks use SwiftUI's iOS 18 API and are
/// ignored on earlier iOS versions.
class BloomNativeScrollTarget extends BloomNativeNode {
  BloomNativeScrollTarget({
    super.key,
    required String id,
    required BloomNativeNode child,
    double visibilityThreshold = 0.5,
    ValueChanged<bool>? onVisibilityChanged,
  }) : super(
          type: 'scrollTarget',
          props: {'targetId': id, 'visibilityThreshold': visibilityThreshold},
          slots: {'content': child},
          events: {
            if (onVisibilityChanged != null)
              'visibility': (value) {
                if (value is bool) onVisibilityChanged(value);
              },
          },
        ) {
    if (id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'Must not be empty.');
    }
    if (!visibilityThreshold.isFinite ||
        visibilityThreshold < 0 ||
        visibilityThreshold > 1) {
      throw ArgumentError.value(
          visibilityThreshold, 'visibilityThreshold', 'Must be in [0, 1].');
    }
  }
}

/// Visibility of the iOS 26 list section index (the trailing A–Z scrubber).
enum BloomNativeListSectionIndexVisibility { automatic, visible, hidden }

/// Spacing between list sections. [BloomNativeListSectionSpacing.custom]
/// requires iOS 17 or later; the named cases use the system defaults.
enum BloomNativeListSectionSpacing {
  automatic,
  compact,
  custom,
}

class BloomNativeList extends BloomNativeNode {
  BloomNativeList({
    super.key,
    required super.children,
    BloomNativeListSectionSpacing sectionSpacing =
        BloomNativeListSectionSpacing.automatic,
    double? sectionSpacingPoints,
    BloomNativeListSectionIndexVisibility sectionIndexVisibility =
        BloomNativeListSectionIndexVisibility.automatic,
  }) : super(type: 'list', props: {
          'sectionSpacing': sectionSpacing.name,
          'sectionSpacingPoints': sectionSpacingPoints,
          'sectionIndexVisibility': sectionIndexVisibility.name,
        }) {
    if (sectionSpacing == BloomNativeListSectionSpacing.custom &&
        (sectionSpacingPoints == null ||
            !sectionSpacingPoints.isFinite ||
            sectionSpacingPoints < 0)) {
      throw ArgumentError.value(
        sectionSpacingPoints,
        'sectionSpacingPoints',
        'Custom section spacing requires a finite, non-negative value.',
      );
    }
  }
}

enum BloomNativeFormStyle { automatic, grouped, columns }

class BloomNativeForm extends BloomNativeNode {
  BloomNativeForm({
    super.key,
    required super.children,
    BloomNativeFormStyle style = BloomNativeFormStyle.automatic,
    ValueChanged<BloomNativeAvailabilityIssue>? onUnavailable,
  }) : super(type: 'form', props: {
          'style': style.name,
          'hasUnavailableHandler': onUnavailable != null,
        }, events: {
          if (onUnavailable != null)
            'unavailable': (value) {
              final issue = BloomNativeAvailabilityIssue.tryParse(value);
              if (issue != null) onUnavailable(issue);
            },
        });
}

/// Edges for iOS 26 list section margins.
class BloomNativeSectionMargins {
  const BloomNativeSectionMargins({
    this.leading,
    this.trailing,
    this.top,
    this.bottom,
  });

  final double? leading;
  final double? trailing;
  final double? top;
  final double? bottom;

  bool get isEmpty =>
      leading == null && trailing == null && top == null && bottom == null;

  Map<String, Object?> toMap() => {
        'leading': leading,
        'trailing': trailing,
        'top': top,
        'bottom': bottom,
      };
}

class BloomNativeSection extends BloomNativeNode {
  BloomNativeSection({
    super.key,
    String? title,
    String? footer,
    String? indexLabel,
    BloomNativeSectionMargins? margins,
    double? sectionSpacing,
    required super.children,
  }) : super(type: 'section', props: {
          'title': title,
          'footer': footer,
          'indexLabel': indexLabel,
          'margins': margins?.toMap(),
          'sectionSpacing': sectionSpacing,
        }) {
    if (sectionSpacing != null &&
        (!sectionSpacing.isFinite || sectionSpacing < 0)) {
      throw ArgumentError.value(
          sectionSpacing, 'sectionSpacing', 'Must be finite and non-negative.');
    }
    if (margins != null) {
      for (final entry in {
        'leading': margins.leading,
        'trailing': margins.trailing,
        'top': margins.top,
        'bottom': margins.bottom,
      }.entries) {
        final value = entry.value;
        if (value != null && (!value.isFinite || value < 0)) {
          throw ArgumentError.value(value, 'margins.${entry.key}',
              'Must be finite and non-negative.');
        }
      }
    }
  }
}

/// Wrappers stay inside the native hierarchy, so layout is performed by SwiftUI.
extension BloomNativeLayout on BloomNativeNode {
  BloomNativeNode padding(double all, {String? key}) => BloomNativeNode(
      type: 'padding', key: key, props: {'all': all}, slots: {'content': this});

  BloomNativeNode frame({
    String? key,
    double? width,
    double? height,
    bool expandWidth = false,
    bool expandHeight = false,
    BloomNativeAlignment alignment = BloomNativeAlignment.center,
  }) =>
      BloomNativeNode(type: 'frame', key: key, props: {
        'width': width,
        'height': height,
        'expandWidth': expandWidth,
        'expandHeight': expandHeight,
        'alignment': alignment.name,
      }, slots: {
        'content': this
      });

  BloomNativeNode background(
    Color color, {
    double cornerRadius = 0,
    String? key,
  }) =>
      BloomNativeNode(
          type: 'background',
          key: key,
          props: {
            'color': color.toARGB32(),
            if (cornerRadius > 0) 'cornerRadius': cornerRadius,
          },
          slots: {'content': this});

  BloomNativeNode accessibility({
    String? key,
    String? label,
    String? hint,
    String? value,
    String? identifier,
    BloomNativeAccessibilityChildren? children,
    Set<BloomNativeAccessibilityTrait> traits = const {},
    List<BloomNativeAccessibilityAction> actions = const [],
    ValueChanged<BloomNativeAccessibilityAdjustment>? onAdjust,
    bool? focused,
    ValueChanged<bool>? onFocusChanged,
    bool hidden = false,
  }) {
    final actionIds = <String>{};
    for (final action in actions) {
      if (action.id.isEmpty ||
          action.label.trim().isEmpty ||
          !actionIds.add(action.id)) {
        throw ArgumentError(
            'Accessibility actions need unique non-empty ids and labels.');
      }
    }
    return BloomNativeNode(type: 'accessibility', key: key, props: {
      'label': label,
      'hint': hint,
      'hidden': hidden,
      'value': value,
      'identifier': identifier,
      'children': children?.name,
      'traits': traits.map((trait) => trait.name).toList(),
      'actions': [
        for (final action in actions) {'id': action.id, 'label': action.label}
      ],
      'adjustable': onAdjust != null,
      'accessibilityFocused': focused,
      'hasAccessibilityFocusHandler': onFocusChanged != null,
    }, events: {
      if (actions.isNotEmpty)
        'action': (event) {
          for (final action in actions) {
            if (action.id == event) {
              action.onPressed();
              break;
            }
          }
        },
      if (onAdjust != null)
        'adjust': (event) {
          if (event == 'increment') {
            onAdjust(BloomNativeAccessibilityAdjustment.increment);
          }
          if (event == 'decrement') {
            onAdjust(BloomNativeAccessibilityAdjustment.decrement);
          }
        },
      if (onFocusChanged != null)
        'accessibilityFocus': (event) {
          if (event is bool) onFocusChanged(event);
        },
    }, slots: {
      'content': this
    });
  }

  BloomNativeNode tint(Color color, {String? key}) => BloomNativeNode(
      type: 'tint',
      key: key,
      props: {'color': color.toARGB32()},
      slots: {'content': this});

  BloomNativeNode disabled(bool value, {String? key}) => BloomNativeNode(
      type: 'disabled',
      key: key,
      props: {'value': value},
      slots: {'content': this});

  BloomNativeNode opacity(double value, {String? key}) {
    if (!value.isFinite || value < 0 || value > 1) {
      throw ArgumentError.value(value, 'opacity', 'Must be between 0 and 1');
    }
    return BloomNativeNode(
        type: 'opacity',
        key: key,
        props: {'value': value},
        slots: {'content': this});
  }

  /// Sets the title of a destination within an existing native navigation stack.
  BloomNativeNode navigationTitle(String title,
          {String? key, bool largeTitle = true}) =>
      BloomNativeNode(
          type: 'navigationTitle',
          key: key,
          props: {'title': title, 'largeTitle': largeTitle},
          slots: {'content': this});
}
