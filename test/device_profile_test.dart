import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('dev.bloom.native_ui');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('fromMap parses values and tolerates bad fields', () {
    final profile = BloomNativeDeviceProfile.fromMap({
      'totalMemoryBytes': 8000000000,
      'lowRamDevice': true,
      'lowPowerMode': true,
    });
    expect(profile.totalMemoryBytes, 8000000000);
    expect(profile.lowRamDevice, isTrue);
    expect(profile.lowPowerMode, isTrue);
    final bad = BloomNativeDeviceProfile.fromMap(
        {'totalMemoryBytes': -1, 'lowRamDevice': 'yes'});
    expect(bad.totalMemoryBytes, 0);
    expect(bad.lowRamDevice, isFalse);
    expect(bad.lowPowerMode, isFalse);
  });

  test('reads a fresh profile on every call', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    var lowPower = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'deviceProfile');
      return {'totalMemoryBytes': 1 << 33, 'lowPowerMode': lowPower};
    });
    expect((await BloomNativeUi.deviceProfile()).lowPowerMode, isFalse);
    lowPower = true;
    expect((await BloomNativeUi.deviceProfile()).lowPowerMode, isTrue);
  });

  test('returns unknown without a plugin or off mobile', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect((await BloomNativeUi.deviceProfile()).totalMemoryBytes, 0);
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    expect((await BloomNativeUi.deviceProfile()).totalMemoryBytes, 0);
  });
}
