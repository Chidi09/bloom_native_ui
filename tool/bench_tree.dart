// Tree build + diff micro-benchmark. Run with:
//   flutter test tool/bench_tree.dart
// Numbers come from the Dart VM under `flutter test` (JIT), so compare runs
// on the same machine rather than reading them as device frame times.
// ignore_for_file: avoid_print
import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:bloom_native_ui/src/native/node.dart'
    show BloomNativeTreeEncoder;
import 'package:bloom_native_ui/src/native/tree_diff.dart';
import 'package:flutter_test/flutter_test.dart';

BloomNativeNode _row(int i, bool on) =>
    BloomNativeLazyVStack(key: 'r$i', children: [
      BloomNativeText('Row $i'),
      BloomNativeText('Subtitle $i'),
      BloomNativeToggle(label: 'On', value: on, onChanged: (_) {}),
    ]);

void _bench(int rows, {required bool reuse}) {
  final encoder = BloomNativeTreeEncoder();
  final differ = BloomNativeTreeDiffer();
  var cached = [for (var i = 0; i < rows; i++) _row(i, i == 0)];
  var last = 0;
  BloomNativeNode feed(int changed) {
    if (reuse) {
      cached[last] = _row(last, false);
      cached[changed] = _row(changed, true);
    } else {
      cached = [for (var i = 0; i < rows; i++) _row(i, i == changed)];
    }
    last = changed;
    return BloomNativeLazyVStack(children: List.of(cached));
  }

  var previous = <String, Object?>{'root': encoder.encode(feed(0)).root};
  const warmup = 10, iterations = 60;
  final build = Stopwatch(), diff = Stopwatch();
  var updated = 0;
  for (var k = 0; k < warmup + iterations; k++) {
    if (k == warmup) {
      build.reset();
      diff.reset();
    }
    build.start();
    final next = <String, Object?>{
      'root': encoder.encode(feed((k + 1) % rows)).root,
    };
    build.stop();
    // Same order as BloomNativeView: diff the roots and forget removed
    // nodes during build, then build the patch, which reuses that diff.
    diff.start();
    encoder.forget(differ
        .diffRoots(previous['root'] as Map<String, Object?>,
            next['root'] as Map<String, Object?>)
        .removed);
    final patch = differ.diff(previous, next);
    diff.stop();
    updated = patch?.updated.length ?? 0;
    previous = next;
  }
  String ms(Stopwatch s) =>
      (s.elapsedMicroseconds / iterations / 1000).toStringAsFixed(2);
  print('rows=$rows reuse=$reuse build=${ms(build)}ms diff=${ms(diff)}ms '
      'updatedNodes=$updated');
}

void main() {
  test('tree build and diff', () {
    for (final reuse in [false, true]) {
      for (final rows in [500, 2000, 10000]) {
        _bench(rows, reuse: reuse);
      }
    }
  });
}
