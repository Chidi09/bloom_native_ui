import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await BloomNativeUi.initialize();
  runApp(const AndroidExpressiveCatalogApp());
}

class AndroidExpressiveCatalogApp extends StatelessWidget {
  const AndroidExpressiveCatalogApp({super.key});

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      color: const Color(0xFF6750A4),
      builder: (context, _) => const _ExpressiveHome(),
    );
  }
}

class _ExpressiveHome extends StatefulWidget {
  const _ExpressiveHome();

  @override
  State<_ExpressiveHome> createState() => _ExpressiveHomeState();
}

class _ExpressiveHomeState extends State<_ExpressiveHome> {
  String _selectedTab = 'controls';
  bool _notifications = true;
  bool _expressiveMode = true;
  double _volume = 0.65;
  int _styleIndex = 1;
  String _note = '';
  bool _expanded = false;
  bool _showSheet = false;

  @override
  Widget build(BuildContext context) {
    return BloomNativeView(
      fallback: const Center(
        child: Text(
          'Run on Android or iOS for native Material 3 Expressive / SwiftUI views.',
        ),
      ),
      child: BloomNativeTabs(
        selectedId: _selectedTab,
        onSelected: (id) => setState(() => _selectedTab = id),
        tabs: [
          BloomNativeTab(
            id: 'controls',
            label: 'Expressive',
            icon: 'sparkles',
            child: BloomNativeNavigation(
              title: 'Material 3 Expressive',
              subtitle: 'Android + Jetpack Compose',
              child: BloomNativeForm(children: [
                BloomNativeSection(
                  title: 'Expressive Progress & Motion',
                  children: [
                    BloomNativeRow(
                      spacing: 12,
                      children: [
                        BloomNativeProgress(
                          key: 'loader',
                          label: 'Morphing Loader',
                        ),
                        BloomNativeProgress(
                          key: 'wavy',
                          label: 'Wavy Progress (${(_volume * 100).round()}%)',
                          value: _volume,
                        ),
                      ],
                    ),
                    BloomNativeSlider(
                      key: 'vol',
                      label: 'Expressive Intensity',
                      value: _volume,
                      onChanged: (v) => setState(() => _volume = v),
                    ),
                  ],
                ),
                BloomNativeSection(
                  title: 'Shape-Morphing Controls',
                  children: [
                    BloomNativeToggle(
                      key: 'notif',
                      label: 'Live Updates',
                      value: _notifications,
                      onChanged: (v) => setState(() => _notifications = v),
                    ),
                    BloomNativeToggle(
                      key: 'morphToggle',
                      label: 'Expressive Pill -> Squircle',
                      style: BloomNativeToggleStyle.button,
                      value: _expressiveMode,
                      onChanged: (v) => setState(() => _expressiveMode = v),
                    ),
                    BloomNativePicker(
                      key: 'seg',
                      label: 'Theme',
                      options: const ['Compact', 'Expressive', 'Adaptive'],
                      selectedIndex: _styleIndex,
                      style: BloomNativePickerStyle.segmented,
                      onSelected: (i) => setState(() => _styleIndex = i),
                    ),
                    BloomNativeControlGroup(
                      controls: [
                        BloomNativeButton(
                          key: 'sheetBtn',
                          label: 'Open Sheet',
                          style: BloomNativeButtonStyle.prominent,
                          onPressed: () => setState(() => _showSheet = true),
                        ),
                        BloomNativeButton(
                          key: 'resetBtn',
                          label: 'Reset',
                          role: BloomNativeButtonRole.destructive,
                          onPressed: () => setState(() {
                            _volume = 0.65;
                            _styleIndex = 1;
                            _note = '';
                          }),
                        ),
                      ],
                    ),
                  ],
                ),
                BloomNativeSection(
                  title: 'Input & Disclosure',
                  children: [
                    BloomNativeTextField(
                      key: 'note',
                      placeholder: 'Quick note',
                      value: _note,
                      onChanged: (v) => setState(() => _note = v),
                    ),
                    BloomNativeDisclosureGroup(
                      key: 'details',
                      title: 'Expressive Tokens Active',
                      expanded: _expanded,
                      onExpandedChanged: (v) => setState(() => _expanded = v),
                      content: BloomNativeText(
                        'Fast/Default/Slow spatial springs, segmented list geometry, GPU press-morph, and hardware haptic ticks.',
                        style: BloomNativeTextStyle.footnote,
                      ),
                    ),
                  ],
                ),
              ]).let((node) => BloomNativePresentation(
                    isPresented: _showSheet,
                    onDismiss: () => setState(() => _showSheet = false),
                    content: BloomNativeColumn(children: [
                      BloomNativeText('Expressive Sheet',
                          style: BloomNativeTextStyle.title2),
                      BloomNativeText(
                          'Backed by Compose ModalBottomSheet on Android and SwiftUI sheet on iOS.'),
                      BloomNativeButton(
                        label: 'Done',
                        style: BloomNativeButtonStyle.prominent,
                        onPressed: () => setState(() => _showSheet = false),
                      ),
                    ]).padding(20),
                    child: node,
                  )),
            ),
          ),
          BloomNativeTab(
            id: 'charts',
            label: 'Charts',
            icon: 'chart.bar',
            child: BloomNativeNavigation(
              title: 'Native Charts & Canvas',
              child: BloomNativeColumn(children: [
                BloomNativeChart(
                  accessibilityLabel: 'Weekly Activity',
                  data: [
                    BloomNativeChartDatum(
                        mark: BloomNativeChartMarkKind.bar, x: 1, y: 42),
                    BloomNativeChartDatum(
                        mark: BloomNativeChartMarkKind.bar, x: 2, y: 68),
                    BloomNativeChartDatum(
                        mark: BloomNativeChartMarkKind.bar, x: 3, y: 54),
                    BloomNativeChartDatum(
                        mark: BloomNativeChartMarkKind.bar, x: 4, y: 85),
                    BloomNativeChartDatum(
                        mark: BloomNativeChartMarkKind.bar, x: 5, y: 73),
                  ],
                ),
                BloomNativeActivityRings(
                  move: 425,
                  moveGoal: 500,
                  exercise: 22,
                  exerciseGoal: 30,
                  stand: 11,
                  standGoal: 12,
                ),
              ]).padding(16),
            ),
          ),
        ],
      ),
    );
  }
}

extension<T> on T {
  R let<R>(R Function(T) fn) => fn(this);
}
