import 'package:bloom_native_ui/src/native/system_experiences.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('dev.bloom.native_ui/system');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('Control Widget values share the configured App Group and key',
      () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'control.read' ? true : null;
    });
    expect(
        await BloomNativeSystemExperiences.readControlValue(
          appGroupIdentifier: 'group.example.app',
          key: 'example.control.enabled',
        ),
        isTrue);
    await BloomNativeSystemExperiences.updateControlValue(
      appGroupIdentifier: 'group.example.app',
      key: 'example.control.enabled',
      value: false,
    );
    expect(
        calls.map((call) => call.method), ['control.read', 'control.update']);
    expect(calls.first.arguments, {
      'appGroupIdentifier': 'group.example.app',
      'key': 'example.control.enabled',
    });
    expect(calls.last.arguments, {
      'appGroupIdentifier': 'group.example.app',
      'key': 'example.control.enabled',
      'value': false,
    });
    await expectLater(
        BloomNativeSystemExperiences.readControlValue(
          appGroupIdentifier: 'group.example.app',
          key: '',
        ),
        throwsArgumentError);
    expect(calls, hasLength(2));
  });

  test('notification permission returns the real grant result', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'notification.requestAuthorization');
      expect(call.arguments, {
        'alerts': true,
        'badges': true,
        'sounds': false,
        'provisional': true,
      });
      return false;
    });

    expect(
      await BloomNativeSystemExperiences.requestNotificationAuthorization(
        alerts: true,
        badges: true,
        sounds: false,
        provisional: true,
      ),
      isFalse,
    );
  });

  test('notification categories serialize native actions and text input',
      () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'notification.categories');
      expect(call.arguments, {
        'categories': [
          {
            'identifier': 'MESSAGE',
            'actions': [
              {
                'identifier': 'REPLY',
                'title': 'Reply',
                'style': 'foreground',
                'textInputButtonTitle': 'Send',
                'textInputPlaceholder': 'Write a reply',
              },
              {
                'identifier': 'DELETE',
                'title': 'Delete',
                'style': 'destructive',
              },
            ],
            'intentIdentifiers': ['com.example.reply'],
            'customDismissAction': true,
            'allowInCarPlay': false,
          },
        ],
      });
      return null;
    });

    await BloomNativeSystemExperiences.registerNotificationCategories([
      BloomNativeNotificationCategory(
        identifier: 'MESSAGE',
        actions: const [
          BloomNativeNotificationAction(
            identifier: 'REPLY',
            title: 'Reply',
            style: BloomNativeNotificationActionStyle.foreground,
            textInputButtonTitle: 'Send',
            textInputPlaceholder: 'Write a reply',
          ),
          BloomNativeNotificationAction(
            identifier: 'DELETE',
            title: 'Delete',
            style: BloomNativeNotificationActionStyle.destructive,
          ),
        ],
        intentIdentifiers: const ['com.example.reply'],
        customDismissAction: true,
      ),
    ]);

    expect(
      () => BloomNativeNotificationAction(
        identifier: 'bad',
        title: 'Bad',
        textInputButtonTitle: 'Send',
      ).toMap(),
      throwsArgumentError,
    );
  });

  test('local notifications pass rich content to UserNotifications', () async {
    MethodCall? received;
    messenger.setMockMethodCallHandler(channel, (call) async {
      received = call;
      return null;
    });

    await BloomNativeSystemExperiences.scheduleNotification(
      identifier: 'invoice',
      title: 'Invoice ready',
      subtitle: 'Acme',
      body: 'Tap to review',
      fireDate: DateTime.now().add(const Duration(hours: 1)),
      userInfo: const {'invoiceId': 'inv-17', 'priority': 2},
      categoryIdentifier: 'INVOICE',
      threadIdentifier: 'billing',
      interruptionLevel: BloomNativeNotificationInterruptionLevel.timeSensitive,
      relevanceScore: 0.75,
      attachments: [
        BloomNativeNotificationAttachment(
            fileUrl: Uri.file('/tmp/invoice.pdf')),
      ],
    );

    expect(received?.method, 'notification.schedule');
    final arguments = received!.arguments as Map<Object?, Object?>;
    expect(arguments['subtitle'], 'Acme');
    expect(arguments['userInfo'], {'invoiceId': 'inv-17', 'priority': 2});
    expect(arguments['categoryIdentifier'], 'INVOICE');
    expect(arguments['threadIdentifier'], 'billing');
    expect(arguments['interruptionLevel'], 'timeSensitive');
    expect(arguments['relevanceScore'], 0.75);
    expect(arguments['attachments'], [
      {'url': 'file:///tmp/invoice.pdf'},
    ]);
  });

  test('foreground presentation and APNs registration use native methods',
      () async {
    final methods = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      methods.add(call);
      return null;
    });

    await BloomNativeSystemExperiences.setForegroundPresentationOptions(
      const BloomNativeForegroundPresentationOptions(
        banner: true,
        sound: true,
      ),
    );
    await BloomNativeSystemExperiences.registerForRemoteNotifications();
    await BloomNativeSystemExperiences.unregisterForRemoteNotifications();

    expect(methods.map((call) => call.method), [
      'notification.foregroundPresentation',
      'notification.apns.register',
      'notification.apns.unregister',
    ]);
    expect(methods.first.arguments, {
      'banner': true,
      'list': false,
      'sound': true,
      'badge': false,
    });
  });

  test('delivered notifications list and remove use notification center',
      () async {
    final methods = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      methods.add(call.method);
      if (call.method == 'notification.delivered') {
        return [
          {
            'identifier': 'invoice',
            'title': 'Invoice ready',
            'subtitle': 'Acme',
            'body': 'Tap to review',
            'categoryIdentifier': 'INVOICE',
            'threadIdentifier': 'billing',
            'userInfo': {'invoiceId': 'inv-17'},
            'interruptionLevel': 'timeSensitive',
            'relevanceScore': 0.75,
            'attachments': [
              {'identifier': 'invoice.pdf', 'url': 'file:///tmp/invoice.pdf'},
            ],
          },
        ];
      }
      return null;
    });

    final delivered =
        await BloomNativeSystemExperiences.deliveredNotifications();
    expect(delivered.single.subtitle, 'Acme');
    expect(delivered.single.userInfo['invoiceId'], 'inv-17');
    expect(delivered.single.interruptionLevel,
        BloomNativeNotificationInterruptionLevel.timeSensitive);
    expect(delivered.single.attachments.single['identifier'], 'invoice.pdf');
    await BloomNativeSystemExperiences.removeDeliveredNotifications(
        ['invoice']);
    await BloomNativeSystemExperiences.removeAllDeliveredNotifications();

    expect(methods, [
      'notification.delivered',
      'notification.removeDelivered',
      'notification.removeAllDelivered',
    ]);
  });

  test('notification settings and pending request maps decode explicitly',
      () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'notification.settings') {
        return {
          'authorization': 'provisional',
          'alertsEnabled': true,
          'badgesEnabled': false,
          'soundsEnabled': true,
        };
      }
      if (call.method == 'notification.pending') {
        return [
          {
            'identifier': 'reminder',
            'title': 'Check in',
            'body': 'An update is ready',
            'nextFireDate': 1800000000000,
          },
        ];
      }
      fail('Unexpected method ${call.method}');
    });

    final settings = await BloomNativeSystemExperiences.notificationSettings();
    expect(settings.authorization, BloomNativeNotificationStatus.provisional);
    expect(settings.alertsEnabled, isTrue);
    expect(settings.badgesEnabled, isFalse);
    final pending = await BloomNativeSystemExperiences.pendingNotifications();
    expect(pending, hasLength(1));
    expect(pending.single.identifier, 'reminder');
    expect(pending.single.nextFireDate!.millisecondsSinceEpoch, 1800000000000);
    expect(pending.single.subtitle, isEmpty);
    expect(pending.single.userInfo, isEmpty);
  });

  test('widget snapshots and live activities send codec-safe typed payloads',
      () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'activity.start') return 'activity-1';
      return null;
    });

    await BloomNativeSystemExperiences.updateWidget(
      appGroupIdentifier: 'group.example.app',
      kind: 'example.summary',
      snapshot: {
        'count': 3,
        'title': 'Ready',
        'items': ['one', 'two']
      },
    );
    final id = await BloomNativeSystemExperiences.startActivity(
      identifier: 'order-7',
      snapshot: {'title': 'Preparing'},
      requestPushToken: true,
      staleDate: DateTime.fromMillisecondsSinceEpoch(1800000000000),
      relevanceScore: 75,
    );
    await BloomNativeSystemExperiences.updateActivity(
      id: id,
      snapshot: {'title': 'On the way'},
      staleDate: DateTime.fromMillisecondsSinceEpoch(1800000300000),
      relevanceScore: 100,
    );
    await BloomNativeSystemExperiences.endActivity(
      id: id,
      finalSnapshot: {'title': 'Delivered'},
      dismissalPolicy: BloomNativeActivityDismissalPolicy.afterDate,
      dismissalDate: DateTime.fromMillisecondsSinceEpoch(1800003600000),
    );

    expect(id, 'activity-1');
    expect(calls.map((call) => call.method), [
      'widget.update',
      'activity.start',
      'activity.update',
      'activity.end',
    ]);
    expect(calls[1].arguments, {
      'identifier': 'order-7',
      'snapshot': {'title': 'Preparing'},
      'requestPushToken': true,
      'staleDate': 1800000000000,
      'relevanceScore': 75.0,
    });
    expect(calls[2].arguments, {
      'id': 'activity-1',
      'snapshot': {'title': 'On the way'},
      'staleDate': 1800000300000,
      'relevanceScore': 100.0,
    });
    expect(calls[3].arguments, {
      'id': 'activity-1',
      'snapshot': {'title': 'Delivered'},
      'dismissalPolicy': 'afterDate',
      'dismissalDate': 1800003600000,
    });
  });

  test('Live Activity options keep defaults and validate scores and dismissal',
      () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'activity.start') return 'activity-default';
      return null;
    });

    await BloomNativeSystemExperiences.startActivity(
      identifier: 'default',
      snapshot: const {},
    );
    await BloomNativeSystemExperiences.endActivity(id: 'activity-default');
    await BloomNativeSystemExperiences.endActivity(
      id: 'activity-default',
      dismissalPolicy: BloomNativeActivityDismissalPolicy.immediate,
    );

    expect(calls[0].arguments, {
      'identifier': 'default',
      'snapshot': <String, Object?>{},
      'requestPushToken': false,
      'relevanceScore': 0.0,
    });
    expect(calls[1].arguments, {
      'id': 'activity-default',
      'dismissalPolicy': 'defaultPolicy',
    });
    expect(calls[2].arguments, {
      'id': 'activity-default',
      'dismissalPolicy': 'immediate',
    });
    await expectLater(
      BloomNativeSystemExperiences.startActivity(
        identifier: 'bad-score',
        snapshot: const {},
        relevanceScore: double.infinity,
      ),
      throwsArgumentError,
    );
    await expectLater(
      BloomNativeSystemExperiences.endActivity(
        id: 'activity-default',
        dismissalPolicy: BloomNativeActivityDismissalPolicy.afterDate,
      ),
      throwsArgumentError,
    );
    await expectLater(
      BloomNativeSystemExperiences.endActivity(
        id: 'activity-default',
        dismissalDate: DateTime.now(),
      ),
      throwsArgumentError,
    );
  });

  test('push-to-start token observation is opt-in and can be stopped',
      () async {
    final methods = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      methods.add(call.method);
      return null;
    });

    await BloomNativeSystemExperiences.startPushToStartTokenUpdates();
    await BloomNativeSystemExperiences.stopPushToStartTokenUpdates();

    expect(methods, [
      'activity.pushToStartTokenUpdates.start',
      'activity.pushToStartTokenUpdates.stop',
    ]);
  });

  test('invalid app groups, snapshots, and notification times fail in Dart',
      () {
    expect(
      () => BloomNativeSystemExperiences.validateAppGroup('team.app'),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeSystemExperiences.updateWidget(
        appGroupIdentifier: 'group.example.app',
        kind: 'example.widget',
        snapshot: {'bad': Object()},
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeSystemExperiences.scheduleNotification(
        identifier: 'past',
        title: 'Reminder',
        body: '',
        fireDate: DateTime.now().subtract(const Duration(seconds: 1)),
      ),
      throwsArgumentError,
    );
  });

  test('system events decode notification and activity lifecycle payloads', () {
    final event = BloomNativeSystemEvent.fromMessage({
      'type': 'activity.state',
      'payload': {'id': 'activity-1', 'state': 'active'},
    });
    expect(event.type, 'activity.state');
    expect(event.payload['state'], 'active');
    final activityToken = BloomNativeSystemEvent.fromMessage({
      'type': 'activity.pushToken',
      'payload': {
        'id': 'activity-1',
        'identifier': 'order-7',
        'token': '00a1ff',
      },
    });
    expect(activityToken.payload['id'], 'activity-1');
    expect(activityToken.payload['token'], '00a1ff');
    final pushToStartToken = BloomNativeSystemEvent.fromMessage({
      'type': 'activity.pushToStartToken',
      'payload': {'token': '0011ff'},
    });
    expect(pushToStartToken.payload['token'], '0011ff');
    final token = BloomNativeSystemEvent.fromMessage({
      'type': 'notification.apnsToken',
      'payload': {'token': '00a1ff'},
    });
    expect(token.payload['token'], '00a1ff');
    final failure = BloomNativeSystemEvent.fromMessage({
      'type': 'notification.apnsRegistrationFailed',
      'payload': {'domain': 'NSOSStatusErrorDomain', 'code': -1},
    });
    expect(failure.payload['code'], -1);
    expect(
      () => BloomNativeSystemEvent.fromMessage('invalid'),
      throwsFormatException,
    );
  });
}
