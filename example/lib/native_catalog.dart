import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';

/// Run with: flutter run -t lib/native_catalog.dart
Future<void> main() async {
  await BloomNativeUi.initialize();
  runApp(BloomNativeUi.wrap(const NativeCatalogApp()));
}

class NativeCatalogApp extends StatefulWidget {
  const NativeCatalogApp({super.key});
  @override
  State<NativeCatalogApp> createState() => _NativeCatalogAppState();
}

class _NativeCatalogAppState extends State<NativeCatalogApp> {
  String _tab = 'controls';
  String _name = '';
  String _search = '';
  String _notes = '';
  String _status = 'Ready';
  bool _notifications = true;
  double _volume = 0.5;
  double _quantity = 1;
  int _period = 0;
  DateTime _date = DateTime(2026, 10, 23, 12);
  bool _sheet = false;
  bool _alert = false;
  bool _confirmation = false;
  bool _popover = false;
  bool _fullScreen = false;
  bool _expanded = false;

  BloomNativeButton action(
    String label,
    VoidCallback callback, {
    String? icon,
    BloomNativeButtonRole role = BloomNativeButtonRole.normal,
  }) =>
      BloomNativeButton(
          label: label,
          icon: icon,
          role: role,
          style: BloomNativeButtonStyle.automatic,
          onPressed: callback);

  BloomNativeNode get controls => BloomNativeNavigation(
        title: 'Native controls',
        searchText: _search,
        onSearchChanged: (v) => setState(() => _search = v),
        trailing: action('About', () => setState(() => _alert = true),
            icon: 'info.circle'),
        child: BloomNativeList(children: [
          BloomNativeSection(
              title: 'Dart state · $_status',
              footer: 'Every control here is a real iOS view.',
              children: [
                BloomNativeTextField(
                    key: 'name',
                    placeholder: 'Your name',
                    value: _name,
                    onChanged: (v) => setState(() => _name = v),
                    onSubmitted: (v) => setState(() => _status = 'Hello $v')),
                BloomNativeText('Hello ${_name.isEmpty ? 'Bloom' : _name}',
                    key: 'greeting'),
                BloomNativeToggle(
                    key: 'notifications',
                    label: 'Notifications',
                    value: _notifications,
                    onChanged: (v) => setState(() => _notifications = v)),
                BloomNativeText('Volume ${(_volume * 100).round()}%'),
                BloomNativeSlider(
                    key: 'volume',
                    label: 'Volume',
                    value: _volume,
                    onChanged: (v) => setState(() => _volume = v)),
                BloomNativeStepper(
                    key: 'quantity',
                    label: 'Quantity ${_quantity.round()}',
                    value: _quantity,
                    min: 1,
                    max: 20,
                    onChanged: (v) => setState(() => _quantity = v)),
                BloomNativePicker(
                    key: 'period',
                    label: 'Period',
                    options: ['Day', 'Week', 'Month'],
                    selectedIndex: _period,
                    style: BloomNativePickerStyle.segmented,
                    onSelected: (v) => setState(() => _period = v)),
                BloomNativeDatePicker(
                    key: 'date',
                    label: 'Date',
                    value: _date,
                    onChanged: (v) => setState(() => _date = v)),
                BloomNativeProgress(label: 'Progress', value: _volume),
              ]),
          BloomNativeSection(title: 'Navigation & actions', children: [
            BloomNativeNavigationLink(
                key: 'details',
                label: BloomNativeRow(children: [
                  BloomNativeSymbol('sparkles'),
                  BloomNativeText('Native detail screen')
                ]),
                destination: BloomNativeColumn(children: [
                  BloomNativeText('Built from Dart',
                      style: BloomNativeTextStyle.largeTitle),
                  BloomNativeText(
                      'SwiftUI owns this navigation transition and the back gesture.'),
                  BloomNativeButton(
                      label: 'Show sheet',
                      onPressed: () => setState(() => _sheet = true)),
                ]).padding(24)),
            BloomNativeMenu(
                label: 'Actions',
                icon: 'ellipsis.circle',
                children: [
                  action(
                      'Favorite', () => setState(() => _status = 'Favorited'),
                      icon: 'star'),
                  BloomNativeMenu(label: 'More', children: [
                    action('Share', () => setState(() => _status = 'Shared'))
                  ]),
                  BloomNativeDivider(),
                  action('Delete', () => setState(() => _confirmation = true),
                      role: BloomNativeButtonRole.destructive),
                ]),
            action('Show sheet', () => setState(() => _sheet = true)),
            action('Show popover', () => setState(() => _popover = true)),
            action(
                'Show full screen', () => setState(() => _fullScreen = true)),
            action('Show alert', () => setState(() => _alert = true)),
            action(
                'Confirm delete', () => setState(() => _confirmation = true)),
          ]),
          BloomNativeSection(title: 'Notes', children: [
            BloomNativeTextEditor(
                    key: 'notes',
                    value: _notes,
                    onChanged: (v) => setState(() => _notes = v))
                .frame(height: 100),
            BloomNativeText('Search: $_search', secondary: true),
          ]),
          BloomNativeSection(title: 'Rich text & Markdown', children: [
            BloomNativeText.rich([
              const BloomNativeTextSpan(text: 'Native ', bold: true),
              const BloomNativeTextSpan(
                text: 'Liquid ',
                style: BloomNativeTextStyle.headline,
                color: Color(0xFF6366F1),
              ),
              const BloomNativeTextSpan(
                text: 'Glass',
                underline: true,
                italic: true,
              ),
            ]),
            BloomNativeText.markdown(
              '**Bold Markdown** with [Bloom docs](https://bloom.dev)',
              style: BloomNativeTextStyle.callout,
            ),
            BloomNativeTextView.rich(
              spans: const [
                BloomNativeTextSpan(
                    text: 'Interactive UITextView: ', bold: true),
                BloomNativeTextSpan(
                  text: 'https://bloom.dev',
                  link: 'https://bloom.dev',
                  underline: true,
                ),
              ],
              onLinkTapped: (url) => setState(() => _status = 'Tapped $url'),
            ).frame(height: 44),
          ]),
        ]),
      );

  BloomNativeNode get glass => BloomNativeNavigation(
        title: 'Liquid Glass',
        child: BloomNativeScrollView(
            child: BloomNativeColumn(spacing: 24, children: [
          BloomNativeText('System glass',
              style: BloomNativeTextStyle.largeTitle),
          BloomNativeText('Native effects, native interaction.',
              secondary: true),
          BloomNativeColumn(children: [
            BloomNativeSymbol('sparkles', size: 36),
            BloomNativeText('A native glass surface',
                style: BloomNativeTextStyle.headline),
          ])
              .padding(24)
              .glass(tint: const Color(0xFF007AFF), interactive: true),
          BloomNativeButton(
              label: 'Glass button',
              icon: 'heart',
              onPressed: () => setState(() => _status = 'Glass pressed')),
          BloomNativeButton(
              label: 'Prominent button',
              style: BloomNativeButtonStyle.prominent,
              onPressed: () => setState(() => _status = 'Prominent pressed')),
          BloomNativeText('Shared glass & morphing',
              style: BloomNativeTextStyle.headline),
          BloomNativeGlassGroup(children: [
            BloomNativeSymbol('pencil').frame(width: 64, height: 64).glass(
                key: 'pencil',
                shape: BloomNativeGlassShape.circle,
                effectId: 'pencil',
                interactive: true),
            if (_expanded)
              BloomNativeSymbol('eraser.fill')
                  .frame(width: 64, height: 64)
                  .glass(
                      key: 'eraser',
                      shape: BloomNativeGlassShape.circle,
                      effectId: 'eraser',
                      interactive: true),
          ]),
          BloomNativeButton(
              label: _expanded ? 'Collapse' : 'Expand',
              onPressed: () => setState(() => _expanded = !_expanded)),
          BloomNativeText('Clear material').padding(20).glass(
              material: BloomNativeGlassMaterial.clear,
              shape: BloomNativeGlassShape.capsule),
          BloomNativeText(_status, secondary: true),
        ])
                .padding(24)
                .frame(expandWidth: true)
                .background(const Color(0xFFB8D9EF))),
      );

  BloomNativeNode modal(String title, VoidCallback close) =>
      BloomNativeNavigation(
        title: title,
        largeTitle: false,
        trailing: action('Done', close),
        child: BloomNativeColumn(children: [
          BloomNativeSymbol('sparkles', size: 40),
          BloomNativeText(title, style: BloomNativeTextStyle.title),
          BloomNativeText('Native presentation. Dart callbacks.'),
          BloomNativeTextField(
              key: 'modal-name',
              placeholder: 'Your name',
              value: _name,
              onChanged: (v) => setState(() => _name = v)),
          BloomNativeButton(label: 'Close', onPressed: close),
        ]).padding(24).frame(expandWidth: true, expandHeight: true),
      );

  @override
  Widget build(BuildContext context) {
    BloomNativeNode root = BloomNativeTabs(
        selectedId: _tab,
        onSelected: (v) => setState(() => _tab = v),
        tabs: [
          BloomNativeTab(
              id: 'controls',
              label: 'Controls',
              icon: 'slider.horizontal.3',
              child: controls),
          BloomNativeTab(
              id: 'glass', label: 'Glass', icon: 'sparkles', child: glass),
        ]);
    root = BloomNativePresentation(
        child: root,
        isPresented: _sheet,
        onDismiss: () => setState(() => _sheet = false),
        content: modal('Native sheet', () => setState(() => _sheet = false)));
    root = BloomNativePresentation(
        child: root,
        isPresented: _fullScreen,
        style: BloomNativePresentationStyle.fullScreen,
        onDismiss: () => setState(() => _fullScreen = false),
        content:
            modal('Full screen', () => setState(() => _fullScreen = false)));
    root = BloomNativePresentation(
        child: root,
        isPresented: _popover,
        style: BloomNativePresentationStyle.popover,
        onDismiss: () => setState(() => _popover = false),
        content:
            modal('Native popover', () => setState(() => _popover = false)));
    root = BloomNativeAlert(
        child: root,
        title: 'Bloom native UI',
        message: 'This is an actual iOS alert.',
        isPresented: _alert,
        onDismiss: () => setState(() => _alert = false),
        actions: [action('OK', () {})]);
    root = BloomNativeAlert(
        child: root,
        title: 'Delete item?',
        isPresented: _confirmation,
        confirmationDialog: true,
        onDismiss: () => setState(() => _confirmation = false),
        actions: [
          action('Delete', () => setState(() => _status = 'Deleted'),
              role: BloomNativeButtonRole.destructive),
          action('Cancel', () {}, role: BloomNativeButtonRole.cancel),
        ]);
    return WidgetsApp(
        color: const Color(0xFF007AFF),
        builder: (context, _) => BloomNativeView(
            child: root,
            fallback: const Center(child: Text('Open this example on iOS.'))));
  }
}
