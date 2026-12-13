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

  test('BloomNativeTreeDiffer caches snapshots across consecutive frames', () {
    final differ = BloomNativeTreeDiffer();
    final tree0 = BloomNativeTree(
      BloomNativeColumn(children: [
        BloomNativeText('Static', key: 'static'),
        BloomNativeText('v0', key: 'count'),
      ]),
    );
    final tree1 = BloomNativeTree(
      BloomNativeColumn(children: [
        BloomNativeText('Static', key: 'static'),
        BloomNativeText('v1', key: 'count'),
      ]),
    );
    final tree2 = BloomNativeTree(
      BloomNativeColumn(children: [
        BloomNativeText('Static', key: 'static'),
      ]),
    );

    final props0 = <String, Object?>{
      'root': tree0.root,
      'acknowledged': <String, int>{},
      'layoutDirection': 'ltr',
    };
    final props1 = <String, Object?>{
      'root': tree1.root,
      'acknowledged': <String, int>{'root/k:count': 1},
      'layoutDirection': 'ltr',
    };
    final props2 = <String, Object?>{
      'root': tree2.root,
      'acknowledged': <String, int>{'root/k:count': 1},
      'layoutDirection': 'ltr',
    };

    expect(differ.diff(props0, props0), isNull);
    final d1 = differ.diff(props0, props1);
    expect(d1, isNotNull);
    expect(d1!.updated.keys, ['root/k:count']);
    expect(d1.acknowledged, {'root/k:count': 1});

    expect(differ.diff(props1, props1), isNull);

    final d2 = differ.diff(props1, props2);
    expect(d2, isNotNull);
    expect(d2!.removed, ['root/k:count']);
    expect(d2.updated.keys, contains('root'));

    differ.reset();
    expect(differ.diff(props2, props2), isNull);
  });

  group('memoized node instances', () {
    Map<String, Object?> props(BloomNativeTree tree) =>
        {'root': tree.root, 'layoutDirection': 'ltr'};

    test('a reused subtree keeps its encoding and dispatches its handlers', () {
      final taps = <String>[];
      final row = BloomNativeColumn(key: 'row', children: [
        BloomNativeButton(
            key: 'go', label: 'Go', onPressed: () => taps.add('go')),
      ]);
      final first = BloomNativeTree(BloomNativeColumn(children: [row]));
      final second = BloomNativeTree(BloomNativeColumn(children: [
        BloomNativeText('Header', key: 'header'),
        row,
      ]));

      final firstRow = (first.root['children'] as List).single;
      final secondRow = (second.root['children'] as List).last;
      expect(identical(firstRow, secondRow), isTrue);
      expect(second.containsId('root/k:row/k:go'), isTrue);
      expect(
          second.dispatch(
              {'id': 'root/k:row/k:go', 'name': 'press', 'value': null}),
          isTrue);
      expect(taps, ['go']);

      final diff = BloomNativeTreeDiff.compute(props(first), props(second))!;
      expect(diff.updated.keys.toSet(), {'root', 'root/k:header'});
      expect(diff.removed, isEmpty);
    });

    test('a node reused at a different path is encoded again', () {
      final shared = BloomNativeText('Shared');
      final first = BloomNativeTree(BloomNativeColumn(children: [shared]));
      final second = BloomNativeTree(BloomNativeColumn(children: [
        BloomNativeText('Before'),
        shared,
      ]));
      final ids = [
        for (final child in second.root['children'] as List)
          (child as Map)['id'],
      ];
      expect(ids, ['root/i:0', 'root/i:1']);
      expect(
          identical((first.root['children'] as List).single,
              (second.root['children'] as List).last),
          isFalse);
    });

    test('removing a subtree removes every descendant id', () {
      final first = BloomNativeTree(BloomNativeColumn(children: [
        BloomNativeColumn(key: 'a', children: [
          BloomNativeText('A1', key: 'a1'),
          BloomNativeText('A2', key: 'a2'),
        ]),
        BloomNativeText('B', key: 'b'),
      ]));
      final second = BloomNativeTree(BloomNativeColumn(children: [
        BloomNativeText('B', key: 'b'),
      ]));
      final diff = BloomNativeTreeDiff.compute(props(first), props(second))!;
      expect(
          diff.removed.toSet(), {'root/k:a', 'root/k:a/k:a1', 'root/k:a/k:a2'});
      expect(diff.updated.keys, ['root']);
      expect(diff.updated['root']!['childIds'], ['root/k:b']);
    });

    test('reordering keyed children updates only the parent', () {
      Map<String, Object?> tree(List<String> order) =>
          props(BloomNativeTree(BloomNativeColumn(children: [
            for (final key in order) BloomNativeText(key, key: key),
          ])));
      final diff =
          BloomNativeTreeDiff.compute(tree(['x', 'y']), tree(['y', 'x']))!;
      expect(diff.updated.keys, ['root']);
      expect(diff.updated['root']!['childIds'], ['root/k:y', 'root/k:x']);
      expect(diff.removed, isEmpty);
    });
  });
}
