import 'package:bloom_native_ui/src/native/content.dart';
import 'package:bloom_native_ui/src/native/interactions.dart';
import 'package:bloom_native_ui/src/native/node.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('system chrome preferences can independently inherit and auto-hide home',
      () {
    final node = BloomNativeSystemUi(
      homeIndicatorAutoHidden: true,
      child: BloomNativeText('Immersive content'),
    );
    expect(node.toMap()['type'], 'nativeStatusBar');
    expect(node.toMap()['props'], {'homeIndicatorAutoHidden': true});
  });
  test('native text view serializes semantic text, detectors and edit actions',
      () {
    String? changed;
    BloomNativeTextSelection? selection;
    List<BloomNativeTextSelection>? selections;
    String? editAction;
    String? link;
    final text = BloomNativeTextView(
      value: 'Read https://example.com',
      style: BloomNativeTextStyle.callout,
      selectable: true,
      dataDetectors: const [BloomNativeDataDetector.link],
      editMenuActions: const [
        BloomNativeEditMenuAction(id: 'translate', title: 'Translate'),
      ],
      onChanged: (value) => changed = value,
      onSelectionChanged: (value) => selection = value,
      onSelectionsChanged: (value) => selections = value,
      onEditAction: (value) => editAction = value,
      onLinkTapped: (value) => link = value,
    );
    final tree = BloomNativeTree(text);
    final map = tree.root;
    final props = map['props'] as Map;
    expect(map['type'], 'nativeTextView');
    expect(props['style'], 'callout');
    expect(props['dataDetectors'], ['link']);
    expect(props['editMenuActions'], [
      {'id': 'translate', 'title': 'Translate'},
    ]);

    expect(tree.dispatch({'id': 'root', 'name': 'change', 'value': 'Updated'}),
        isTrue);
    expect(
        tree.dispatch({
          'id': 'root',
          'name': 'selection',
          'value': [
            {'location': 2, 'length': 4, 'text': 'ad L'},
            {'location': 9, 'length': 3, 'text': 'ice'},
          ],
        }),
        isTrue);
    expect(
        tree.dispatch(
            {'id': 'root', 'name': 'editAction', 'value': 'translate'}),
        isTrue);
    expect(
        tree.dispatch(
            {'id': 'root', 'name': 'link', 'value': 'https://example.com'}),
        isTrue);
    expect(changed, 'Updated');
    expect(selection?.location, 2);
    expect(selection?.length, 4);
    expect(selection?.text, 'ad L');
    expect(selections?.map((item) => item.location), [2, 9]);
    expect(editAction, 'translate');
    expect(link, 'https://example.com');
  });

  test('native menu bar emits command ids and stays message-codec safe', () {
    String? command;
    final menu = BloomNativeMenuBar(
      namespace: 'editor',
      menus: [
        BloomNativeMenuBarMenu(
          id: 'document',
          title: 'Document',
          commands: [
            BloomNativeMenuBarCommand(
              id: 'new',
              title: 'New',
              shortcut: 'n',
              modifiers: const {BloomNativeMenuKeyModifier.command},
            ),
          ],
        ),
      ],
      onCommand: (value) => command = value,
    );
    final tree = BloomNativeTree(menu);
    expect(
      const StandardMessageCodec().decodeMessage(
        const StandardMessageCodec().encodeMessage(tree.root),
      ),
      tree.root,
    );
    expect((tree.root['props'] as Map)['namespace'], 'editor');
    expect(tree.dispatch({'id': 'root', 'name': 'command', 'value': 'new'}),
        isTrue);
    expect(command, 'new');
  });

  test('status bar wrapper serializes native visibility and child hierarchy',
      () {
    final status = BloomNativeStatusBar(
      child: BloomNativeText('Content'),
      visible: false,
    );
    expect(status.toMap()['type'], 'nativeStatusBar');
    expect(status.toMap()['props'], {'visible': false});
    expect((status.toMap()['slots'] as Map)['content']['type'], 'text');
  });

  test('native text and menu constructors reject ambiguous identifiers', () {
    expect(
      () => BloomNativeTextView(
        value: 'text',
        editable: false,
        selectable: false,
        dataDetectorsEnabled: true,
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeTextView(
        value: 'text',
        editMenuActions: const [
          BloomNativeEditMenuAction(id: 'copy', title: 'One'),
          BloomNativeEditMenuAction(id: 'copy', title: 'Two'),
        ],
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeMenuBar(
        namespace: '',
        menus: [
          BloomNativeMenuBarMenu(
            id: 'menu',
            title: 'Menu',
            commands: [BloomNativeMenuBarCommand(id: 'run', title: 'Run')],
          ),
        ],
      ),
      throwsArgumentError,
    );
  });
}
