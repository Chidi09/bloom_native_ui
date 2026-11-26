import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:bloom_native_ui/src/native/tree_diff.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('BloomNativeTreeDiff returns null for structurally identical trees', () {
    final tree = BloomNativeTree(
      BloomNativeColumn(children: [
        BloomNativeText('Title', key: 'title'),
        BloomNativeButton(key: 'btn', label: 'Save', onPressed: () {}),
      ]),
    );
    final props = <String, Object?>{
      'root': tree.root,
      'acknowledged': <String, int>{},
      'layoutDirection': 'ltr',
      'locale': 'en-US',
    };

    expect(BloomNativeTreeDiff.compute(props, props), isNull);
  });

  test('BloomNativeTreeDiff emits only changed leaf node and ack delta', () {
    final prevTree = BloomNativeTree(
      BloomNativeColumn(children: [
        BloomNativeText('Static', key: 'static'),
        BloomNativeText('Count: 0', key: 'count'),
      ]),
    );
    final nextTree = BloomNativeTree(
      BloomNativeColumn(children: [
        BloomNativeText('Static', key: 'static'),
        BloomNativeText('Count: 1', key: 'count'),
      ]),
    );

    final diff = BloomNativeTreeDiff.compute(
      {
        'root': prevTree.root,
        'acknowledged': <String, int>{'root/k:count': 1},
        'layoutDirection': 'ltr',
      },
      {
        'root': nextTree.root,
        'acknowledged': <String, int>{'root/k:count': 2},
        'layoutDirection': 'ltr',
      },
    );

    expect(diff, isNotNull);
    final map = diff!.toMap();
    final updated = map['updated'] as Map<String, Map<String, Object?>>;
    expect(updated.keys, ['root/k:count']);
    expect(updated.containsKey('root/k:static'), isFalse);
    expect(updated.containsKey('root'), isFalse);
    expect(map['removed'], isEmpty);
    expect(map['acknowledged'], {'root/k:count': 2});
  });

  test('BloomNativeTreeDiff tracks removed nodes and parent childIds', () {
    final prevTree = BloomNativeTree(
      BloomNativeColumn(children: [
        BloomNativeText('Keep', key: 'keep'),
        BloomNativeText('Drop', key: 'drop'),
      ]),
    );
    final nextTree = BloomNativeTree(
      BloomNativeColumn(children: [
        BloomNativeText('Keep', key: 'keep'),
      ]),
    );

    final diff = BloomNativeTreeDiff.compute(
      {'root': prevTree.root, 'acknowledged': <String, int>{}},
      {'root': nextTree.root, 'acknowledged': <String, int>{}},
    );

    expect(diff, isNotNull);
    expect(diff!.removed, ['root/k:drop']);
    expect(diff.updated.keys, contains('root'));
    expect(diff.updated.containsKey('root/k:keep'), isFalse);
  });
}
