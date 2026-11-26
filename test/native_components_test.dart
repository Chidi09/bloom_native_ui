import 'package:bloom_native_ui/src/native/components.dart';
import 'package:bloom_native_ui/src/native/content.dart';
import 'package:bloom_native_ui/src/native/node.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('native labels support either a system symbol or custom icon content',
      () {
    final label = BloomNativeLabel(
      'Profile',
      icon: BloomNativeSymbol('person.crop.circle.fill'),
    );
    expect(label.type, 'label');
    expect(label.props, containsPair('title', 'Profile'));
    expect(label.slots['icon']?.type, 'symbol');
    expect(() => BloomNativeLabel('Profile'), throwsArgumentError);
    expect(
      () => BloomNativeLabel('Profile',
          systemImage: 'person', icon: BloomNativeText('Icon')),
      throwsArgumentError,
    );
  });

  test('component props encode through the standard message codec', () {
    final node = BloomNativeColumn(children: [
      BloomNativeImage(assetName: 'catalog-icon'),
      BloomNativeImage(
        url: Uri.parse('https://example.com/photo.png'),
        loading: BloomNativeText('Loading'),
        error: BloomNativeText('Unavailable'),
        width: 80,
      ),
      BloomNativeDisclosureGroup(
        title: 'Details',
        expanded: false,
        content: BloomNativeText('Description'),
      ),
      BloomNativeTable(
        columns: const [BloomNativeTableColumn(id: 'name', title: 'Name')],
        rows: const [
          <String, String>{'name': 'Ada'}
        ],
      ),
    ]);
    final map = node.toMap();
    expect(
      const StandardMessageCodec()
          .decodeMessage(const StandardMessageCodec().encodeMessage(map)),
      map,
    );
    expect((map['children'] as List).length, 4);
  });

  test('component callback payloads are typed and routed by node id', () {
    bool? expanded;
    Color? color;
    Set<DateTime>? dates;
    String? page;
    String? menuAction;
    final tree = BloomNativeColumn(children: [
      BloomNativeDisclosureGroup(
        key: 'disclosure',
        title: 'Advanced',
        expanded: false,
        content: BloomNativeText('Content'),
        onExpandedChanged: (value) => expanded = value,
      ),
      BloomNativeColorPicker(
        key: 'color',
        label: 'Tint',
        color: const Color(0xff123456),
        onChanged: (value) => color = value,
      ),
      BloomNativeMultiDatePicker(
        key: 'dates',
        selectedDates: {DateTime(2026, 1, 2)},
        onChanged: (value) => dates = value,
      ),
      BloomNativePageView(
        key: 'pages',
        selectedId: 'home',
        pages: [
          BloomNativePage(id: 'home', child: BloomNativeText('Home')),
          BloomNativePage(id: 'settings', child: BloomNativeText('Settings')),
        ],
        onSelected: (value) => page = value,
      ),
      BloomNativeContextMenu(
        key: 'menu',
        child: BloomNativeText('Target'),
        actions: const [BloomNativeContextAction(id: 'copy', title: 'Copy')],
        onSelected: (value) => menuAction = value,
      ),
    ]);
    final encoded = BloomNativeTree(tree);
    String id(String key) =>
        ((encoded.root['children'] as List).cast<Map>().firstWhere(
              (child) => child['id'].toString().endsWith('k:$key'),
            ))['id'] as String;
    expect(
        encoded.dispatch(
            {'id': id('disclosure'), 'name': 'change', 'value': true}),
        isTrue);
    expect(
        encoded.dispatch(
            {'id': id('color'), 'name': 'change', 'value': 0xffabcdef}),
        isTrue);
    expect(
        encoded.dispatch({
          'id': id('dates'),
          'name': 'change',
          'value': ['2026-02-03']
        }),
        isTrue);
    expect(
        encoded.dispatch(
            {'id': id('pages'), 'name': 'select', 'value': 'settings'}),
        isTrue);
    expect(
        encoded.dispatch({'id': id('menu'), 'name': 'select', 'value': 'copy'}),
        isTrue);
    expect(expanded, isTrue);
    expect(color, const Color(0xffabcdef));
    expect(dates, {DateTime(2026, 2, 3)});
    expect(page, 'settings');
    expect(menuAction, 'copy');
  });

  test('calendar dates and color values remain codec-safe', () {
    final node = BloomNativeColumn(children: [
      BloomNativeColorPicker(label: 'Color', color: const Color(0x80112233)),
      BloomNativeMultiDatePicker(selectedDates: {DateTime.utc(2026, 8, 9)}),
    ]);
    final children = node.toMap()['children'] as List;
    expect(((children[0] as Map)['props'] as Map)['value'], 0x80112233);
    expect(((children[1] as Map)['props'] as Map)['selected'], ['2026-08-09']);
  });

  test('older OS component availability callbacks are typed and routed', () {
    final unavailable = <String, BloomNativeAvailabilityIssue>{};
    final tree = BloomNativeColumn(children: [
      BloomNativeGrid(
        key: 'grid',
        children: const [],
        onUnavailable: (issue) => unavailable['grid'] = issue,
      ),
      BloomNativeGridRow(
        key: 'grid-row',
        children: const [],
        onUnavailable: (issue) => unavailable['grid-row'] = issue,
      ),
      BloomNativeGauge(
        key: 'gauge',
        value: .5,
        onUnavailable: (issue) => unavailable['gauge'] = issue,
      ),
      BloomNativeMultiDatePicker(
        key: 'dates',
        selectedDates: const {},
        onUnavailable: (issue) => unavailable['dates'] = issue,
      ),
      BloomNativeLazyGrid(key: 'lazy-grid', children: const [], count: 2),
    ]);
    final encoded = BloomNativeTree(tree);
    final children = encoded.root['children'] as List;
    String id(String key) => children.cast<Map>().firstWhere(
        (child) => child['id'].toString().endsWith('k:$key'))['id'] as String;
    for (final key in ['grid', 'grid-row', 'gauge', 'dates']) {
      expect(
        encoded.dispatch({
          'id': id(key),
          'name': 'unavailable',
          'value': {
            'feature': key,
            'minimumOSVersion': '16.0',
            'currentOSVersion': '15.8.2',
            'message': '$key requires iOS 16.0 or later.',
          },
        }),
        isTrue,
      );
      expect(unavailable[key]?.minimumOSVersion, '16.0');
      expect(unavailable[key]?.currentOSVersion, '15.8.2');
    }
    expect(unavailable['gauge']?.feature, 'gauge');
    expect(
      BloomNativeAvailabilityIssue.tryParse({
        'feature': 'Gauge',
        'minimumOSVersion': 16,
        'currentOSVersion': '15.8.2',
        'message': 'unsupported',
      }),
      isNull,
    );
    expect(
      ((children[4] as Map)['props'] as Map)['hasUnavailableHandler'],
      isNot(true),
    );
  });

  test('table selection and sorting callbacks decode typed native payloads',
      () {
    Set<String>? selection;
    BloomNativeTableSort? sort;
    final tree = BloomNativeTree(BloomNativeTable(
      columns: const [
        BloomNativeTableColumn(id: 'name', title: 'Name'),
        BloomNativeTableColumn(id: 'score', title: 'Score'),
      ],
      rows: const [
        {'name': 'Ada', 'score': '10'},
        {'name': 'Grace', 'score': '20'},
      ],
      rowIds: const ['ada', 'grace'],
      onSelectionChanged: (value) => selection = value,
      onSortChanged: (value) => sort = value,
    ));

    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'selection',
        'value': ['grace'],
      }),
      isTrue,
    );
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'sort',
        'value': {'columnId': 'score', 'ascending': false},
      }),
      isTrue,
    );
    expect(selection, {'grace'});
    expect(sort?.columnId, 'score');
    expect(sort?.ascending, isFalse);
  });

  test('table rejects uncontrolled controlled-state props', () {
    expect(
      () => BloomNativeTable(
        columns: const [BloomNativeTableColumn(id: 'name', title: 'Name')],
        rows: const [],
        selectedRowIds: const {},
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeTable(
        columns: const [BloomNativeTableColumn(id: 'name', title: 'Name')],
        rows: const [],
        controlsSort: true,
      ),
      throwsArgumentError,
    );
  });

  test('editable lists emit stable selection, delete, and move identities', () {
    Set<String>? selection;
    List<String>? deleted;
    BloomNativeListMove? move;
    final tree = BloomNativeTree(BloomNativeEditableList(
      rows: [
        BloomNativeCollectionRow(
            id: 'first', content: BloomNativeText('First')),
        BloomNativeCollectionRow(
            id: 'second', content: BloomNativeText('Second')),
      ],
      onSelectionChanged: (value) => selection = value,
      onDelete: (value) => deleted = value,
      onMove: (value) => move = value,
    ));
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'selection',
        'value': ['second']
      }),
      isTrue,
    );
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'delete',
        'value': ['first']
      }),
      isTrue,
    );
    expect(
      tree.dispatch({
        'id': 'root',
        'name': 'move',
        'value': {
          'rowIds': ['second'],
          'destination': 0,
        },
      }),
      isTrue,
    );
    expect(selection, {'second'});
    expect(deleted, ['first']);
    expect(move?.rowIds, ['second']);
    expect(move?.destination, 0);
    expect(
      () => tree.dispatch({'id': 'root', 'name': 'move', 'value': 'invalid'}),
      returnsNormally,
    );
    expect(
      () => tree.dispatch({
        'id': 'root',
        'name': 'move',
        'value': {
          'rowIds': ['not-a-string'],
          'destination': 'zero'
        },
      }),
      returnsNormally,
    );
    expect(move?.rowIds, ['second']);
    expect(move?.destination, 0);
  });

  test('component constructors reject malformed or unsupported inputs', () {
    expect(
      () => BloomNativeImage(url: Uri.parse('file:///tmp/photo.png')),
      throwsArgumentError,
    );
    expect(() => BloomNativeImage(), throwsArgumentError);
    expect(
      () => BloomNativeImage(
        assetName: 'asset',
        url: Uri.parse('https://example.com/photo.png'),
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeImage(
        url: Uri.parse('https://example.com/photo.png'),
        width: double.infinity,
      ),
      throwsArgumentError,
    );
    expect(
        () => BloomNativeLazyGrid(count: 0, children: []), throwsArgumentError);
    expect(
      () => BloomNativeGauge(value: 0, min: 1, max: 1),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeLink(title: 'Invalid', url: Uri.parse('/relative')),
      throwsArgumentError,
    );
    expect(
      () => BloomNativePageView(
        selectedId: 'missing',
        pages: [BloomNativePage(id: 'only', child: BloomNativeText('Page'))],
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeTable(
        columns: const [BloomNativeTableColumn(id: 'name', title: 'Name')],
        rows: const [
          <String, String>{'other': 'x'}
        ],
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeContextMenu(
        child: BloomNativeText('Target'),
        actions: const [
          BloomNativeContextAction(id: 'same', title: 'One'),
          BloomNativeContextAction(id: 'same', title: 'Two'),
        ],
      ),
      throwsArgumentError,
    );
  });

  test('refreshing state stays controlled by the Dart callback', () {
    bool? refreshing;
    final tree = BloomNativeTree(BloomNativeRefreshable(
      child: BloomNativeText('Rows'),
      isRefreshing: false,
      onRefreshingChanged: (value) => refreshing = value,
    ));
    expect(
        tree.dispatch({'id': 'root', 'name': 'change', 'value': true}), isTrue);
    expect(refreshing, isTrue);
    expect((tree.root['props'] as Map)['isRefreshing'], isFalse);
  });

  test('group boxes and hierarchical outlines stay codec-safe and emit ids',
      () {
    String? selected;
    final tree = BloomNativeTree(BloomNativeColumn(children: [
      BloomNativeGroupBox(
        label: BloomNativeText('Profile'),
        content: BloomNativeText('Ada Lovelace'),
      ),
      BloomNativeOutlineGroup(
        items: [
          BloomNativeOutlineItem(id: 'root', title: 'Root', children: [
            BloomNativeOutlineItem(id: 'child', title: 'Child'),
          ]),
        ],
        onSelected: (value) => selected = value,
      ),
    ]));
    expect(
      const StandardMessageCodec()
          .decodeMessage(const StandardMessageCodec().encodeMessage(tree.root)),
      tree.root,
    );
    final outline = (tree.root['children'] as List)[1] as Map;
    expect(
      tree.dispatch({'id': outline['id'], 'name': 'select', 'value': 'child'}),
      isTrue,
    );
    expect(selected, 'child');
  });

  test('label iOS 26 spacing options serialize and validate', () {
    final label = BloomNativeLabel(
      'Profile',
      systemImage: 'person',
      iconToTitleSpacing: 6,
      reservedIconWidth: 28,
    );
    expect(label.props['iconToTitleSpacing'], 6);
    expect(label.props['reservedIconWidth'], 28);
    expect(
      () => BloomNativeLabel('X',
          systemImage: 'person', iconToTitleSpacing: -1),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeLabel('X', systemImage: 'person', reservedIconWidth: -2),
      throwsArgumentError,
    );
  });

  test('list section spacing, index visibility, and section margins serialize',
      () {
    final list = BloomNativeList(
      sectionSpacing: BloomNativeListSectionSpacing.custom,
      sectionSpacingPoints: 12,
      sectionIndexVisibility: BloomNativeListSectionIndexVisibility.visible,
      children: [
        BloomNativeSection(
          title: 'A',
          indexLabel: 'A',
          margins: const BloomNativeSectionMargins(leading: 20, top: 4),
          sectionSpacing: 8,
          children: [BloomNativeText('Row')],
        ),
      ],
    );
    final map = list.toMap();
    expect(map['props'], containsPair('sectionSpacing', 'custom'));
    expect(map['props'], containsPair('sectionSpacingPoints', 12));
    expect(map['props'], containsPair('sectionIndexVisibility', 'visible'));
    final section = (map['children'] as List).first as Map;
    expect(section['props'], containsPair('indexLabel', 'A'));
    expect(section['props'], containsPair('sectionSpacing', 8));
    expect(section['props']['margins'],
        containsPair('leading', 20));
    expect(
      () => BloomNativeList(
        sectionSpacing: BloomNativeListSectionSpacing.custom,
        children: [BloomNativeText('Row')],
      ),
      throwsArgumentError,
    );
    expect(
      () => BloomNativeSection(
        sectionSpacing: -1,
        children: [BloomNativeText('Row')],
      ),
      throwsArgumentError,
    );
  });
}
