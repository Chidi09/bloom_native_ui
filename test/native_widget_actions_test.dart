import 'package:bloom_native_ui/src/native/content.dart';
import 'package:bloom_native_ui/src/native/node.dart';
import 'package:bloom_native_ui/src/native/widget_actions.dart';
import 'package:bloom_native_ui/src/native/widget_content.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('dev.bloom.native_ui/system');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('serializes reusable widget and Live Activity buttons and toggles', () {
    final content = BloomNativeWidgetContent(
      BloomNativeColumn(children: [
        BloomNativeWidgetButton(
          title: 'Pause',
          actionId: 'timer.pause',
          systemImage: 'pause.fill',
          payload: const {'timerId': 'morning', 'silent': true, 'step': 2},
        ),
        BloomNativeWidgetButton.setBoolean(
          title: 'Enable alerts',
          sharedKey: 'alerts.enabled',
          value: true,
        ),
        BloomNativeWidgetToggle(
          title: 'Focus mode',
          sharedKey: 'focus.enabled',
          value: false,
          systemImage: 'moon.fill',
        ),
      ]),
    );

    final children = content.toMap()['children'] as List<Object?>;
    final action = children[0] as Map<Object?, Object?>;
    expect(action['type'], 'widgetButton');
    expect(action['props'], {
      'title': 'Pause',
      'actionId': 'timer.pause',
      'systemImage': 'pause.fill',
      'payload': {'timerId': 'morning', 'silent': true, 'step': 2},
    });

    final setBoolean = children[1] as Map<Object?, Object?>;
    expect((setBoolean['props'] as Map<Object?, Object?>)['actionId'],
        BloomNativeWidgetActions.setBooleanAction);
    expect((setBoolean['props'] as Map<Object?, Object?>)['payload'], {
      'key': 'alerts.enabled',
      'value': true,
    });

    final toggle = children[2] as Map<Object?, Object?>;
    expect(toggle['type'], 'widgetToggle');
    expect(toggle['props'], {
      'title': 'Focus mode',
      'sharedKey': 'focus.enabled',
      'value': false,
      'systemImage': 'moon.fill',
    });
    final activitySnapshot = content.toActivitySnapshot();
    final activityChildren =
        (activitySnapshot['content'] as Map<String, Object?>)['children']
            as List<Object?>;
    expect(
      (activityChildren[0] as Map<String, Object?>)['props'],
      containsPair('activityIntent', true),
    );
    expect(
      (activityChildren[2] as Map<String, Object?>)['props'],
      containsPair('activityIntent', true),
    );
    expect(content.toMap(), isNot(contains('activityIntent')));
  });

  test('reads and writes App Group booleans through the system channel', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'widget.state.readBoolean' ? true : null;
    });

    expect(
      await BloomNativeWidgetActions.readBoolean(
        appGroupIdentifier: 'group.example.app',
        key: 'feature.enabled',
      ),
      isTrue,
    );
    await BloomNativeWidgetActions.updateBoolean(
      appGroupIdentifier: 'group.example.app',
      key: 'feature.enabled',
      value: false,
    );

    expect(calls.map((call) => call.method), [
      'widget.state.readBoolean',
      'widget.state.updateBoolean',
    ]);
    expect(calls.last.arguments, {
      'appGroupIdentifier': 'group.example.app',
      'key': 'feature.enabled',
      'value': false,
    });
  });

  test('bounds action payloads to typed scalar data', () {
    expect(
      () => BloomNativeWidgetButton(
        title: 'Run',
        actionId: 'run',
        payload: const {'data': [1, 2]},
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeWidgetButton(
        title: 'Run',
        actionId: 'run',
        payload: {'value': double.infinity},
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeWidgetButton(
        title: 'Run',
        actionId: 'run',
        payload: {'text': List.filled(1025, 'x').join()},
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeWidgetToggle(
        title: 'Toggle',
        sharedKey: '',
        value: false,
      ),
      throwsArgumentError,
    );
  });

  test('validator rejects callbacks and malformed interactive nodes', () {
    expect(
      () => BloomNativeWidgetContent(
        BloomNativeNode(
          type: 'widgetButton',
          props: {'title': 'Run', 'actionId': 'run'},
          events: {'press': (_) {}},
        ),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeWidgetContent(
        BloomNativeNode(
          type: 'widgetButton',
          props: {
            'title': 'Run',
            'actionId': 'run',
            'payload': {'nested': {'value': true}},
          },
        ),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeWidgetContent(
        BloomNativeNode(
          type: 'widgetToggle',
          props: {'title': 'Toggle', 'sharedKey': 'enabled', 'value': 'yes'},
        ),
      ),
      throwsArgumentError,
    );
  });
}
