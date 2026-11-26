import 'package:bloom_native_ui/src/native/application.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('dev.bloom.native_ui/application');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  testWidgets('status bar style reaches the native platform service',
      (tester) async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    BloomNativeApplication.setStatusBarStyle(
        BloomNativeStatusBarStyle.lightContent);
    await tester.pump();
    expect(calls.last.method, 'SystemChrome.setSystemUIOverlayStyle');
    expect((calls.last.arguments as Map)['statusBarBrightness'],
        'Brightness.dark');
    BloomNativeApplication.setStatusBarStyle(
        BloomNativeStatusBarStyle.darkContent);
    await tester.pump();
    expect((calls.last.arguments as Map)['statusBarBrightness'],
        'Brightness.light');
  });

  test('quick actions serialize typed values and clear dynamically', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });

    await BloomNativeApplication.setQuickActions([
      const BloomNativeQuickAction(
        type: 'compose',
        title: 'Compose',
        subtitle: 'Write a post',
        systemImageName: 'square.and.pencil',
        userInfo: {'destination': 'compose', 'draft': true, 'count': 2},
      ),
    ]);
    await BloomNativeApplication.clearQuickActions();

    expect(
        calls.map((call) => call.method), ['shortcut.set', 'shortcut.clear']);
    expect(calls.first.arguments, [
      {
        'type': 'compose',
        'title': 'Compose',
        'subtitle': 'Write a post',
        'systemImageName': 'square.and.pencil',
        'userInfo': {'destination': 'compose', 'draft': true, 'count': 2},
      }
    ]);
  });

  test('quick action inputs reject duplicates, excess items and invalid values',
      () {
    const action = BloomNativeQuickAction(type: 'same', title: 'Action');
    expect(
      () => BloomNativeApplication.setQuickActions([action, action]),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeApplication.setQuickActions(
        List.generate(
            5,
            (index) => BloomNativeQuickAction(
                  type: '$index',
                  title: 'Action',
                )),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeApplication.setQuickActions([
        const BloomNativeQuickAction(
          type: 'bad',
          title: 'Bad',
          userInfo: {'bad': Object()},
        ),
      ]),
      throwsArgumentError,
    );
  });

  test('scene requests pass stable identifiers, configuration and state',
      () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });

    await BloomNativeApplication.activateScene(
      identifier: 'orders',
      configurationName: 'Orders Scene',
      state: {
        'orderId': 'order-42',
        'filters': ['open', 'recent']
      },
    );
    await BloomNativeApplication.destroyScene(identifier: 'orders');

    expect(
        calls.map((call) => call.method), ['scene.activate', 'scene.destroy']);
    expect(calls.first.arguments, {
      'identifier': 'orders',
      'configurationName': 'Orders Scene',
      'state': {
        'orderId': 'order-42',
        'filters': ['open', 'recent']
      },
    });
    expect(calls.last.arguments, {'identifier': 'orders'});
  });

  test('scene requests reject empty identifiers and non-codec state', () {
    expect(
      () => BloomNativeApplication.activateScene(identifier: '  '),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeApplication.activateScene(
        identifier: 'scene',
        state: {
          'nested': {'unsupported': Object()}
        },
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeApplication.activateScene(
        identifier: 'scene',
        state: {'bad': double.infinity},
      ),
      throwsArgumentError,
    );
  });

  test('shortcut events decode launch and scene callback metadata', () {
    final event = BloomNativeShortcutEvent.fromMap({
      'type': 'compose',
      'title': 'Compose',
      'subtitle': 'Write a post',
      'source': 'scene',
      'userInfo': {'destination': 'compose'},
    });

    expect(event.type, 'compose');
    expect(event.title, 'Compose');
    expect(event.subtitle, 'Write a post');
    expect(event.source, 'scene');
    expect(event.userInfo['destination'], 'compose');
  });

  test('activity rings encode quantities and validate goals', () {
    final rings = BloomNativeActivityRings(
      move: 240,
      moveGoal: 500,
      exercise: 25,
      exerciseGoal: 30,
      stand: 8,
      standGoal: 12,
    );

    expect(rings.type, 'activityRings');
    expect(rings.toMap()['props'], {
      'move': 240.0,
      'moveGoal': 500.0,
      'exercise': 25.0,
      'exerciseGoal': 30.0,
      'stand': 8.0,
      'standGoal': 12.0,
      'size': 160.0,
      'animated': true,
    });
    expect(
      () => BloomNativeActivityRings(
        move: -1,
        moveGoal: 500,
        exercise: 25,
        exerciseGoal: 30,
        stand: 8,
        standGoal: 12,
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeActivityRings(
        move: 1,
        moveGoal: 0,
        exercise: 25,
        exerciseGoal: 30,
        stand: 8,
        standGoal: 12,
      ),
      throwsArgumentError,
    );
  });
}
