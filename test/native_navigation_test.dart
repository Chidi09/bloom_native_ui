import 'package:flutter_test/flutter_test.dart';
import 'package:bloom_native_ui/src/native/content.dart';
import 'package:bloom_native_ui/src/native/controls.dart';
import 'package:bloom_native_ui/src/native/navigation.dart';
import 'package:bloom_native_ui/src/native/node.dart';
import 'package:bloom_native_ui/src/native/structure.dart';

void main() {
  group('native navigation serialization', () {
    test('tabs serialize iOS tab roles, sidebar sections, and accessories', () {
      final tabs = BloomNativeTabs(
        selectedId: 'search',
        sidebarAdaptable: true,
        minimizeBehavior: BloomNativeTabBarMinimizeBehavior.onScrollDown,
        searchActivation: BloomNativeTabSearchActivation.searchTabSelection,
        tabs: [
          BloomNativeTabSection(
            title: 'Library',
            tabs: [
              BloomNativeTab(
                id: 'home',
                label: 'Home',
                icon: 'house',
                child: BloomNativeText('Home content'),
              ),
            ],
          ),
          BloomNativeTab(
            id: 'search',
            label: 'Search',
            icon: 'magnifyingglass',
            role: BloomNativeTabRole.search,
            child: BloomNativeText('Search content'),
          ),
        ],
        bottomAccessory: BloomNativeText('Now playing'),
        inlineAccessory: BloomNativeText('Mini player'),
        sidebarHeader: BloomNativeText('Browse'),
      );

      final map = tabs.toMap();
      final props = map['props'] as Map;
      final children = map['children'] as List;
      final slots = map['slots'] as Map;
      expect(props, {
        'value': 'search',
        'minimizeBehavior': 'onScrollDown',
        'searchActivation': 'searchTabSelection',
        'sidebarAdaptable': true,
        'tabBarVisibility': 'automatic',
        'tabBarBackgroundVisibility': 'automatic',
        'androidTabBarStyle': 'capsule',
      });
      expect(children[0]['type'], 'tabSection');
      expect((children[1]['props'] as Map)['role'], 'search');
      expect(
          slots.keys,
          containsAll([
            'bottomAccessory',
            'inlineAccessory',
            'sidebarHeader',
          ]));
    });

    test(
        'navigation stack serializes route ids and reports native path changes',
        () {
      List<String>? changedPath;
      final stack = BloomNativeNavigationStack(
        root: BloomNativeText('Root'),
        destinations: {
          'detail': BloomNativeText('Detail'),
          'settings': BloomNativeText('Settings'),
        },
        path: const ['detail'],
        toolbarRole: BloomNativeToolbarRole.navigationStack,
        onPathChanged: (path) => changedPath = path,
      );
      final map = stack.toMap();
      final props = map['props'] as Map;
      expect(props['path'], ['detail']);
      expect(props['routes'], ['detail', 'settings']);
      expect(props['toolbarRole'], 'navigationStack');
      final link = BloomNativeNavigationLink(
        label: BloomNativeText('Open detail'),
        destination: BloomNativeText('Detail'),
        routeId: 'detail',
      );
      expect((link.toMap()['props'] as Map)['value'], 'detail');

      final tree = BloomNativeTree(stack);
      expect(
        tree.dispatch({
          'id': 'root',
          'name': 'path',
          'value': ['detail', 'settings'],
        }),
        isTrue,
      );
      expect(changedPath, ['detail', 'settings']);
      expect(() => changedPath!.add('other'), throwsUnsupportedError);
    });

    test('split view sends visibility and inspector presentation events', () {
      String? visibility;
      bool? inspector;
      final split = BloomNativeNavigationSplitView(
        sidebar: BloomNativeText('Sidebar'),
        content: BloomNativeText('Content'),
        detail: BloomNativeText('Detail'),
        inspector: BloomNativeText('Inspector'),
        visibility: BloomNativeNavigationSplitVisibility.doubleColumn,
        inspectorPresented: true,
        sidebarWidth: 260,
        inspectorWidth: 320,
        onVisibilityChanged: (value) => visibility = value,
        onInspectorPresentedChanged: (value) => inspector = value,
      );
      final map = split.toMap();
      final props = map['props'] as Map;
      final slots = map['slots'] as Map;
      expect(props['visibility'], 'doubleColumn');
      expect(props['inspectorPresented'], isTrue);
      expect(slots.keys,
          containsAll(['sidebar', 'content', 'detail', 'inspector']));

      final tree = BloomNativeTree(split);
      tree.dispatch(
          {'id': 'root', 'name': 'visibility', 'value': 'detailOnly'});
      tree.dispatch({'id': 'root', 'name': 'inspector', 'value': false});
      expect(visibility, 'detailOnly');
      expect(inspector, isFalse);
    });

    test('navigation exposes modern search toolbar options compatibly', () {
      final navigation = BloomNativeNavigation(
        title: 'Inbox',
        child: BloomNativeText('Mail'),
        searchToolbarBehavior: BloomNativeSearchToolbarBehavior.minimize,
        toolbarRole: BloomNativeToolbarRole.browser,
      );
      expect(navigation.toMap()['props'],
          containsPair('searchToolbarBehavior', 'minimize'));
      expect(
          navigation.toMap()['props'], containsPair('toolbarRole', 'browser'));
    });

    test('navigation subtitle is an optional iOS 26 prop', () {
      final withSubtitle = BloomNativeNavigation(
        title: 'Photos',
        subtitle: '128 items',
        child: BloomNativeText('Grid'),
      );
      expect(
          withSubtitle.toMap()['props'], containsPair('subtitle', '128 items'));
      final without = BloomNativeNavigation(
        title: 'Photos',
        child: BloomNativeText('Grid'),
      );
      expect(
          (without.toMap()['props'] as Map).containsKey('subtitle'), isFalse);
    });

    test('navigation title menu and native bar preferences serialize', () {
      var invoked = false;
      final navigation = BloomNativeNavigation(
        title: 'Document',
        child: BloomNativeText('Body'),
        titleMenuItems: [
          BloomNativeButton(label: 'Rename', onPressed: () => invoked = true),
        ],
        toolbarVisibility: BloomNativeBarVisibility.visible,
        toolbarBackgroundVisibility: BloomNativeBarBackgroundVisibility.hidden,
      );
      final map = navigation.toMap();
      expect(map['props'], containsPair('toolbarVisibility', 'visible'));
      expect(
          map['props'], containsPair('toolbarBackgroundVisibility', 'hidden'));
      final menu = (map['slots'] as Map)['titleMenu'];
      expect(menu['type'], 'titleMenuItems');
      final tree = BloomNativeTree(navigation);
      expect(
          tree.dispatch({
            'id': 'root/s:titleMenu/i:0',
            'name': 'press',
          }),
          isTrue);
      expect(invoked, isTrue);
    });

    test('tabs encode the Android tab bar style', () {
      BloomNativeTabs tabsWith(BloomNativeAndroidTabBarStyle? style) =>
          style == null
              ? BloomNativeTabs(selectedId: 'home', tabs: [
                  BloomNativeTab(
                      id: 'home', label: 'Home', child: BloomNativeText('H')),
                ])
              : BloomNativeTabs(
                  selectedId: 'home',
                  androidTabBarStyle: style,
                  tabs: [
                    BloomNativeTab(
                        id: 'home', label: 'Home', child: BloomNativeText('H')),
                  ],
                );
      expect(tabsWith(null).toMap()['props'],
          containsPair('androidTabBarStyle', 'capsule'));
      expect(
          tabsWith(BloomNativeAndroidTabBarStyle.floatingToolbar)
              .toMap()['props'],
          containsPair('androidTabBarStyle', 'floatingToolbar'));
    });

    test('adaptable tabs persist customization under a stable storage key', () {
      final tabs = BloomNativeTabs(
        selectedId: 'home',
        sidebarAdaptable: true,
        customizationKey: 'com.example.tabs',
        tabBarVisibility: BloomNativeBarVisibility.hidden,
        tabBarBackgroundVisibility: BloomNativeBarBackgroundVisibility.visible,
        tabs: [
          BloomNativeTabSection(
            key: 'library-section',
            customizationId: 'library-section',
            title: 'Library',
            tabs: [
              BloomNativeTab(
                id: 'home',
                label: 'Home',
                child: BloomNativeText('Home'),
              ),
            ],
          ),
        ],
      );
      final map = tabs.toMap();
      expect(
          map['props'], containsPair('customizationKey', 'com.example.tabs'));
      expect(map['props'], containsPair('tabBarVisibility', 'hidden'));
      final section = (map['children'] as List).single;
      expect(
          section['props'], containsPair('customizationId', 'library-section'));
      expect(section['props'], containsPair('customizable', true));
      expect(
        () => BloomNativeTabs(
          selectedId: 'home',
          customizationKey: '  ',
          tabs: [
            BloomNativeTab(
              id: 'home',
              label: 'Home',
              child: BloomNativeText('Home'),
            ),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => BloomNativeTabs(
          selectedId: 'home',
          customizationKey: 'com.example.tabs',
          tabs: [
            BloomNativeTab(
              id: 'home',
              label: 'Home',
              child: BloomNativeText('Home'),
            ),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => BloomNativeTabs(
          selectedId: 'home',
          sidebarAdaptable: true,
          tabs: [
            BloomNativeTabSection(
              customizationId: 'home',
              title: 'Browse',
              tabs: [
                BloomNativeTab(
                  id: 'home',
                  label: 'Home',
                  child: BloomNativeText('Home'),
                ),
              ],
            ),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('toolbar groups preserve explicit placements and spacer sizing', () {
      final group = BloomNativeToolbarGroup(
        placement: BloomNativeToolbarPlacement.trailing,
        children: [
          BloomNativeToolbarSpacer(sizing: BloomNativeToolbarSpacerSizing.fixed)
        ],
      );
      final map = group.toMap();
      expect((map['props'] as Map)['placement'], 'trailing');
      final children = map['children'] as List;
      expect((children.single['props'] as Map)['sizing'], 'fixed');
    });

    test('presentation serializes custom detents and presentation styling', () {
      BloomNativePresentationDetent? selected;
      final presentation = BloomNativePresentation(
        child: BloomNativeText('Source'),
        content: BloomNativeText('Presented'),
        isPresented: true,
        onDismiss: () {},
        detents: [
          BloomNativePresentationDetent.fraction(0.35),
          BloomNativePresentationDetent.height(520),
        ],
        selectedDetent: BloomNativePresentationDetent.fraction(0.35),
        onSelectedDetentChanged: (value) => selected = value,
        cornerRadius: 28,
        background: BloomNativePresentationBackground.regularMaterial,
        backgroundInteraction:
            BloomNativePresentationBackgroundInteraction.enabled,
        compactAdaptation: BloomNativeCompactPresentationAdaptation.popover,
        sizing: BloomNativePresentationSizing.form,
      );
      final props = presentation.toMap()['props'] as Map;
      expect(props['detents'], [
        {'type': 'fraction', 'value': 0.35},
        {'type': 'height', 'value': 520.0},
      ]);
      expect(props['selectedDetent'], {'type': 'fraction', 'value': 0.35});
      expect(props['cornerRadius'], 28);
      expect(props['background'], 'regularMaterial');
      expect(props['backgroundInteraction'], 'enabled');
      expect(props['compactAdaptation'], 'popover');
      expect(props['sizing'], 'form');

      final tree = BloomNativeTree(presentation);
      tree.dispatch({
        'id': 'root',
        'name': 'detent',
        'value': {'type': 'height', 'value': 520.0},
      });
      expect(selected?.type, 'height');
      expect(selected?.value, 520);
    });
  });
}
