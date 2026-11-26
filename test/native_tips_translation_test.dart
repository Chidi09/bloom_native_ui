import 'package:bloom_native_ui/src/native/content.dart';
import 'package:bloom_native_ui/src/native/node.dart';
import 'package:bloom_native_ui/src/native/system_tips_translation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('translation can omit the native Replace action', () {
    final node = BloomNativeTranslationPresentation(
      child: BloomNativeText('Translate'),
      text: 'Hello',
      isPresented: false,
      onPresentedChanged: (_) {},
    );
    expect(node.props['hasReplacementHandler'], isFalse);
    expect(node.events.containsKey('replacement'), isFalse);
  });

  TestWidgetsFlutterBinding.ensureInitialized();
  const applicationChannel = MethodChannel('dev.bloom.native_ui/application');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(applicationChannel, null));

  test('TipKit configuration is explicit and sends the display frequency',
      () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(applicationChannel, (call) async {
      calls.add(call);
      return null;
    });

    await BloomNativeTips.configure(
      frequency: BloomNativeTipDisplayFrequency.weekly,
    );

    expect(calls, hasLength(1));
    expect(calls.single.method, 'tips.configure');
    expect(calls.single.arguments, {'frequency': 'weekly'});
  });

  test('TipKit nodes encode native content and actions through the codec', () {
    final node = BloomNativeTipView(
      key: 'editing-tip',
      id: 'editor.editing',
      title: 'Edit text',
      message: 'Select text to see formatting options.',
      systemImage: 'pencil',
      actions: const [
        BloomNativeTipAction(id: 'learn-more', title: 'Learn More')
      ],
      onAction: (_) {},
    );

    expect(node.type, 'tipView');
    expect(node.props, containsPair('tipId', 'editor.editing'));
    expect(node.props['actions'], [
      {'id': 'learn-more', 'title': 'Learn More'}
    ]);
    final encoded = node.toMap();
    expect(
      const StandardMessageCodec()
          .decodeMessage(const StandardMessageCodec().encodeMessage(encoded)),
      encoded,
    );
  });

  test('TipKit actions are typed and routed by native node id', () {
    String? selectedAction;
    final tree = BloomNativeTree(BloomNativeTipView(
      id: 'settings.tip',
      title: 'Settings',
      actions: const [BloomNativeTipAction(id: 'open-settings', title: 'Open')],
      onAction: (id) => selectedAction = id,
    ));

    expect(
      tree.dispatch({'id': 'root', 'name': 'action', 'value': 'open-settings'}),
      isTrue,
    );
    expect(selectedAction, 'open-settings');
    expect(tree.dispatch({'id': 'root', 'name': 'action', 'value': 4}), isTrue);
    expect(selectedAction, 'open-settings');
  });

  test('popover tips encode native content and route action ids', () {
    String? selectedAction;
    final popover = BloomNativePopoverTip(
      child: BloomNativeText('Edit'),
      id: 'editor.edit-button',
      title: 'Edit this item',
      message: 'Open the editor to make changes.',
      systemImage: 'pencil',
      actions: const [
        BloomNativeTipAction(id: 'open-editor', title: 'Open Editor'),
      ],
      arrowEdge: BloomNativeTipArrowEdge.bottom,
      onAction: (id) => selectedAction = id,
    );
    final encoded = popover.toMap();
    expect(popover.type, 'popoverTip');
    expect(popover.props['tipId'], 'editor.edit-button');
    expect(popover.props['arrowEdge'], 'bottom');
    expect(popover.slots['content']?.props['text'], 'Edit');
    expect(
      const StandardMessageCodec()
          .decodeMessage(const StandardMessageCodec().encodeMessage(encoded)),
      encoded,
    );

    final tree = BloomNativeTree(popover);
    expect(
      tree.dispatch({'id': 'root', 'name': 'action', 'value': 'open-editor'}),
      isTrue,
    );
    expect(selectedAction, 'open-editor');
  });

  test('translation presentation round-trips its controlled value and child',
      () {
    final node = BloomNativeTranslationPresentation(
      child: BloomNativeText('Bonjour'),
      text: 'Bonjour',
      isPresented: true,
      onPresentedChanged: (_) {},
      onReplacement: (_) {},
    );
    expect(node.type, 'translationPresentation');
    expect(node.slots['content']?.props['text'], 'Bonjour');
    expect(node.props, containsPair('isPresented', true));
    final encoded = node.toMap();
    expect(
      const StandardMessageCodec()
          .decodeMessage(const StandardMessageCodec().encodeMessage(encoded)),
      encoded,
    );
  });

  test('translation callbacks receive native dismissal and replacement events',
      () {
    bool? presented;
    String? replacement;
    final tree = BloomNativeTree(BloomNativeTranslationPresentation(
      child: BloomNativeText('Hello'),
      text: 'Hello',
      isPresented: true,
      onPresentedChanged: (value) => presented = value,
      onReplacement: (value) => replacement = value,
    ));

    expect(
      tree.dispatch(
          {'id': 'root', 'name': 'presentationChanged', 'value': false}),
      isTrue,
    );
    expect(
      tree.dispatch({'id': 'root', 'name': 'replacement', 'value': 'Bonjour'}),
      isTrue,
    );
    expect(presented, isFalse);
    expect(replacement, 'Bonjour');
  });

  test('TipKit and translation inputs reject invalid values', () {
    expect(
      () => BloomNativeTipView(id: '', title: 'Tip'),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeTipView(id: 'tip', title: 'Tip', actions: const [
        BloomNativeTipAction(id: 'same', title: 'One'),
        BloomNativeTipAction(id: 'same', title: 'Two'),
      ]),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeTranslationPresentation(
        child: BloomNativeText('Text'),
        text: '',
        isPresented: false,
        onPresentedChanged: (_) {},
        onReplacement: (_) {},
      ),
      throwsArgumentError,
    );
  });
}
