import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:bloom_native_ui/src/native/node.dart' show BloomNativeTreeEncoder;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BloomNativeHaptics', () {
    const channel = MethodChannel('dev.bloom.native_ui');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];

    setUp(() {
      calls.clear();
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return null;
      });
    });
    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
    });

    test('sends the haptic name on iOS and Android', () async {
      for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
        debugDefaultTargetPlatformOverride = platform;
        await BloomNativeHaptics.play(BloomHaptic.confirm);
      }
      expect(calls, hasLength(2));
      expect(calls.every((c) => c.method == 'haptic'), isTrue);
      expect(calls.first.arguments, {'kind': 'confirm'});
    });

    test('does nothing on other platforms', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      await BloomNativeHaptics.play(BloomHaptic.tap);
      expect(calls, isEmpty);
    });

    test('swallows a missing plugin', () async {
      messenger.setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await BloomNativeHaptics.play(BloomHaptic.selection);
    });
  });

  group('BloomNativeRowCache', () {
    final cache = BloomNativeRowCache<(String, int)>(key: (item) => item.$1);
    var built = 0;
    BloomNativeNode row((String, int) item) {
      built++;
      return BloomNativeText('${item.$1}:${item.$2}', key: item.$1);
    }

    setUp(() {
      cache.clear();
      built = 0;
    });

    test('reuses rows whose item is unchanged', () {
      final first = cache.build([('a', 1), ('b', 1), ('c', 1)], row);
      final second = cache.build([('a', 1), ('b', 2), ('c', 1)], row);
      expect(built, 4);
      expect(identical(first[0], second[0]), isTrue);
      expect(identical(first[1], second[1]), isFalse);
      expect(identical(first[2], second[2]), isTrue);
    });

    test('follows reordering and drops removed rows', () {
      final first = cache.build([('a', 1), ('b', 1), ('c', 1)], row);
      final second = cache.build([('c', 1), ('a', 1)], row);
      expect(built, 3);
      expect(identical(second[0], first[2]), isTrue);
      expect(identical(second[1], first[0]), isTrue);
      expect(cache.length, 2);
    });

    test('clear rebuilds every row', () {
      cache.build([('a', 1)], row);
      cache.clear();
      cache.build([('a', 1)], row);
      expect(built, 2);
    });

    test('rejects duplicate keys', () {
      expect(() => cache.build([('a', 1), ('a', 2)], row), throwsArgumentError);
    });

    test('reused rows keep their encoding and produce no patch', () {
      final encoder = BloomNativeTreeEncoder();
      final items = [for (var i = 0; i < 50; i++) ('r$i', 0)];
      final before = encoder.encode(
        BloomNativeLazyVStack(children: cache.build(items, row)),
      );
      items[7] = ('r7', 1);
      final after = encoder.encode(
        BloomNativeLazyVStack(children: cache.build(items, row)),
      );
      expect(built, 51);
      final children = (after.root['children'] as List).cast<Map>();
      final previous = (before.root['children'] as List).cast<Map>();
      expect(identical(children[0], previous[0]), isTrue);
      expect(identical(children[7], previous[7]), isFalse);
    });
  });
}
