import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('dev.bloom.native_ui');
  final messenger = TestDefaultBinaryMessengerBinding
      .instance.defaultBinaryMessenger;

  setUp(() => BloomNativeUi.resetCapabilitiesCache());
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    BloomNativeUi.resetCapabilitiesCache();
  });

  test('fromMap parses expected values and tolerates invalid fields', () {
    expect(
      BloomNativeUiCapabilities.fromMap({
        'platform': 'ios',
        'nativeViews': true,
        'nativeGlass': true,
        'osVersion': 26,
      }),
      isA<BloomNativeUiCapabilities>()
          .having((value) => value.platform, 'platform', 'ios')
          .having((value) => value.nativeViews, 'nativeViews', true)
          .having((value) => value.nativeGlass, 'nativeGlass', true)
          .having((value) => value.osVersion, 'osVersion', 26),
    );
    final partial = BloomNativeUiCapabilities.fromMap({
      'platform': 4,
      'nativeViews': 'yes',
    });
    expect(partial.platform, 'unknown');
    expect(partial.nativeViews, isFalse);
    expect(partial.nativeGlass, isFalse);
    expect(partial.osVersion, 0);
    final unsupported = BloomNativeUiCapabilities.fromMap(null);
    expect(unsupported.platform, 'unknown');
    expect(unsupported.nativeViews, isFalse);
    expect(unsupported.nativeGlass, isFalse);
    expect(unsupported.osVersion, 0);
  });

  test('capabilities parses and caches the native result', () async {
    var calls = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'capabilities');
      calls++;
      return {
        'platform': 'android',
        'nativeViews': true,
        'nativeGlass': false,
        'osVersion': 35,
      };
    });

    final first = await BloomNativeUi.capabilities();
    final second = await BloomNativeUi.capabilities();
    expect(first.platform, 'android');
    expect(first.osVersion, 35);
    expect(identical(first, second), isTrue);
    expect(calls, 1);
  });

  test('capabilities returns unsupported for platform errors', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => throw PlatformException(code: 'unavailable'),
    );
    final capabilities = await BloomNativeUi.capabilities();
    expect(capabilities.platform, 'unknown');
    expect(capabilities.nativeViews, isFalse);
    expect(capabilities.nativeGlass, isFalse);
    expect(capabilities.osVersion, 0);
  });

  test('capabilities returns unsupported for a missing plugin', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => throw MissingPluginException(),
    );
    final capabilities = await BloomNativeUi.capabilities();
    expect(capabilities.platform, 'unknown');
    expect(capabilities.nativeViews, isFalse);
    expect(capabilities.nativeGlass, isFalse);
    expect(capabilities.osVersion, 0);
  });
}
