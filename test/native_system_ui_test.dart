import 'package:bloom_native_ui/src/native/system_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('status bar leases restore the preceding active screen', () async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final first = Object(), second = Object();
    NativeSystemUiLeases.update(first, false);
    await Future<void>.delayed(Duration.zero);
    expect(calls.last.arguments, ['SystemUiOverlay.bottom']);
    NativeSystemUiLeases.update(second, true);
    await Future<void>.delayed(Duration.zero);
    expect(calls.last.arguments,
        ['SystemUiOverlay.top', 'SystemUiOverlay.bottom']);
    NativeSystemUiLeases.release(second);
    await Future<void>.delayed(Duration.zero);
    expect(calls.last.arguments, ['SystemUiOverlay.bottom']);
    NativeSystemUiLeases.release(first);
    await Future<void>.delayed(Duration.zero);
    expect(calls.last.arguments,
        ['SystemUiOverlay.top', 'SystemUiOverlay.bottom']);
    final count = calls.length;
    NativeSystemUiLeases.release(first);
    expect(calls, hasLength(count));
  });

  test('home indicator preferences compose independently and restore',
      () async {
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final home = Object(), status = Object();
    NativeSystemUiLeases.update(home, null, homeIndicatorAutoHidden: true);
    await Future<void>.delayed(Duration.zero);
    expect(calls.last.arguments, ['SystemUiOverlay.top']);
    NativeSystemUiLeases.update(status, false);
    await Future<void>.delayed(Duration.zero);
    expect(calls.last.arguments, isEmpty);
    NativeSystemUiLeases.release(home);
    await Future<void>.delayed(Duration.zero);
    expect(calls.last.arguments, ['SystemUiOverlay.bottom']);
    NativeSystemUiLeases.release(status);
    await Future<void>.delayed(Duration.zero);
    expect(calls.last.arguments,
        ['SystemUiOverlay.top', 'SystemUiOverlay.bottom']);
  });
}
