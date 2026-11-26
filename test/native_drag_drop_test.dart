import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('drag sources encode native content and custom previews', () {
    final text = BloomNativeText('Drag')
        .draggableText('hello', preview: BloomNativeText('Preview'));
    final tree = text.toMap();
    expect(tree['type'], 'effect.drag');
    expect((tree['props'] as Map)['value'], 'hello');
    expect((tree['slots'] as Map).keys, containsAll(['content', 'preview']));
    final url = BloomNativeText('Link')
        .draggableUrl(Uri.parse('https://example.com/path'))
        .toMap();
    expect((url['props'] as Map)['kind'], 'url');
    expect(() => BloomNativeText('Bad').draggableUrl(Uri.parse('/relative')),
        throwsArgumentError);
  });

  test('drop transfers ordered values and finite local coordinates', () {
    BloomNativeDrop? result;
    bool? targeted;
    final tree = BloomNativeTree(BloomNativeText('Drop').dropDestination(
      urls: true,
      onDrop: (value) => result = value,
      onTargetedChanged: (value) => targeted = value,
    ));
    tree.dispatch({'id': 'root', 'name': 'targeted', 'value': true});
    expect(targeted, isTrue);
    tree.dispatch({
      'id': 'root',
      'name': 'drop',
      'value': {
        'items': ['https://example.com/a', 'https://example.com/b'],
        'x': 12,
        'y': 8.5,
      }
    });
    expect(result!.items, ['https://example.com/a', 'https://example.com/b']);
    expect(result!.x, 12);
    expect(result!.y, 8.5);
    expect(() => result!.items.add('other'), throwsUnsupportedError);
  });

  test('malformed and disabled drops never reach application callbacks', () {
    var calls = 0;
    final tree = BloomNativeTree(BloomNativeText('Drop').dropDestination(
      onDrop: (_) => calls++,
    ));
    for (final payload in [
      null,
      {'items': [], 'x': 0, 'y': 0},
      {
        'items': [4],
        'x': 0,
        'y': 0
      },
      {
        'items': ['a'],
        'x': double.nan,
        'y': 0
      },
      {
        'items': ['a'],
        'x': 0
      },
    ]) {
      tree.dispatch({'id': 'root', 'name': 'drop', 'value': payload});
    }
    final disabled =
        BloomNativeTree(BloomNativeText('Disabled').dropDestination(
      enabled: false,
      onDrop: (_) => calls++,
      onTargetedChanged: (_) => calls++,
    ));
    disabled.dispatch({
      'id': 'root',
      'name': 'drop',
      'value': {
        'items': ['a'],
        'x': 0,
        'y': 0,
      }
    });
    disabled.dispatch({'id': 'root', 'name': 'targeted', 'value': true});
    expect(calls, 0);
  });
}
