import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:bloom_native_ui/src/native/event_state.dart';
import 'package:bloom_native_ui/src/native_host.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('native hierarchy is codec compatible and omits callbacks/null props',
      () {
    final root = BloomNativeNavigation(
        title: 'Settings',
        child: BloomNativeForm(children: [
          BloomNativeTextField(
              placeholder: 'Name', value: 'Ada', onChanged: (_) {}),
          BloomNativeToggle(
              label: 'Notifications', value: true, onChanged: (_) {}),
        ]));
    final map = root.toMap();
    expect(
        const StandardMessageCodec()
            .decodeMessage(const StandardMessageCodec().encodeMessage(map)),
        map);
    expect((map['props'] as Map).containsKey('searchText'), isFalse);
    expect(map.containsKey('events'), isFalse);
    expect(((map['slots'] as Map)['content'] as Map)['type'], 'form');
  });

  test('native scroll targets expose controlled position, snapping and events',
      () {
    String? targetId = 'card-2';
    bool? visible;
    final tree = BloomNativeTree(BloomNativeScrollView(
      targetId: targetId,
      targetBehavior: BloomNativeScrollTargetBehavior.viewAligned,
      anchor: BloomNativeScrollAnchor.center,
      onTargetChanged: (value) => targetId = value,
      child: BloomNativeColumn(children: [
        BloomNativeScrollTarget(
            id: 'card-1',
            child: BloomNativeText('One'),
            onVisibilityChanged: (value) => visible = value),
        BloomNativeScrollTarget(id: 'card-2', child: BloomNativeText('Two')),
      ]),
    ));

    expect(tree.root['props'], {
      'axis': 'vertical',
      'showsIndicators': true,
      'targetId': 'card-2',
      'targetBehavior': 'viewAligned',
      'anchor': 'center',
    });
    final column = (tree.root['slots'] as Map)['content'] as Map;
    final firstTarget = (column['children'] as List).first as Map;
    expect(firstTarget['props']['targetId'], 'card-1');
    expect(
        tree.dispatch({
          'id': tree.root['id'],
          'name': 'target',
          'value': 'card-1',
        }),
        isTrue);
    expect(
        tree.dispatch({
          'id': firstTarget['id'],
          'name': 'visibility',
          'value': true,
        }),
        isTrue);
    expect(targetId, 'card-1');
    expect(visible, isTrue);
  });

  test('native scroll targets validate IDs and visibility thresholds', () {
    expect(
        () => BloomNativeScrollTarget(id: '', child: BloomNativeText('Empty')),
        throwsArgumentError);
    expect(
        () => BloomNativeScrollTarget(
            id: 'target',
            child: BloomNativeText('Invalid threshold'),
            visibilityThreshold: double.nan),
        throwsArgumentError);
    expect(
        () => BloomNativeScrollTarget(
            id: 'target',
            child: BloomNativeText('Out of range'),
            visibilityThreshold: 1.1),
        throwsArgumentError);
    expect(
        () => BloomNativeScrollView(
              targetId: '',
              child: BloomNativeText('Empty initial target'),
            ),
        throwsArgumentError);
    expect(
        () => BloomNativeScrollView(
              child: BloomNativeColumn(children: [
                BloomNativeScrollTarget(
                    id: 'same', child: BloomNativeText('First')),
                BloomNativeScrollTarget(
                    id: 'same', child: BloomNativeText('Second')),
              ]),
            ),
        throwsArgumentError);
  });

  test('malformed native scroll events do not reach Dart callbacks', () {
    var targetChanges = 0;
    var visibilityChanges = 0;
    final tree = BloomNativeTree(BloomNativeScrollView(
      child: BloomNativeScrollTarget(
        id: 'card',
        child: BloomNativeText('Card'),
        onVisibilityChanged: (_) => visibilityChanges++,
      ),
      onTargetChanged: (_) => targetChanges++,
    ));
    final target = (tree.root['slots'] as Map)['content'] as Map;
    tree.dispatch({'id': tree.root['id'], 'name': 'target', 'value': 42});
    tree.dispatch({'id': target['id'], 'name': 'visibility', 'value': 'yes'});
    expect(targetChanges, 0);
    expect(visibilityChanges, 0);
  });

  test('accessibility semantics and actions use native events', () {
    var pressed = 0;
    BloomNativeAccessibilityAdjustment? adjustment;
    bool? accessibilityFocus;
    final root = BloomNativeText('Delivery').accessibility(
      value: '80 percent',
      identifier: 'delivery-summary',
      children: BloomNativeAccessibilityChildren.combine,
      traits: {BloomNativeAccessibilityTrait.header},
      actions: [
        BloomNativeAccessibilityAction(
          id: 'details',
          label: 'Show details',
          onPressed: () => pressed++,
        )
      ],
      onAdjust: (value) => adjustment = value,
      focused: true,
      onFocusChanged: (value) => accessibilityFocus = value,
    );
    final tree = BloomNativeTree(root);
    expect((tree.root['props'] as Map)['value'], '80 percent');
    expect((tree.root['props'] as Map)['accessibilityFocused'], isTrue);
    expect((tree.root['props'] as Map)['actions'], [
      {'id': 'details', 'label': 'Show details'}
    ]);
    expect(() => const StandardMessageCodec().encodeMessage(tree.root),
        returnsNormally);
    tree.dispatch(
        {'id': tree.root['id'], 'name': 'action', 'value': 'details'});
    tree.dispatch(
        {'id': tree.root['id'], 'name': 'action', 'value': 'unknown'});
    tree.dispatch(
        {'id': tree.root['id'], 'name': 'adjust', 'value': 'increment'});
    tree.dispatch({
      'id': tree.root['id'],
      'name': 'accessibilityFocus',
      'value': true,
    });
    expect(pressed, 1);
    expect(adjustment, BloomNativeAccessibilityAdjustment.increment);
    expect(accessibilityFocus, isTrue);
    expect(
        () => BloomNativeText('x').accessibility(actions: [
              BloomNativeAccessibilityAction(
                  id: 'same', label: 'One', onPressed: () {}),
              BloomNativeAccessibilityAction(
                  id: 'same', label: 'Two', onPressed: () {}),
            ]),
        throwsArgumentError);
  });

  test(
      'keyed reorder preserves control identity and routes to the right callback',
      () {
    final calls = <String>[];
    BloomNativeNode button(String key) => BloomNativeButton(
        key: key, label: key, onPressed: () => calls.add(key));
    final before = BloomNativeTree(
        BloomNativeRow(children: [button('one'), button('two')]));
    final after = BloomNativeTree(
        BloomNativeRow(children: [button('two'), button('one')]));
    final id = ((before.root['children'] as List)[1] as Map)['id'];
    expect(((after.root['children'] as List)[0] as Map)['id'], id);
    expect(after.dispatch({'id': id, 'name': 'press'}), isTrue);
    expect(calls, ['two']);
  });

  test('keys cannot collide with index or named-slot paths', () {
    final map = BloomNativeNode(type: 'custom', children: [
      BloomNativeText('first'),
      BloomNativeText('keyed', key: 'i:0/s:content'),
    ], slots: {
      'content': BloomNativeText('slot')
    }).toMap();
    final ids = [
      for (final child in map['children'] as List) (child as Map)['id'],
      ((map['slots'] as Map)['content'] as Map)['id']
    ];
    expect(ids.toSet().length, 3);
  });

  test('duplicate sibling keys are rejected in release too', () {
    expect(
        () => BloomNativeRow(children: [
              BloomNativeText('A', key: 'x'),
              BloomNativeText('B', key: 'x')
            ]).toMap(),
        throwsArgumentError);
  });

  test('events use current callbacks without serializing closures', () {
    var value = '';
    final previous = BloomNativeTree(
        BloomNativeButton(label: 'Same', onPressed: () => value = 'old'));
    final current = BloomNativeTree(
        BloomNativeButton(label: 'Same', onPressed: () => value = 'new'));
    expect(previous.root, current.root);
    current.dispatch({'id': 'root', 'name': 'press'});
    expect(value, 'new');
  });

  test('removed-node, malformed and unknown events are ignored', () {
    final tree = BloomNativeTree(BloomNativeText('Hello'));
    for (final message in [
      null,
      'bad',
      {'id': 2, 'name': 'press'},
      {'id': 'root', 'name': 'unknown'},
      {'id': 'removed', 'name': 'press'}
    ]) {
      expect(tree.dispatch(message), isFalse);
    }
  });

  test('native events inside a presented tree route to Dart', () {
    var closed = false;
    var pressed = false;
    final tree = BloomNativeTree(BloomNativePresentation(
        child: BloomNativeText('Page'),
        isPresented: true,
        content:
            BloomNativeButton(label: 'Done', onPressed: () => pressed = true),
        onDismiss: () => closed = true));
    final modal = (tree.root['slots'] as Map)['presented'] as Map;
    tree.dispatch({'id': modal['id'], 'name': 'press'});
    tree.dispatch({'id': 'root', 'name': 'dismiss'});
    expect(pressed, isTrue);
    expect(closed, isTrue);
  });

  test('invalid ranges, selections and non-codec values fail early', () {
    expect(
        () => BloomNativeSlider(value: 0, min: 1, max: 0), throwsArgumentError);
    expect(() => BloomNativeStepper(label: 'Count', value: 1, step: 0),
        throwsArgumentError);
    expect(
        () => BloomNativePicker(label: 'Empty', options: [], selectedIndex: 0),
        throwsArgumentError);
    expect(
        () => BloomNativeTabs(selectedId: 'missing', tabs: [
              BloomNativeTab(
                  id: 'home', label: 'Home', child: BloomNativeText('Home')),
            ]),
        throwsArgumentError);
    expect(
        () => BloomNativeNode(type: 'custom', props: {'bad': Object()}).toMap(),
        throwsArgumentError);
    expect(
        () =>
            BloomNativeNode(type: 'custom', props: {'bad': double.nan}).toMap(),
        throwsArgumentError);
  });

  test('date events preserve the caller UTC convention', () {
    DateTime? selected;
    final tree = BloomNativeTree(BloomNativeDatePicker(
        label: 'Date',
        value: DateTime.utc(2026),
        onChanged: (v) => selected = v));
    tree.dispatch({'id': 'root', 'name': 'change', 'value': 1767225600000.0});
    expect(selected?.isUtc, isTrue);
    expect(selected?.millisecondsSinceEpoch, 1767225600000);
  });

  test('event acknowledgements reject stale echoes and snapshot revisions', () {
    final state = NativeEventState();
    final tree = BloomNativeTree(BloomNativeText('root'));
    expect(state.accept({'id': 'root', 'name': 'change', 'revision': 2}, tree),
        isTrue);
    final snapshot = state.snapshot;
    expect(state.accept({'id': 'root', 'name': 'change', 'revision': 1}, tree),
        isFalse);
    expect(state.accept({'id': 'root', 'name': 'change', 'revision': 2}, tree),
        isFalse);
    expect(state.accept({'id': 'root', 'name': 'change', 'revision': 3}, tree),
        isTrue);
    expect(snapshot, {'root': 2});
    expect(state.snapshot, {'root': 3});
    expect(state.accept({'id': 'root', 'revision': 4}, tree), isFalse);
    expect(
        state.accept({'id': 'removed', 'name': 'change', 'revision': 4}, tree),
        isFalse);
    state.clear();
    expect(state.accept({'id': 'root', 'name': 'change', 'revision': 1}, tree),
        isTrue);
  });

  test('removed controls do not retain acknowledgements', () {
    final state = NativeEventState();
    final tree = BloomNativeTree(
        BloomNativeRow(children: [BloomNativeText('Child', key: 'child')]));
    final id = ((tree.root['children'] as List).first as Map)['id'];
    expect(state.accept({'id': id, 'name': 'change', 'revision': 1}, tree),
        isTrue);
    state.prune(BloomNativeTree(BloomNativeRow(children: [])));
    expect(state.snapshot, isEmpty);
  });

  testWidgets('non-native desktop uses the explicit fallback', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: BloomNativeView(
            height: 80,
            child: BloomNativeText('Native'),
            fallback: const Text('Fallback'))));
    expect(find.text('Fallback'), findsOneWidget);
    expect(find.byType(UiKitView), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('native host forwards application locale and text direction',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
        SystemChannels.platform_views, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(
        SystemChannels.platform_views, null));
    await tester.pumpWidget(Localizations(
      locale: const Locale('ar'),
      delegates: const [DefaultWidgetsLocalizations.delegate],
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: BloomNativeView(
          gestureMode: BloomNativeGestureMode.cooperative,
          child: BloomNativeText('مرحبا'),
        ),
      ),
    ));
    final host = tester.widget<NativeViewHost>(find.byType(NativeViewHost));
    expect(host.props['layoutDirection'], 'rtl');
    expect(host.props['locale'], 'ar');
    expect(host.claimGestures, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = null;
  });
}
