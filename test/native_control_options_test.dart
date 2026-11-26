import 'package:bloom_native_ui/src/native/controls.dart';
import 'package:bloom_native_ui/src/native/node.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('iOS control options serialize as typed values and dispatch events', () {
    double? sliderValue;
    final tree = BloomNativeTree(BloomNativeNode(type: 'row', children: [
      BloomNativeSlider(
        label: 'Balance',
        value: 0.5,
        min: 0,
        max: 1,
        step: 0.25,
        neutralValue: 0.5,
        enabledBounds: const BloomNativeSliderRange(min: 0.25, max: 0.75),
        ticks: const [
          BloomNativeSliderTick(value: 0.25, label: 'Left'),
          BloomNativeSliderTick(value: 0.75, label: 'Right'),
        ],
        showsThumb: false,
        onChanged: (value) => sliderValue = value,
      ),
      BloomNativeToggle(
        label: 'Compact mode',
        value: true,
        style: BloomNativeToggleStyle.button,
      ),
      BloomNativeButton(
        label: 'Confirm',
        style: BloomNativeButtonStyle.glassProminent,
        size: BloomNativeControlSize.extraLarge,
        onPressed: () {},
      ),
    ]));
    final slider = (tree.root['children'] as List).first as Map;
    final props = slider['props'] as Map;
    expect(props['neutralValue'], 0.5);
    expect(props['enabledMin'], 0.25);
    expect(props['enabledMax'], 0.75);
    expect(props['showsThumb'], isFalse);
    expect(props['ticks'], [
      {'value': 0.25, 'label': 'Left'},
      {'value': 0.75, 'label': 'Right'},
    ]);
    expect(
        const StandardMessageCodec().decodeMessage(
          const StandardMessageCodec().encodeMessage(tree.root),
        ),
        tree.root);
    expect(
      tree.dispatch({'id': slider['id'], 'name': 'change', 'value': 0.75}),
      isTrue,
    );
    expect(sliderValue, 0.75);
    final toggle = (tree.root['children'] as List)[1] as Map;
    expect((toggle['props'] as Map)['style'], 'button');
    final button = (tree.root['children'] as List)[2] as Map;
    expect((button['props'] as Map)['style'], 'glassProminent');
    expect((button['props'] as Map)['size'], 'extraLarge');
  });

  test(
      'textfield serializes native autofill, keyboard, focus and submit options',
      () {
    String? changed;
    String? submitted;
    bool? focused;
    final field = BloomNativeTextField(
      placeholder: 'Email',
      value: '',
      keyboard: BloomNativeKeyboard.email,
      capitalization: BloomNativeTextCapitalization.none,
      contentType: BloomNativeTextInputContentType.emailAddress,
      submitLabel: BloomNativeSubmitLabel.next,
      focused: true,
      onChanged: (value) => changed = value,
      onSubmitted: (value) => submitted = value,
      onFocusChanged: (value) => focused = value,
    );
    final tree = BloomNativeTree(field);
    final props = tree.root['props'] as Map;
    expect(props['keyboard'], 'email');
    expect(props['capitalization'], 'none');
    expect(props['contentType'], 'emailAddress');
    expect(props['submitLabel'], 'next');
    expect(props['focused'], isTrue);
    tree.dispatch({'id': 'root', 'name': 'change', 'value': 'a@b.test'});
    tree.dispatch({'id': 'root', 'name': 'submit', 'value': 'a@b.test'});
    tree.dispatch({'id': 'root', 'name': 'focus', 'value': false});
    expect(changed, 'a@b.test');
    expect(submitted, 'a@b.test');
    expect(focused, isFalse);
  });

  test('text editor read-only mode keeps optional selection and focus settings',
      () {
    bool? focused;
    final tree = BloomNativeTree(BloomNativeTextEditor(
      value: 'Read only copy',
      focused: true,
      readOnly: true,
      selectable: true,
      onFocusChanged: (value) => focused = value,
    ));
    expect(tree.root['props'], containsPair('readOnly', true));
    expect(tree.root['props'], containsPair('selectable', true));
    tree.dispatch({'id': 'root', 'name': 'focus', 'value': false});
    expect(focused, isFalse);
  });

  test('editable text editor exposes native keyboard and autofill options', () {
    final tree = BloomNativeTree(BloomNativeTextEditor(
      value: '',
      keyboard: BloomNativeKeyboard.email,
      capitalization: BloomNativeTextCapitalization.none,
      contentType: BloomNativeTextInputContentType.emailAddress,
      autocorrect: false,
      onChanged: (_) {},
    ));
    expect(tree.root['props'], containsPair('keyboard', 'email'));
    expect(tree.root['props'], containsPair('capitalization', 'none'));
    expect(tree.root['props'], containsPair('contentType', 'emailAddress'));
    expect(tree.root['props'], containsPair('autocorrect', false));
  });

  test('focus-only text controls stay focusable without losing editor changes',
      () {
    bool? fieldFocus;
    bool? editorFocus;
    final fieldTree = BloomNativeTree(BloomNativeTextField(
      placeholder: 'Search',
      value: '',
      onFocusChanged: (value) => fieldFocus = value,
    ));
    final editorTree = BloomNativeTree(BloomNativeTextEditor(
      value: 'Read-only content',
      onFocusChanged: (value) => editorFocus = value,
    ));

    expect(fieldTree.root['props'], containsPair('enabled', true));
    expect(editorTree.root['props'], containsPair('enabled', true));
    expect(editorTree.root['props'], containsPair('readOnly', true));
    fieldTree.dispatch({'id': 'root', 'name': 'focus', 'value': true});
    editorTree.dispatch({'id': 'root', 'name': 'focus', 'value': true});
    expect(fieldFocus, isTrue);
    expect(editorFocus, isTrue);
  });

  test('text editor without callbacks remains disabled unless read-only', () {
    final disabled = BloomNativeTree(BloomNativeTextEditor(value: 'Text'));
    final readOnly = BloomNativeTree(
      BloomNativeTextEditor(value: 'Text', readOnly: true),
    );

    expect(disabled.root['props'], containsPair('enabled', false));
    expect(readOnly.root['props'], containsPair('enabled', true));
    expect(readOnly.root['props'], containsPair('readOnly', true));
  });

  test('modern slider rejects invalid enabled bounds and tick positions', () {
    expect(
      () => BloomNativeSlider(
        value: 0.5,
        min: 0,
        max: 1,
        enabledBounds: const BloomNativeSliderRange(min: -1, max: 0.5),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeSlider(
        value: 0.5,
        min: 0,
        max: 1,
        step: 0.5,
        ticks: const [BloomNativeSliderTick(value: 0.25, label: 'Quarter')],
      ),
      throwsArgumentError,
    );
  });
}
