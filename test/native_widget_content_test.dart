import 'package:bloom_native_ui/src/native/components.dart';
import 'package:bloom_native_ui/src/native/content.dart';
import 'package:bloom_native_ui/src/native/controls.dart';
import 'package:bloom_native_ui/src/native/node.dart';
import 'package:bloom_native_ui/src/native/widget_content.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('dev.bloom.native_ui/system');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('serializes supported content into a static codec-safe node tree', () {
    final content = BloomNativeWidgetContent(
      BloomNativeColumn(
        spacing: 8,
        children: [
          BloomNativeRow(
            spacing: 6,
            children: [
              BloomNativeSymbol('cloud.sun.fill', size: 18),
              BloomNativeText(
                '72°',
                style: BloomNativeTextStyle.title2,
                bold: true,
                color: const Color(0xff3467ff),
              ),
            ],
          ),
          BloomNativeProgress(label: 'Forecast', value: 0.6),
          BloomNativeGauge(value: 0.6, label: 'Chance of rain'),
          BloomNativeImage(assetName: 'weather-mark', width: 24, height: 24),
          BloomNativeLink(
            title: 'Open forecast',
            url: Uri.parse('https://example.com/weather'),
          ),
        ],
      ),
    );

    final map = content.toMap();
    expect(map['type'], 'column');
    final children = map['children'] as List<Object?>;
    expect((children[0] as Map<Object?, Object?>)['type'], 'row');
    expect((children[1] as Map<Object?, Object?>)['type'], 'progress');
    expect((children[2] as Map<Object?, Object?>)['type'], 'gauge');
    expect((children[3] as Map<Object?, Object?>)['type'], 'asyncImage');
    expect((children[4] as Map<Object?, Object?>)['type'], 'link');
    expect(content.toActivitySnapshot(title: 'Weather')['content'], map);
  });

  test('widget helper stores title, detail, and serialized native content',
      () async {
    MethodCall? received;
    messenger.setMockMethodCallHandler(channel, (call) async {
      received = call;
      return null;
    });

    final content = BloomNativeWidgetContent(
      BloomNativeText('Hello', style: BloomNativeTextStyle.headline)
          .padding(10)
          .background(const Color(0xff112233)),
    );
    await updateWidgetContent(
      appGroupIdentifier: 'group.example.app',
      kind: 'example.weather',
      title: 'Forecast',
      detail: '72° and clear',
      deepLink: Uri.parse('bloom://weather/today'),
      content: content,
    );

    expect(received?.method, 'widget.update');
    final arguments = received!.arguments as Map<Object?, Object?>;
    expect(arguments['appGroupIdentifier'], 'group.example.app');
    expect(arguments['kind'], 'example.weather');
    expect(arguments['snapshot'], {
      'title': 'Forecast',
      'detail': '72° and clear',
      'deepLink': 'bloom://weather/today',
      'content': content.toMap(),
    });
  });

  test('rejects interactive, dynamic, and unsupported native nodes', () {
    expect(
      () => BloomNativeWidgetContent(
        BloomNativeNode(type: 'button', props: {'title': 'Tap'}),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeWidgetContent(
        BloomNativeNode(
          type: 'text',
          props: {'text': 'Dynamic'},
          events: {'tap': (_) {}},
        ),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeWidgetContent(
        BloomNativeImage(url: Uri.parse('https://example.com/image.png')),
      ),
      throwsArgumentError,
    );
  });

  test('rejects unsupported props and invalid static content values', () {
    expect(
      () => BloomNativeWidgetContent(
        BloomNativeNode(
            type: 'text', props: {'text': 'Hello', 'callback': true}),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeWidgetContent(
        BloomNativeProgress(value: 2),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeWidgetContent(
        BloomNativeNode(type: 'row', slots: {'content': BloomNativeText('x')}),
      ),
      throwsArgumentError,
    );
  });

  test('widget deep links accept web and custom URLs but reject file URLs',
      () async {
    MethodCall? received;
    messenger.setMockMethodCallHandler(channel, (call) async {
      received = call;
      return null;
    });
    final content = BloomNativeWidgetContent(BloomNativeText('Weather'));

    await updateWidgetContent(
      appGroupIdentifier: 'group.example.app',
      kind: 'example.weather',
      content: content,
      deepLink: Uri.parse('https://example.com/weather'),
    );
    expect(
      (received!.arguments as Map<Object?, Object?>)['snapshot'],
      containsPair('deepLink', 'https://example.com/weather'),
    );
    expect(
      () => updateWidgetContent(
        appGroupIdentifier: 'group.example.app',
        kind: 'example.weather',
        content: content,
        deepLink: Uri.parse('file:///tmp/private.txt'),
      ),
      throwsArgumentError,
    );
  });
}
