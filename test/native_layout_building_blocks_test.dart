import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
      'labeled content supports a title or a native label with arbitrary value',
      () {
    final row = BloomNativeLabeledContent(
      title: 'Version',
      child: BloomNativeText('1.0'),
    ).toMap();
    expect(row['type'], 'labeledContent');
    expect((row['props'] as Map)['title'], 'Version');
    expect((row['slots'] as Map).keys, ['content']);
    final custom = BloomNativeLabeledContent(
      label: BloomNativeLabel('Connection', systemImage: 'wifi'),
      child: BloomNativeToggle(label: 'Connected', value: true),
    );
    expect(custom.slots['label']!.type, 'label');
    expect(custom.slots['content']!.type, 'toggle');
    expect(() => BloomNativeLabeledContent(child: BloomNativeText('x')),
        throwsArgumentError);
    expect(
        () => BloomNativeLabeledContent(
            title: 'x',
            label: BloomNativeText('y'),
            child: BloomNativeText('z')),
        throwsArgumentError);
    expect(
        () =>
            BloomNativeLabeledContent(title: ' ', child: BloomNativeText('x')),
        throwsArgumentError);
  });

  test('control group preserves interactive children and native style values',
      () {
    var presses = 0;
    for (final style in BloomNativeControlGroupStyle.values) {
      final tree = BloomNativeTree(BloomNativeControlGroup(
        style: style,
        label: BloomNativeText('Actions'),
        controls: [
          BloomNativeButton(label: 'Copy', onPressed: () => presses++)
        ],
      ));
      expect((tree.root['props'] as Map)['style'], style.name);
      final child = (tree.root['children'] as List).single as Map;
      tree.dispatch({'id': child['id'], 'name': 'press'});
    }
    expect(presses, BloomNativeControlGroupStyle.values.length);
    expect(() => BloomNativeControlGroup(controls: []), throwsArgumentError);
  });

  test('adaptive fitting preserves ordered candidates and independent axes',
      () {
    for (final axis in BloomNativeFittingAxes.values) {
      final node = BloomNativeViewThatFits(axes: axis, candidates: [
        BloomNativeText('Detailed'),
        BloomNativeText('Compact')
      ]);
      expect(node.props['axes'], axis.name);
      final children = node.toMap()['children'] as List;
      expect((children.first['props'] as Map)['text'], 'Detailed');
      expect((children.last['props'] as Map)['text'], 'Compact');
    }
    expect(() => BloomNativeViewThatFits(candidates: []), throwsArgumentError);
  });

  test(
      'form styles serialize and availability events reject malformed payloads',
      () {
    BloomNativeAvailabilityIssue? issue;
    final node = BloomNativeForm(
        children: [BloomNativeText('Value')],
        style: BloomNativeFormStyle.columns,
        onUnavailable: (value) => issue = value);
    final tree = BloomNativeTree(node);
    expect((tree.root['props'] as Map)['style'], 'columns');
    tree.dispatch({'id': 'root', 'name': 'unavailable', 'value': 'bad'});
    expect(issue, isNull);
    tree.dispatch({
      'id': 'root',
      'name': 'unavailable',
      'value': {
        'feature': 'Form styles',
        'minimumOSVersion': '16.0',
        'currentOSVersion': '15.0',
        'message': 'Requires iOS 16.0',
      }
    });
    expect(issue!.minimumOSVersion, '16.0');
    expect(BloomNativeForm(children: []).props['style'], 'automatic');
  });
}
