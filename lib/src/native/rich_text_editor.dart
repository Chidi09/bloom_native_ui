import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'node.dart';
import 'components.dart' show BloomNativeAvailabilityIssue;
import 'controls.dart' show BloomNativeWritingToolsBehavior;

/// One immutable, flat run in a [BloomNativeRichTextEditor].
///
/// Adjacent runs may have different styles. Nested spans are intentionally not
/// used here so edits can be mapped back to a stable sequence of UTF-16 ranges.
@immutable
class BloomNativeRichTextRun {
  const BloomNativeRichTextRun({
    required this.text,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strikethrough = false,
    this.color,
    this.backgroundColor,
    this.link,
    this.fontFamily,
    this.fontSize,
    this.fontWeight,
  });

  final String text;
  final bool bold;
  final bool italic;
  final bool underline;
  final bool strikethrough;
  final Color? color;
  final Color? backgroundColor;
  final String? link;
  final String? fontFamily;
  final double? fontSize;

  /// CSS-like numeric weight from 100 through 900.
  final int? fontWeight;

  Map<String, Object?> toMap() {
    if (fontSize != null && (!fontSize!.isFinite || fontSize! <= 0)) {
      throw ArgumentError.value(
          fontSize, 'fontSize', 'Must be finite and positive');
    }
    if (fontWeight != null && (fontWeight! < 100 || fontWeight! > 900)) {
      throw ArgumentError.value(
          fontWeight, 'fontWeight', 'Must be between 100 and 900');
    }
    return Map.unmodifiable({
      'text': text,
      if (bold) 'bold': true,
      if (italic) 'italic': true,
      if (underline) 'underline': true,
      if (strikethrough) 'strikethrough': true,
      if (color != null) 'color': color!.toARGB32(),
      if (backgroundColor != null)
        'backgroundColor': backgroundColor!.toARGB32(),
      if (link != null) 'link': link,
      if (fontFamily != null) 'fontFamily': fontFamily,
      if (fontSize != null) 'fontSize': fontSize,
      if (fontWeight != null) 'fontWeight': fontWeight,
    });
  }

  static BloomNativeRichTextRun fromMap(Map<Object?, Object?> map) {
    int? colorValue(Object? value) =>
        value is int && value >= 0 && value <= 0xFFFFFFFF ? value : null;
    final color = colorValue(map['color']);
    final background = colorValue(map['backgroundColor']);
    final rawFontSize =
        map['fontSize'] is num ? (map['fontSize']! as num).toDouble() : null;
    final rawFontWeight =
        map['fontWeight'] is int ? map['fontWeight']! as int : null;
    return BloomNativeRichTextRun(
      text: map['text'] is String ? map['text']! as String : '',
      bold: map['bold'] == true,
      italic: map['italic'] == true,
      underline: map['underline'] == true,
      strikethrough: map['strikethrough'] == true,
      color: color == null ? null : Color(color),
      backgroundColor: background == null ? null : Color(background),
      link: map['link'] is String ? map['link']! as String : null,
      fontFamily:
          map['fontFamily'] is String ? map['fontFamily']! as String : null,
      fontSize: rawFontSize != null && rawFontSize.isFinite && rawFontSize > 0
          ? rawFontSize
          : null,
      fontWeight:
          rawFontWeight != null && rawFontWeight >= 100 && rawFontWeight <= 900
              ? rawFontWeight
              : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BloomNativeRichTextRun &&
      text == other.text &&
      bold == other.bold &&
      italic == other.italic &&
      underline == other.underline &&
      strikethrough == other.strikethrough &&
      color == other.color &&
      backgroundColor == other.backgroundColor &&
      link == other.link &&
      fontFamily == other.fontFamily &&
      fontSize == other.fontSize &&
      fontWeight == other.fontWeight;

  @override
  int get hashCode => Object.hash(
        text,
        bold,
        italic,
        underline,
        strikethrough,
        color,
        backgroundColor,
        link,
        fontFamily,
        fontSize,
        fontWeight,
      );
}

/// A UTF-16 selection in the editor's complete plain-text value.
///
/// Native offsets and Flutter/Dart string lengths both count UTF-16 code units,
/// so an emoji before the selection does not shift the reported range.
@immutable
class BloomNativeRichTextRange {
  const BloomNativeRichTextRange({required this.start, required this.end});

  final int start;
  final int end;

  Map<String, Object?> toMap() {
    if (start < 0 || end < 0) {
      throw ArgumentError(
          'Selection offsets must be non-negative UTF-16 offsets.');
    }
    return Map.unmodifiable({'start': start, 'end': end});
  }

  static BloomNativeRichTextRange? fromMap(Object? value) {
    if (value is! Map || value['start'] is! int || value['end'] is! int) {
      return null;
    }
    final start = value['start']! as int;
    final end = value['end']! as int;
    if (start < 0 || end < 0) return null;
    return BloomNativeRichTextRange(start: start, end: end);
  }

  @override
  bool operator ==(Object other) =>
      other is BloomNativeRichTextRange &&
      start == other.start &&
      end == other.end;

  @override
  int get hashCode => Object.hash(start, end);
}

/// A UTF-16 text selection. It preserves discontiguous native selections and
/// insertion points instead of collapsing them into one enclosing range.
@immutable
class BloomNativeRichTextSelection {
  BloomNativeRichTextSelection({
    int? baseOffset,
    int? extentOffset,
    List<BloomNativeRichTextRange>? ranges,
    this.insertionPoint,
  })  : ranges = List.unmodifiable(
          ranges ??
              (baseOffset != null && extentOffset != null
                  ? [
                      BloomNativeRichTextRange(
                          start: baseOffset, end: extentOffset)
                    ]
                  : const []),
        ),
        _invalidConfiguration = (baseOffset == null) !=
                (extentOffset == null) ||
            (ranges != null && (baseOffset != null || extentOffset != null)) ||
            (insertionPoint != null &&
                (ranges != null || baseOffset != null || extentOffset != null));

  final List<BloomNativeRichTextRange> ranges;
  final int? insertionPoint;
  final bool _invalidConfiguration;

  int? get baseOffset => ranges.isEmpty ? null : ranges.first.start;
  int? get extentOffset => ranges.isEmpty ? null : ranges.first.end;
  int? get start => baseOffset;
  int? get end => extentOffset;

  Map<String, Object?> toMap() {
    if (_invalidConfiguration) {
      throw ArgumentError('A selection must contain one valid range form.');
    }
    if (insertionPoint != null && insertionPoint! < 0) {
      throw ArgumentError.value(insertionPoint, 'insertionPoint');
    }
    if (insertionPoint != null && ranges.isNotEmpty) {
      throw ArgumentError(
          'A selection cannot contain ranges and an insertion point.');
    }
    return Map.unmodifiable({
      if (insertionPoint == null)
        'ranges': List.unmodifiable(ranges.map((range) => range.toMap())),
      if (insertionPoint != null) 'insertionPoint': insertionPoint,
    });
  }

  static BloomNativeRichTextSelection? fromMap(Object? value) {
    if (value is! Map) return null;
    if (value.containsKey('insertionPoint') && value.containsKey('ranges')) {
      return null;
    }
    if (value['insertionPoint'] is int) {
      final offset = value['insertionPoint']! as int;
      if (offset < 0) return null;
      return BloomNativeRichTextSelection(insertionPoint: offset);
    }
    final rawRanges = value['ranges'];
    if (rawRanges is List) {
      final ranges = <BloomNativeRichTextRange>[];
      for (final value in rawRanges) {
        final range = BloomNativeRichTextRange.fromMap(value);
        if (range == null) return null;
        ranges.add(range);
      }
      return BloomNativeRichTextSelection(ranges: ranges);
    }
    // Accept the simple form from early previews of this API.
    final range = BloomNativeRichTextRange.fromMap({
      'start': value['baseOffset'],
      'end': value['extentOffset'],
    });
    return range == null ? null : BloomNativeRichTextSelection(ranges: [range]);
  }

  @override
  bool operator ==(Object other) =>
      other is BloomNativeRichTextSelection &&
      listEquals(ranges, other.ranges) &&
      insertionPoint == other.insertionPoint;

  @override
  int get hashCode => Object.hash(Object.hashAll(ranges), insertionPoint);
}

/// An editable native attributed-text document.
///
/// iOS 26 uses SwiftUI's attributed `TextEditor`; older iOS versions retain a
/// readable plain-text editor fallback. [selection] is controlled when set.
class BloomNativeRichTextEditor extends BloomNativeNode {
  BloomNativeRichTextEditor({
    super.key,
    required List<BloomNativeRichTextRun> runs,
    bool focused = false,
    bool readOnly = false,
    bool selectable = true,
    BloomNativeRichTextSelection? selection,
    BloomNativeWritingToolsBehavior writingToolsBehavior =
        BloomNativeWritingToolsBehavior.automatic,
    ValueChanged<List<BloomNativeRichTextRun>>? onChanged,
    ValueChanged<BloomNativeRichTextSelection>? onSelectionChanged,
    ValueChanged<BloomNativeAvailabilityIssue>? onUnavailable,
  }) : super(
          type: 'richTextEditor',
          props: {
            'runs': List<Map<String, Object?>>.unmodifiable(
              runs.map((run) => Map<String, Object?>.unmodifiable(run.toMap())),
            ),
            'focused': focused,
            'readOnly': readOnly || onChanged == null,
            'selectable': selectable,
            'writingToolsBehavior': writingToolsBehavior.name,
            if (selection != null) 'selection': selection.toMap(),
            'hasUnavailableHandler': onUnavailable != null,
            'enabled':
                onChanged != null || readOnly || onSelectionChanged != null,
          },
          events: {
            if (onChanged != null)
              'change': (value) {
                if (value is List) {
                  onChanged([
                    for (final run in value)
                      if (run is Map) BloomNativeRichTextRun.fromMap(run),
                  ]);
                }
              },
            if (onSelectionChanged != null)
              'selection': (value) {
                final selection = BloomNativeRichTextSelection.fromMap(value);
                if (selection != null) onSelectionChanged(selection);
              },
            if (onUnavailable != null)
              'unavailable': (value) {
                final issue = BloomNativeAvailabilityIssue.tryParse(value);
                if (issue != null) onUnavailable(issue);
              },
          },
        );
}
