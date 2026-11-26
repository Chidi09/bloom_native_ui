import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  await BloomNativeUi.initialize();
  runApp(BloomNativeUi.wrap(const SystemServicesCatalog()));
}

/// Configure the scratch host using tool/configure_ios_extensions.rb first.
/// Override these constants with --dart-define for a different host project.
const _group = String.fromEnvironment('BLOOM_APP_GROUP',
    defaultValue: 'group.dev.bloom.demo.nuiDemo');
const _kind = String.fromEnvironment('BLOOM_WIDGET_KIND',
    defaultValue: 'dev.bloom.demo.nuiDemo.widgets.snapshot');

class SystemServicesCatalog extends StatefulWidget {
  const SystemServicesCatalog({super.key});
  @override
  State<SystemServicesCatalog> createState() => _SystemServicesCatalogState();
}

class _SystemServicesCatalogState extends State<SystemServicesCatalog> {
  String _status = 'Ready';
  String? _activity;
  int _updates = 0;
  StreamSubscription<BloomNativeSystemEvent>? _subscription;

  @override
  void initState() {
    super.initState();
    _subscription = BloomNativeSystemExperiences.events.listen(
      (event) => _report(
          '${event.type}: ${event.payload['title'] ?? event.payload['state'] ?? ''}'),
      onError: (Object error) => _report('$error'),
    );
  }

  void _report(String value) {
    if (mounted) setState(() => _status = value);
  }

  Future<void> _run(Future<String> Function() action) async {
    try {
      _report(await action());
    } catch (error) {
      _report('$error');
    }
  }

  BloomNativeNode _action(String label, Future<String> Function() action) =>
      BloomNativeButton(
          label: label,
          style: BloomNativeButtonStyle.automatic,
          onPressed: () => unawaited(_run(action)));

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => WidgetsApp(
      color: const Color(0xff007aff),
      builder: (context, _) => BloomNativeView(
          child: BloomNativeNavigation(
              title: 'System services',
              child: BloomNativeList(children: [
                BloomNativeSection(title: 'Native result', children: [
                  BloomNativeText(_status, key: 'status', maxLines: 4)
                      .frame(height: 100),
                ]),
                BloomNativeSection(title: 'Notifications', children: [
                  _action('Request notification access', () async {
                    final granted = await BloomNativeSystemExperiences
                        .requestNotificationAuthorization();
                    return 'Notification access: $granted';
                  }),
                  _action('Notify in 5 seconds', () async {
                    await BloomNativeSystemExperiences
                        .setForegroundPresentationOptions(
                            const BloomNativeForegroundPresentationOptions(
                                banner: true, list: true));
                    await BloomNativeSystemExperiences.scheduleNotification(
                        identifier: 'bloom.catalog.notification',
                        title: 'Native Bloom notification',
                        body: 'Delivered by UserNotifications',
                        fireDate:
                            DateTime.now().add(const Duration(seconds: 5)));
                    return 'Scheduled';
                  }),
                  _action('Notify with image attachment', () async {
                    final image = File(
                        '${Directory.systemTemp.path}/bloom-notification-source.png');
                    await image.writeAsBytes(base64Decode(
                        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jR1sAAAAASUVORK5CYII='));
                    await BloomNativeSystemExperiences.scheduleNotification(
                        identifier: 'bloom.catalog.attachment',
                        title: 'Attachment copy check',
                        body: 'The source file must remain in the app.',
                        fireDate:
                            DateTime.now().add(const Duration(seconds: 5)),
                        attachments: [
                          BloomNativeNotificationAttachment(fileUrl: image.uri)
                        ]);
                    return 'Attachment scheduled; original exists: ${await image.exists()}';
                  }),
                  _action(
                      'Read pending notifications',
                      () async =>
                          '${(await BloomNativeSystemExperiences.pendingNotifications()).length} pending'),
                ]),
                BloomNativeSection(title: 'WidgetKit', children: [
                  _action(
                      'Check App Group',
                      () async =>
                          'App Group accessible: ${await BloomNativeSystemExperiences.validateAppGroup(_group)}'),
                  _action('Update widget snapshot', () async {
                    _updates++;
                    await BloomNativeSystemExperiences.updateWidget(
                        appGroupIdentifier: _group,
                        kind: _kind,
                        snapshot: {
                          'title': 'Bloom native widget',
                          'detail': 'Update $_updates from Dart'
                        });
                    return 'Widget snapshot $_updates written';
                  }),
                  _action('Write interactive widget', () async {
                    await updateWidgetContent(
                      appGroupIdentifier: _group,
                      kind: _kind,
                      content: BloomNativeWidgetContent(
                        BloomNativeColumn(children: [
                          BloomNativeText('Bloom native actions',
                              style: BloomNativeTextStyle.headline),
                          BloomNativeWidgetToggle(
                              title: 'Focus mode',
                              sharedKey: 'catalog.focus',
                              value: false),
                          BloomNativeWidgetButton.setBoolean(
                              title: 'Enable focus',
                              sharedKey: 'catalog.focus',
                              value: true),
                        ]).padding(12),
                      ),
                    );
                    return 'Interactive widget written';
                  }),
                  _action(
                      'Read widget focus value',
                      () async =>
                          'Widget focus: ${await BloomNativeWidgetActions.readBoolean(appGroupIdentifier: _group, key: 'catalog.focus')}'),
                  _action('Reload Control Center controls', () async {
                    await BloomNativeSystemExperiences.reloadControls();
                    return 'Control reload requested';
                  }),
                ]),
                BloomNativeSection(title: 'Live Activity', children: [
                  _action('Start Live Activity', () async {
                    _activity =
                        await BloomNativeSystemExperiences.startActivity(
                            identifier: 'Bloom delivery',
                            snapshot: {'detail': 'Preparing your order'});
                    return 'Started $_activity';
                  }),
                  _action('Update Live Activity', () async {
                    final id = _activity;
                    if (id == null) return 'Start an activity first';
                    await BloomNativeSystemExperiences.updateActivity(
                        id: id,
                        snapshot: {'detail': 'Your order is on its way'});
                    return 'Activity updated';
                  }),
                  _action('End Live Activity', () async {
                    final id = _activity;
                    if (id == null) return 'Start an activity first';
                    await BloomNativeSystemExperiences.endActivity(
                        id: id, finalSnapshot: {'detail': 'Delivered'});
                    _activity = null;
                    return 'Activity ended';
                  }),
                  _action(
                      'List activities',
                      () async =>
                          '${(await BloomNativeSystemExperiences.activities()).length} activities'),
                ]),
              ])),
          onError: _report));
}
