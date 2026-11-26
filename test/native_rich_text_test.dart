import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BloomNativeText rich and markdown', () {
    test('serializes flat spans correctly', () {
      final spans = [
        const BloomNativeTextSpan(text: 'Hello ', bold: true),
        const BloomNativeTextSpan(
          text: 'world',
          italic: true,
          underline: true,
          strikethrough: true,
          color: Color(0xFFFF0000),
          backgroundColor: Color(0xFF00FF00),
          link: 'https://example.com',
          style: BloomNativeTextStyle.headline,
        ),
      ];

      final text = BloomNativeText.rich(
        spans,
        style: BloomNativeTextStyle.title,
        secondary: true,
        maxLines: 2,
      );

      final tree = BloomNativeTree(text);
      final root = tree.root;
      final props = root['props'] as Map<String, dynamic>;

      expect(root['type'], 'text');
      expect(props['text'], 'Hello world');
      expect(props['style'], 'title');
      expect(props['secondary'], isTrue);
      expect(props['maxLines'], 2);

      final serializedSpans = props['spans'] as List;
      expect(serializedSpans.length, 2);

      expect(serializedSpans[0]['text'], 'Hello ');
      expect(serializedSpans[0]['bold'], isTrue);

      expect(serializedSpans[1]['text'], 'world');
      expect(serializedSpans[1]['italic'], isTrue);
      expect(serializedSpans[1]['underline'], isTrue);
      expect(serializedSpans[1]['strikethrough'], isTrue);
      expect(serializedSpans[1]['color'], const Color(0xFFFF0000).toARGB32());
      expect(serializedSpans[1]['backgroundColor'],
          const Color(0xFF00FF00).toARGB32());
      expect(serializedSpans[1]['link'], 'https://example.com');
      expect(serializedSpans[1]['style'], 'headline');
    });

    test('serializes hierarchical nested spans and computes plainText', () {
      const span = BloomNativeTextSpan(
        style: BloomNativeTextStyle.headline,
        children: [
          BloomNativeTextSpan(text: 'Nested '),
          BloomNativeTextSpan(
            text: 'children',
            bold: true,
            children: [
              BloomNativeTextSpan(text: '!'),
            ],
          ),
        ],
      );

      expect(span.plainText, 'Nested children!');

      final text = BloomNativeText.rich([span]);
      final tree = BloomNativeTree(text);
      final props = tree.root['props'] as Map<String, dynamic>;

      expect(props['text'], 'Nested children!');
      final serializedSpans = props['spans'] as List;
      expect(serializedSpans.length, 1);
      final parent = serializedSpans[0] as Map<String, dynamic>;
      expect(parent['style'], 'headline');
      final children = parent['children'] as List;
      expect(children.length, 2);
      expect(children[0]['text'], 'Nested ');
      expect(children[1]['text'], 'children');
      expect(children[1]['bold'], isTrue);
      final grandChildren = children[1]['children'] as List;
      expect(grandChildren.length, 1);
      expect(grandChildren[0]['text'], '!');
    });

    test('serializes markdown constructor correctly', () {
      final text = BloomNativeText.markdown(
        '**Bold** and *italic* with [link](https://bloom.dev)',
        style: BloomNativeTextStyle.callout,
        maxLines: 3,
      );

      final tree = BloomNativeTree(text);
      final root = tree.root;
      final props = root['props'] as Map<String, dynamic>;

      expect(root['type'], 'text');
      expect(props['text'], '**Bold** and *italic* with [link](https://bloom.dev)');
      expect(props['markdown'],
          '**Bold** and *italic* with [link](https://bloom.dev)');
      expect(props['style'], 'callout');
      expect(props['maxLines'], 3);
    });
  });

  group('BloomNativeTextView rich and markdown', () {
    test('serializes rich text view with spans and event callbacks', () {
      String? tappedLink;
      final text = BloomNativeTextView.rich(
        spans: const [
          BloomNativeTextSpan(text: 'Doc: '),
          BloomNativeTextSpan(
            text: 'API docs',
            link: 'https://docs.bloom.dev',
            underline: true,
          ),
        ],
        style: BloomNativeTextStyle.body,
        selectable: true,
        editable: false,
        onLinkTapped: (url) => tappedLink = url,
      );

      final tree = BloomNativeTree(text);
      final root = tree.root;
      final props = root['props'] as Map<String, dynamic>;

      expect(root['type'], 'nativeTextView');
      expect(props['value'], 'Doc: API docs');
      expect(props['selectable'], isTrue);
      expect(props['editable'], isFalse);

      final spans = props['spans'] as List;
      expect(spans.length, 2);
      expect(spans[1]['link'], 'https://docs.bloom.dev');
      expect(spans[1]['underline'], isTrue);

      expect(
        tree.dispatch({
          'id': 'root',
          'name': 'link',
          'value': 'https://docs.bloom.dev',
        }),
        isTrue,
      );
      expect(tappedLink, 'https://docs.bloom.dev');
    });

    test('serializes markdown text view correctly', () {
      String? updatedValue;
      final text = BloomNativeTextView.markdown(
        markdown: '# Title\nSome content',
        style: BloomNativeTextStyle.largeTitle,
        editable: true,
        onChanged: (val) => updatedValue = val,
      );

      final tree = BloomNativeTree(text);
      final root = tree.root;
      final props = root['props'] as Map<String, dynamic>;

      expect(root['type'], 'nativeTextView');
      expect(props['value'], '# Title\nSome content');
      expect(props['markdown'], '# Title\nSome content');
      expect(props['style'], 'largeTitle');
      expect(props['editable'], isTrue);

      expect(
        tree.dispatch({
          'id': 'root',
          'name': 'change',
          'value': '# Title\nUpdated content',
        }),
        isTrue,
      );
      expect(updatedValue, '# Title\nUpdated content');
    });
  });
}
