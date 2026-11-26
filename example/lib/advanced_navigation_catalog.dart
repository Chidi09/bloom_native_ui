import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  await BloomNativeUi.initialize();
  runApp(BloomNativeUi.wrap(const AdvancedNavigationCatalogApp()));
}

class AdvancedNavigationCatalogApp extends StatefulWidget {
  const AdvancedNavigationCatalogApp({super.key});

  @override
  State<AdvancedNavigationCatalogApp> createState() =>
      _AdvancedNavigationCatalogAppState();
}

class _AdvancedNavigationCatalogAppState
    extends State<AdvancedNavigationCatalogApp> {
  static final _compactDetent = BloomNativePresentationDetent.fraction(0.34);
  static final _tallDetent = BloomNativePresentationDetent.height(620);

  String _selectedTab = 'library';
  String _query = '';
  String _status = 'Ready';
  bool _sheetPresented = false;
  bool _inspectorPresented = true;
  bool _hideStatusBar = true;
  bool _hideHomeIndicator = false;
  BloomNativePresentationDetent _selectedDetent = _compactDetent;

  void _setStatus(String value) {
    if (mounted) setState(() => _status = value);
  }

  BloomNativeNode get _library => BloomNativeNavigation(
        title: 'Library',
        largeTitle: true,
        toolbarRole: BloomNativeToolbarRole.navigationStack,
        child: BloomNativeList(
          children: [
            BloomNativeSection(
              title: 'Navigation effects',
              children: [
                BloomNativeNavigationLink(
                  label: BloomNativeText('Open zoom destination')
                      .transitionSource('catalog-zoom'),
                  destination: BloomNativeColumn(
                    children: [
                      BloomNativeText(
                        'Zoom destination',
                        style: BloomNativeTextStyle.title,
                      ),
                      BloomNativeText(
                        'The matching source and destination ids use the host namespace.',
                      ),
                    ],
                  ).zoomTransition('catalog-zoom'),
                ),
              ],
            ),
            BloomNativeSection(
              title: 'System surfaces',
              children: [
                BloomNativeText(
                    'Use the toolbar button to open the detent demo.'),
                BloomNativeText('Scroll down to see the tab bar minimize.'),
                BloomNativeButton(
                  label:
                      _hideStatusBar ? 'Restore status bar' : 'Hide status bar',
                  onPressed: () =>
                      setState(() => _hideStatusBar = !_hideStatusBar),
                ),
                BloomNativeButton(
                  label: _hideHomeIndicator
                      ? 'Restore home indicator'
                      : 'Auto-hide home indicator',
                  onPressed: () =>
                      setState(() => _hideHomeIndicator = !_hideHomeIndicator),
                ),
              ],
            ),
            BloomNativeSpacer(minLength: 360),
          ],
        ),
        toolbarItems: [
          BloomNativeToolbarGroup(
            placement: BloomNativeToolbarPlacement.leading,
            children: [
              BloomNativeText('Bloom'),
              BloomNativeToolbarSpacer(),
              BloomNativeSymbol('sparkles', size: 18),
            ],
          ),
          BloomNativeToolbarGroup(
            placement: BloomNativeToolbarPlacement.trailing,
            children: [
              BloomNativeToolbarSpacer(
                sizing: BloomNativeToolbarSpacerSizing.fixed,
              ),
              BloomNativeButton(
                label: 'Detents',
                icon: 'rectangle.bottomhalf.inset.filled',
                onPressed: () => setState(() => _sheetPresented = true),
              ),
              BloomNativeButton(
                label: 'More',
                icon: 'ellipsis',
                onPressed: () => _setStatus('Toolbar group is active'),
              ),
            ],
          ),
        ],
      );

  BloomNativeNode get _search => BloomNativeNavigation(
        title: 'Search',
        largeTitle: false,
        searchText: _query,
        searchPrompt: 'Search the catalog',
        searchToolbarBehavior: BloomNativeSearchToolbarBehavior.minimize,
        onSearchChanged: (value) => setState(() => _query = value),
        child: BloomNativeColumn(
          children: [
            BloomNativeText(
              _query.isEmpty ? 'Search tab' : 'Results for “$_query”',
              style: BloomNativeTextStyle.title,
            ),
            BloomNativeText(
              'This tab uses the native search role and search toolbar behavior.',
            ),
          ],
        ).padding(20),
      );

  BloomNativeNode get _workspace => BloomNativeNavigationSplitView(
        sidebar: BloomNativeList(
          children: [
            BloomNativeText('Inbox'),
            BloomNativeText('Projects'),
            BloomNativeText('Archive'),
          ],
        ),
        content: BloomNativeText('Choose a workspace section.'),
        detail: BloomNativeColumn(
          children: [
            BloomNativeText(
              'Project workspace',
              style: BloomNativeTextStyle.title,
            ),
            BloomNativeText(
              'Adaptive sidebar, content, detail, and inspector columns.',
            ),
            BloomNativeButton(
              label: _inspectorPresented ? 'Hide inspector' : 'Show inspector',
              icon: 'sidebar.right',
              onPressed: () => setState(
                () => _inspectorPresented = !_inspectorPresented,
              ),
            ),
          ],
        ).padding(24),
        inspector: BloomNativeColumn(
          children: [
            BloomNativeText('Inspector', style: BloomNativeTextStyle.title2),
            BloomNativeText('Selection details live in this native panel.'),
          ],
        ).padding(20),
        inspectorPresented: _inspectorPresented,
        onInspectorPresentedChanged: (value) =>
            setState(() => _inspectorPresented = value),
        sidebarWidth: 250,
        inspectorWidth: 300,
      );

  BloomNativeNode get _tabs => BloomNativeTabs(
        selectedId: _selectedTab,
        onSelected: (value) => setState(() => _selectedTab = value),
        sidebarAdaptable: true,
        minimizeBehavior: BloomNativeTabBarMinimizeBehavior.onScrollDown,
        searchActivation: BloomNativeTabSearchActivation.searchTabSelection,
        bottomAccessory:
            BloomNativeText('$_status · Expanded playback accessory'),
        inlineAccessory: BloomNativeText('Inline playback'),
        sidebarHeader: BloomNativeText('Bloom workspace'),
        sidebarFooter: BloomNativeText('iOS native navigation catalog'),
        tabs: [
          BloomNativeTab(
            id: 'library',
            label: 'Library',
            icon: 'books.vertical',
            child: _library,
          ),
          BloomNativeTab(
            id: 'workspace',
            label: 'Workspace',
            icon: 'sidebar.left',
            child: _workspace,
          ),
          BloomNativeTab(
            id: 'search',
            label: 'Search',
            icon: 'magnifyingglass',
            role: BloomNativeTabRole.search,
            child: _search,
          ),
        ],
      );

  BloomNativeNode get _menuBar => BloomNativeMenuBar(
        namespace: 'advanced-navigation-catalog',
        menus: [
          BloomNativeMenuBarMenu(
            id: 'catalog',
            title: 'Catalog',
            commands: [
              BloomNativeMenuBarCommand(
                id: 'refresh',
                title: 'Refresh Catalog',
                systemImage: 'arrow.clockwise',
                shortcut: 'r',
                wantsPriorityOverSystemBehavior: true,
              ),
              BloomNativeMenuBarCommand(
                id: 'locked',
                title: 'Unavailable Command',
                shortcut: 'l',
                enabled: false,
              ),
            ],
          ),
        ],
        onCommand: (id) => _setStatus('Menu command: $id'),
      );

  BloomNativeNode get _sheet => BloomNativeColumn(
        children: [
          BloomNativeText(
            'Custom sheet detents',
            style: BloomNativeTextStyle.title,
          ),
          BloomNativeText(
            'Drag between the selected fractional detent and the taller point detent, or select one here.',
          ),
          BloomNativeButton(
            label: 'Select 34% height',
            onPressed: () => setState(() => _selectedDetent = _compactDetent),
          ),
          BloomNativeButton(
            label: 'Select 620 points',
            onPressed: () => setState(() => _selectedDetent = _tallDetent),
          ),
        ],
      ).padding(24);

  BloomNativeNode get _root {
    final content = BloomNativeStack(children: [
      _tabs.frame(expandWidth: true, expandHeight: true),
      _menuBar,
    ]);
    return _hideStatusBar || _hideHomeIndicator
        ? BloomNativeSystemUi(
            statusBarVisible: _hideStatusBar ? false : null,
            homeIndicatorAutoHidden: _hideHomeIndicator ? true : null,
            child: content)
        : content;
  }

  @override
  Widget build(BuildContext context) => WidgetsApp(
        color: const Color(0xff2878d0),
        builder: (context, _) => BloomNativeView(
          key: const ValueKey('advanced-navigation-catalog'),
          child: BloomNativePresentation(
            child: _root,
            content: _sheet,
            isPresented: _sheetPresented,
            onDismiss: () => setState(() => _sheetPresented = false),
            detents: [_compactDetent, _tallDetent],
            selectedDetent: _selectedDetent,
            onSelectedDetentChanged: (value) =>
                setState(() => _selectedDetent = value),
            cornerRadius: 32,
            background: BloomNativePresentationBackground.regularMaterial,
            backgroundInteraction:
                BloomNativePresentationBackgroundInteraction.enabled,
          ),
          fallback: Center(child: Text(_status)),
        ),
      );
}
