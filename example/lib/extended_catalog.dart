import 'dart:async';

import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  await BloomNativeUi.initialize();
  runApp(BloomNativeUi.wrap(const ExtendedCatalogApp()));
}

class ExtendedCatalogApp extends StatefulWidget {
  const ExtendedCatalogApp({super.key});

  @override
  State<ExtendedCatalogApp> createState() => _ExtendedCatalogAppState();
}

class _ExtendedCatalogAppState extends State<ExtendedCatalogApp> {
  String _tab = 'components';
  String _status = 'Ready';
  String _webLocation = 'Apple Developer';
  bool _detailsExpanded = true;
  bool _refreshing = false;
  bool _sharePresented = false;
  bool _documentPickerPresented = false;
  bool _photoPickerPresented = false;
  Color _accent = const Color(0xff2578d4);
  Set<DateTime> _calendarSelection = {DateTime.now()};
  String _page = 'overview';
  double _chartSelection = 2;
  List<String> _path = const [];
  late final StreamSubscription<BloomNativeShortcutEvent> _shortcutSubscription;

  @override
  void initState() {
    super.initState();
    _shortcutSubscription = BloomNativeApplication.shortcuts.listen(
      (event) => _setStatus('Quick action: ${event.title} (${event.type})'),
      onError: (Object error) => _setStatus('Quick action error: $error'),
    );
  }

  @override
  void dispose() {
    unawaited(_shortcutSubscription.cancel());
    super.dispose();
  }

  void _setStatus(String value) {
    if (mounted) setState(() => _status = value);
  }

  void _setRefreshing(bool value) {
    if (!mounted) return;
    setState(() => _refreshing = value);
    if (value) unawaited(_finishRefresh());
  }

  Future<void> _finishRefresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (mounted) setState(() => _refreshing = false);
  }

  Future<void> _setQuickActions() async {
    try {
      await BloomNativeApplication.setQuickActions(const [
        BloomNativeQuickAction(
          type: 'open.components',
          title: 'Open Components',
          systemImageName: 'square.grid.2x2',
          userInfo: {'tab': 'components'},
        ),
        BloomNativeQuickAction(
          type: 'open.charts',
          title: 'Open Charts',
          systemImageName: 'chart.xyaxis.line',
          userInfo: {'tab': 'charts'},
        ),
      ]);
      _setStatus('Home Screen quick actions installed');
    } catch (error) {
      _setStatus('Quick action error: $error');
    }
  }

  Future<void> _clearQuickActions() async {
    try {
      await BloomNativeApplication.clearQuickActions();
      _setStatus('Home Screen quick actions cleared');
    } catch (error) {
      _setStatus('Quick action error: $error');
    }
  }

  BloomNativeButton _button(
    String title,
    VoidCallback callback, {
    String? icon,
  }) =>
      BloomNativeButton(
        label: title,
        icon: icon,
        style: BloomNativeButtonStyle.automatic,
        onPressed: callback,
      );

  BloomNativeNode get _componentsPage => BloomNativeNavigation(
        title: 'Components',
        child: BloomNativeRefreshable(
          isRefreshing: _refreshing,
          onRefreshingChanged: _setRefreshing,
          child: BloomNativeList(children: [
            BloomNativeSection(
              title: 'Native content · $_status',
              footer: 'Pull down to test controlled async refresh.',
              children: [
                BloomNativeLabel('Native label', systemImage: 'sparkles'),
                BloomNativeLink(
                  title: 'Apple Human Interface Guidelines',
                  url: Uri.parse(
                    'https://developer.apple.com/design/human-interface-guidelines/',
                  ),
                ),
                BloomNativeImage(
                  url: Uri.parse(
                    'https://images.unsplash.com/photo-1470770841072-f978cf4d019e?w=900',
                  ),
                  width: 320,
                  height: 180,
                  loading: BloomNativeLabel(
                    'Loading image',
                    systemImage: 'photo',
                  ),
                  error: BloomNativeLabel(
                    'Image unavailable',
                    systemImage: 'exclamationmark.triangle',
                  ),
                  accessibilityLabel: 'Mountain lake',
                ),
                BloomNativeDisclosureGroup(
                  title: 'Disclosure group',
                  expanded: _detailsExpanded,
                  content: BloomNativeText(
                    'Expansion is controlled by the Dart state.',
                  ),
                  onExpandedChanged: (value) {
                    if (mounted) setState(() => _detailsExpanded = value);
                  },
                ),
                BloomNativeGroupBox(
                  label: BloomNativeLabel('Account summary',
                      systemImage: 'person.crop.circle'),
                  content: BloomNativeColumn(
                      alignment: BloomNativeAlignment.leading,
                      children: [
                        BloomNativeText('Alex Morgan'),
                        BloomNativeText('Native GroupBox layout',
                            secondary: true),
                      ]),
                ),
                BloomNativeGrid(
                  horizontalSpacing: 12,
                  verticalSpacing: 10,
                  children: [
                    BloomNativeGridRow(children: [
                      BloomNativeText('Metric'),
                      BloomNativeText('Value'),
                    ]),
                    BloomNativeGridRow(children: [
                      BloomNativeText('Sessions'),
                      BloomNativeText('1,284'),
                    ]),
                    BloomNativeGridRow(children: [
                      BloomNativeText('Conversion'),
                      BloomNativeText('4.8%'),
                    ]),
                  ],
                ),
                BloomNativeGauge(
                  value: 0.72,
                  label: 'Storage',
                  currentValueLabel: '72%',
                  style: 'accessoryCircular',
                ),
                BloomNativeActivityRings(
                  move: 342,
                  moveGoal: 500,
                  exercise: 24,
                  exerciseGoal: 30,
                  stand: 8,
                  standGoal: 12,
                  accessibilityLabel: 'Today’s activity progress',
                ),
                BloomNativeColorPicker(
                  label: 'Accent color',
                  color: _accent,
                  onChanged: (value) {
                    if (mounted) setState(() => _accent = value);
                  },
                ),
                BloomNativeMultiDatePicker(
                  selectedDates: _calendarSelection,
                  onChanged: (value) {
                    if (!mounted) return;
                    setState(() {
                      _calendarSelection = value;
                      _status = '${value.length} calendar dates selected';
                    });
                  },
                ),
                BloomNativePageView(
                  selectedId: _page,
                  onSelected: (value) {
                    if (mounted) setState(() => _page = value);
                  },
                  pages: [
                    BloomNativePage(
                      id: 'overview',
                      child: BloomNativeColumn(children: [
                        BloomNativeSymbol('chart.xyaxis.line', size: 30),
                        BloomNativeText('Overview'),
                      ]),
                    ),
                    BloomNativePage(
                      id: 'activity',
                      child: BloomNativeColumn(children: [
                        BloomNativeSymbol('waveform.path', size: 30),
                        BloomNativeText('Activity'),
                      ]),
                    ),
                  ],
                ).frame(height: 140),
                BloomNativeTable(
                  columns: const [
                    BloomNativeTableColumn(id: 'name', title: 'Name'),
                    BloomNativeTableColumn(id: 'visits', title: 'Visits'),
                  ],
                  rows: const [
                    {'name': 'Home', 'visits': '8,402'},
                    {'name': 'Search', 'visits': '3,119'},
                    {'name': 'Profile', 'visits': '1,748'},
                  ],
                ),
                BloomNativeContextMenu(
                  child: BloomNativeText('Touch and hold for native actions'),
                  actions: const [
                    BloomNativeContextAction(
                      id: 'copy',
                      title: 'Copy title',
                      systemImage: 'doc.on.doc',
                    ),
                    BloomNativeContextAction(
                      id: 'favorite',
                      title: 'Favorite',
                      systemImage: 'star',
                    ),
                  ],
                  onSelected: (value) => _setStatus('Context action: $value'),
                ),
              ],
            ),
            BloomNativeSection(
              title: 'Hierarchical outline and swipe actions',
              children: [
                BloomNativeOutlineGroup(
                  items: [
                    BloomNativeOutlineItem(
                      id: 'workspace',
                      title: 'Workspace',
                      systemImage: 'folder',
                      children: [
                        BloomNativeOutlineItem(
                          id: 'design',
                          title: 'Design',
                          systemImage: 'paintpalette',
                        ),
                        BloomNativeOutlineItem(
                          id: 'reports',
                          title: 'Reports',
                          systemImage: 'chart.bar',
                        ),
                      ],
                    ),
                  ],
                  onSelected: (value) => _setStatus('Opened $value'),
                ),
                BloomNativeSwipeActions(
                  child: BloomNativeText('Swipe left on this row'),
                  actions: const [
                    BloomNativeContextAction(
                      id: 'archive',
                      title: 'Archive',
                      systemImage: 'archivebox',
                    ),
                    BloomNativeContextAction(
                      id: 'delete',
                      title: 'Delete',
                      systemImage: 'trash',
                      destructive: true,
                    ),
                  ],
                  onSelected: (value) => _setStatus('Swipe action: $value'),
                ),
              ],
            ),
          ]),
        ),
      );

  BloomNativeNode get _chartsPage => BloomNativeNavigation(
        title: 'Charts',
        child: BloomNativeList(children: [
          BloomNativeSection(
            title: 'Swift Charts · $_status',
            footer: 'Tap or drag in the chart to update the selected x value.',
            children: [
              BloomNativeChart(
                accessibilityLabel: 'Weekly activity by day',
                accessibilityHint:
                    'Select a horizontal position to inspect it.',
                xAxisLabel: 'Day',
                yAxisLabel: 'Activity',
                selectedX: _chartSelection,
                onSelectedXChanged: (value) {
                  if (mounted && value != null) {
                    setState(() {
                      _chartSelection = value;
                      _status = 'Selected day ${value.toStringAsFixed(1)}';
                    });
                  }
                },
                data: [
                  BloomNativeChartDatum(
                      mark: BloomNativeChartMarkKind.line,
                      x: 1,
                      y: 3,
                      series: 'Visits'),
                  BloomNativeChartDatum(
                      mark: BloomNativeChartMarkKind.line,
                      x: 2,
                      y: 5,
                      series: 'Visits'),
                  BloomNativeChartDatum(
                      mark: BloomNativeChartMarkKind.line,
                      x: 3,
                      y: 4,
                      series: 'Visits'),
                  BloomNativeChartDatum(
                      mark: BloomNativeChartMarkKind.bar,
                      x: 1,
                      y: 2,
                      series: 'Orders'),
                  BloomNativeChartDatum(
                      mark: BloomNativeChartMarkKind.bar,
                      x: 2,
                      y: 3,
                      series: 'Orders'),
                  BloomNativeChartDatum(
                      mark: BloomNativeChartMarkKind.area,
                      x: 1,
                      y: 0.5,
                      yEnd: 1.5,
                      series: 'Revenue'),
                  BloomNativeChartDatum(
                      mark: BloomNativeChartMarkKind.area,
                      x: 2,
                      y: 1,
                      yEnd: 2.5,
                      series: 'Revenue'),
                  BloomNativeChartDatum(
                      mark: BloomNativeChartMarkKind.point,
                      x: 3,
                      y: 5,
                      series: 'Milestone',
                      label: 'Launch'),
                  BloomNativeChartDatum(
                      mark: BloomNativeChartMarkKind.rule,
                      x: 2.5,
                      series: 'Target'),
                  BloomNativeChartDatum(
                      mark: BloomNativeChartMarkKind.rectangle,
                      xStart: 3.2,
                      xEnd: 3.8,
                      yStart: 1,
                      yEnd: 2,
                      series: 'Range'),
                ],
              ).frame(height: 300),
              BloomNativeChart(
                accessibilityLabel: 'Task completion breakdown',
                showsXAxis: false,
                showsYAxis: false,
                showsLegend: true,
                sectorInnerRadius: 0.55,
                data: [
                  BloomNativeChartDatum(
                    mark: BloomNativeChartMarkKind.sector,
                    y: 58,
                    series: 'Complete',
                    label: 'Complete, 58 percent',
                  ),
                  BloomNativeChartDatum(
                    mark: BloomNativeChartMarkKind.sector,
                    y: 27,
                    series: 'In progress',
                    label: 'In progress, 27 percent',
                  ),
                  BloomNativeChartDatum(
                    mark: BloomNativeChartMarkKind.sector,
                    y: 15,
                    series: 'Backlog',
                    label: 'Backlog, 15 percent',
                  ),
                ],
              ).frame(height: 240),
            ],
          ),
        ]),
      );

  BloomNativeNode get _systemPage => BloomNativeNavigationStack(
        root: BloomNativeList(children: [
          BloomNativeSection(
            title: 'MapKit · $_status',
            children: [
              BloomNativeMap(
                latitude: 37.3349,
                longitude: -122.009,
                latitudeDelta: 0.04,
                longitudeDelta: 0.04,
                annotations: const [
                  BloomNativeMapAnnotation(
                    id: 'apple-park',
                    latitude: 37.3349,
                    longitude: -122.009,
                    title: 'Apple Park',
                    subtitle: 'Cupertino, California',
                  ),
                ],
                onAnnotationSelected: (id) => _setStatus('Map pin: $id'),
              ).frame(height: 250),
            ],
          ),
          BloomNativeSection(
            title: 'WebKit',
            footer: 'A real WKWebView with navigation callbacks.',
            children: [
              BloomNativeText('Current page: $_webLocation'),
              BloomNativeWebView(
                url: Uri.parse('https://developer.apple.com'),
                onNavigation: (uri) {
                  if (!mounted) return;
                  setState(() {
                    _webLocation = uri.host;
                    _status = 'Web navigation: ${uri.host}';
                  });
                },
                onLoadingChanged: (loading) {
                  if (loading) _setStatus('Web page loading');
                },
                onError: (error) =>
                    _setStatus('Web error: ${error['message']}'),
              ).frame(height: 270),
            ],
          ),
          BloomNativeSection(
            title: 'AVKit and document system UI',
            children: [
              BloomNativeVideo(
                url: Uri.parse(
                  'https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/master.m3u8',
                ),
                showControls: true,
                onPlaybackState: (value) => _setStatus('Playback: $value'),
                onError: (error) =>
                    _setStatus('Video error: ${error['message']}'),
              ).frame(height: 230),
              _button(
                'Choose a document',
                () {
                  if (mounted) setState(() => _documentPickerPresented = true);
                },
                icon: 'doc',
              ),
              _button(
                'Choose photos',
                () {
                  if (mounted) setState(() => _photoPickerPresented = true);
                },
                icon: 'photo.on.rectangle',
              ),
              _button(
                'Share catalog',
                () {
                  if (mounted) setState(() => _sharePresented = true);
                },
                icon: 'square.and.arrow.up',
              ),
              _button(
                'Install Home Screen quick actions',
                () => unawaited(_setQuickActions()),
                icon: 'bolt',
              ),
              _button(
                'Clear Home Screen quick actions',
                () => unawaited(_clearQuickActions()),
                icon: 'xmark',
              ),
            ],
          ),
          BloomNativeSection(title: 'Native navigation', children: [
            _button(
              'Open detail route',
              () {
                if (mounted) setState(() => _path = const ['detail']);
              },
              icon: 'arrow.right',
            ),
          ]),
        ]).navigationTitle('System surfaces'),
        destinations: {
          'detail': BloomNativeColumn(
            spacing: 16,
            children: [
              BloomNativeSymbol(
                'point.topleft.down.to.point.bottomright.curvepath',
                size: 36,
              ),
              BloomNativeText(
                'NavigationStack route',
                style: BloomNativeTextStyle.title,
              ),
              BloomNativeText(
                  'This destination is mapped by a stable route id.'),
              _button('Return to catalog', () {
                if (mounted) setState(() => _path = const []);
              }),
            ],
          ).padding(24).navigationTitle('Native detail route'),
        },
        path: _path,
        onPathChanged: (value) {
          if (mounted) setState(() => _path = value);
        },
        toolbarRole: BloomNativeToolbarRole.navigationStack,
      );

  BloomNativeNode get _root {
    BloomNativeNode root = BloomNativeTabs(
      selectedId: _tab,
      onSelected: (value) {
        if (mounted) setState(() => _tab = value);
      },
      tabs: [
        BloomNativeTab(
          id: 'components',
          label: 'Components',
          icon: 'square.grid.2x2',
          child: _componentsPage,
        ),
        BloomNativeTab(
          id: 'charts',
          label: 'Charts',
          icon: 'chart.xyaxis.line',
          child: _chartsPage,
        ),
        BloomNativeTab(
          id: 'system',
          label: 'System',
          icon: 'map',
          child: _systemPage,
        ),
      ],
    );
    root = BloomNativeShareSheet(
      child: root,
      isPresented: _sharePresented,
      items: const [
        'Explore Bloom native iOS components',
        {
          'url':
              'https://developer.apple.com/design/human-interface-guidelines/'
        }
      ],
      onDismiss: () {
        if (mounted) setState(() => _sharePresented = false);
      },
      onCompleted: (completed) => _setStatus(
        completed ? 'Share completed' : 'Share dismissed without sending',
      ),
    );
    root = BloomNativeDocumentPicker(
      child: root,
      isPresented: _documentPickerPresented,
      contentTypes: const ['public.data', 'public.plain-text', 'com.adobe.pdf'],
      allowsMultiple: true,
      onDismiss: () {
        if (mounted) setState(() => _documentPickerPresented = false);
      },
      onPicked: (files) => _setStatus('Picked ${files.length} document(s)'),
      onError: (error) => _setStatus('Document error: ${error['message']}'),
    );
    root = BloomNativePhotoPicker(
      child: root,
      isPresented: _photoPickerPresented,
      allowsMultiple: true,
      selectionLimit: 5,
      onDismiss: () {
        if (mounted) setState(() => _photoPickerPresented = false);
      },
      onPicked: (files) => _setStatus('Picked ${files.length} photo(s)'),
      onError: (error) => _setStatus('Photo error: ${error['message']}'),
    );
    return root;
  }

  @override
  Widget build(BuildContext context) => WidgetsApp(
        color: const Color(0xff2878d0),
        builder: (context, _) => BloomNativeView(
          child: _root,
          fallback: const Center(
            child: Text('Open the extended native catalog on iOS.'),
          ),
          onError: (error) => debugPrint('Native catalog: $error'),
        ),
      );
}
