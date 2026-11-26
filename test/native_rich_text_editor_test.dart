import 'package:bloom_native_ui/src/native/node.dart' show BloomNativeTree;
import 'package:bloom_native_ui/src/native/rich_text_editor.dart';
import 'package:bloom_native_ui/src/native/components.dart'
    show BloomNativeAvailabilityIssue;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BloomNativeRichTextEditor', () {
    test('serializes immutable flat runs with codec-safe styles', () {
      const runs = [
        BloomNativeRichTextRun(text: 'Hello '),
        BloomNativeRichTextRun(
          text: '🌿Bloom',
          bold: true,
          italic: true,
          underline: true,
          strikethrough: true,
          color: Color(0xFF123456),
          backgroundColor: Color(0x80445566),
          link: 'https://bloom.dev',
          fontFamily: 'Georgia',
          fontSize: 17.5,
          fontWeight: 600,
        ),
      ];
      final tree = BloomNativeTree(BloomNativeRichTextEditor(runs: runs));
      final encoded = const StandardMessageCodec().decodeMessage(
        const StandardMessageCodec().encodeMessage(tree.root),
      ) as Map;
      final props = encoded['props'] as Map;
      final serialized = props['runs'] as List;
      expect(serialized, hasLength(2));
      expect(serialized[1], {
        'text': '🌿Bloom',
        'bold': true,
        'italic': true,
        'underline': true,
        'strikethrough': true,
        'color': const Color(0xFF123456).toARGB32(),
        'backgroundColor': const Color(0x80445566).toARGB32(),
        'link': 'https://bloom.dev',
        'fontFamily': 'Georgia',
        'fontSize': 17.5,
        'fontWeight': 600,
      });
      final invalidWeight = 950;
      expect(
        () => BloomNativeRichTextRun(text: 'x', fontWeight: invalidWeight)
            .toMap(),
        throwsArgumentError,
      );
      expect(
        BloomNativeRichTextRun.fromMap({'text': 'bad', 'fontSize': double.nan})
            .fontSize,
        isNull,
      );
    });

    test('flat run map round-trips all inline attributes', () {
      const run = BloomNativeRichTextRun(
        text: 'abc',
        bold: true,
        italic: true,
        underline: true,
        strikethrough: true,
        color: Color(0xFFABCDEF),
        backgroundColor: Color(0xFF112233),
        link: 'https://example.com',
        fontFamily: 'Avenir Next',
        fontSize: 21,
        fontWeight: 700,
      );
      final decoded = BloomNativeRichTextRun.fromMap(run.toMap());
      expect(decoded, run);
      expect(decoded.toMap(), run.toMap());
    });

    test('dispatches native edits and selection events to current callbacks',
        () {
      List<BloomNativeRichTextRun>? changed;
      BloomNativeRichTextSelection? selected;
      final tree = BloomNativeTree(BloomNativeRichTextEditor(
        runs: const [BloomNativeRichTextRun(text: 'Hi 🌿 x')],
        onChanged: (value) => changed = value,
        onSelectionChanged: (value) => selected = value,
      ));
      expect(
          tree.dispatch({
            'id': 'root',
            'name': 'change',
            'value': [
              {'text': 'Hi ', 'bold': true},
              {'text': '🌿', 'link': 'https://bloom.dev'},
            ],
          }),
          isTrue);
      expect(changed, const [
        BloomNativeRichTextRun(text: 'Hi ', bold: true),
        BloomNativeRichTextRun(text: '🌿', link: 'https://bloom.dev'),
      ]);
      expect(
          tree.dispatch({
            'id': 'root',
            'name': 'selection',
            'value': {
              'ranges': [
                {'start': 3, 'end': 5},
                {'start': 6, 'end': 7},
              ],
            },
          }),
          isTrue);
      expect(
          selected,
          BloomNativeRichTextSelection(ranges: const [
            BloomNativeRichTextRange(start: 3, end: 5),
            BloomNativeRichTextRange(start: 6, end: 7),
          ]));
    });

    test('selection uses UTF-16 offsets and may be controlled or native-owned',
        () {
      final selection =
          BloomNativeRichTextSelection(baseOffset: 4, extentOffset: 7);
      expect(selection.toMap(), {
        'ranges': [
          {'start': 4, 'end': 7}
        ]
      });
      expect(selection.start, 4);
      expect(selection.end, 7);
      expect(
        BloomNativeRichTextSelection.fromMap(selection.toMap()),
        selection,
      );

      final controlled = BloomNativeTree(BloomNativeRichTextEditor(
        runs: const [BloomNativeRichTextRun(text: 'a🌿bc')],
        selection: selection,
      ));
      expect((controlled.root['props'] as Map)['selection'], selection.toMap());
      final nativeOwned = BloomNativeTree(BloomNativeRichTextEditor(
        runs: const [BloomNativeRichTextRun(text: 'a🌿bc')],
      ));
      expect(
          (nativeOwned.root['props'] as Map).containsKey('selection'), isFalse);

      final discontiguous = BloomNativeRichTextSelection(ranges: const [
        BloomNativeRichTextRange(start: 1, end: 2),
        BloomNativeRichTextRange(start: 4, end: 6),
      ]);
      expect(
        BloomNativeRichTextSelection.fromMap(discontiguous.toMap()),
        discontiguous,
      );
      final caret = BloomNativeRichTextSelection(insertionPoint: 5);
      expect(BloomNativeRichTextSelection.fromMap(caret.toMap()), caret);
      expect(
        () => BloomNativeRichTextSelection(insertionPoint: -1).toMap(),
        throwsArgumentError,
      );
    });

    test('ignores malformed selection and non-list edits', () {
      var changes = 0;
      var selections = 0;
      final tree = BloomNativeTree(BloomNativeRichTextEditor(
        runs: const [BloomNativeRichTextRun(text: 'x')],
        onChanged: (_) => changes++,
        onSelectionChanged: (_) => selections++,
      ));
      tree.dispatch({'id': 'root', 'name': 'change', 'value': 'x'});
      tree.dispatch({
        'id': 'root',
        'name': 'selection',
        'value': {
          'ranges': [
            {'start': -1, 'end': 1}
          ]
        },
      });
      expect(changes, 0);
      expect(selections, 0);
    });

    test('reports the older iOS fallback as a typed availability issue', () {
      BloomNativeAvailabilityIssue? issue;
      final tree = BloomNativeTree(BloomNativeRichTextEditor(
        runs: const [BloomNativeRichTextRun(text: 'Fallback')],
        onUnavailable: (value) => issue = value,
      ));
      expect((tree.root['props'] as Map)['hasUnavailableHandler'], isTrue);
      expect(
        tree.dispatch({
          'id': 'root',
          'name': 'unavailable',
          'value': {
            'feature': 'Attributed rich text editing',
            'minimumOSVersion': '26.0',
            'currentOSVersion': '15.0.0',
            'message': 'Attributed editing requires iOS 26.',
          },
        }),
        isTrue,
      );
      expect(issue?.feature, 'Attributed rich text editing');
      expect(issue?.minimumOSVersion, '26.0');
    });
  });
}
