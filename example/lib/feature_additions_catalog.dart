import 'package:bloom_native_ui/bloom_native_ui.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  await BloomNativeUi.initialize();
  runApp(BloomNativeUi.wrap(const FeatureAdditionsCatalogApp()));
}

/// Native search, form layout, grouped controls, adaptive fitting and Canvas.
class FeatureAdditionsCatalogApp extends StatefulWidget {
  const FeatureAdditionsCatalogApp({super.key});
  @override
  State<FeatureAdditionsCatalogApp> createState() =>
      _FeatureAdditionsCatalogAppState();
}

class _FeatureAdditionsCatalogAppState
    extends State<FeatureAdditionsCatalogApp> {
  String _query = '';
  String _scope = 'all';
  String _status = 'Ready';
  bool _searchPresented = false;

  @override
  Widget build(BuildContext context) => WidgetsApp(
        color: const Color(0xfff2f2f7),
        builder: (context, _) => BloomNativeView(
          child: BloomNativeNavigation(
            title: 'Native additions',
            searchText: _query,
            searchScope: _scope,
            searchPresented: _searchPresented,
            searchScopes: const [
              BloomNativeSearchScope(id: 'all', label: 'All'),
              BloomNativeSearchScope(id: 'favorites', label: 'Favorites'),
            ],
            searchSuggestions: [
              BloomNativeSearchSuggestion(
                  query: 'Bloom', child: BloomNativeText('Search for Bloom')),
            ],
            onSearchChanged: (value) => setState(() => _query = value),
            onSearchScopeChanged: (value) => setState(() => _scope = value),
            onSearchPresentedChanged: (value) =>
                setState(() => _searchPresented = value),
            onSearchSubmitted: (value) =>
                setState(() => _status = 'Submitted: $value'),
            child: BloomNativeForm(children: [
              BloomNativeSection(title: 'Native form rows', children: [
                BloomNativeLabeledContent(
                    title: 'Query',
                    child: BloomNativeText(_query.isEmpty ? 'Empty' : _query)),
                BloomNativeLabeledContent(
                    title: 'Scope', child: BloomNativeText(_scope)),
                BloomNativeText('Status: $_status'),
              ]),
              BloomNativeSection(title: 'Grouped controls', children: [
                BloomNativeControlGroup(controls: [
                  BloomNativeButton(
                      label: 'Open search',
                      style: BloomNativeButtonStyle.automatic,
                      onPressed: () => setState(() => _searchPresented = true)),
                  BloomNativeButton(
                      label: 'Update Dart',
                      style: BloomNativeButtonStyle.automatic,
                      onPressed: () => setState(() => _status = 'Updated')),
                ]),
              ]),
              BloomNativeSection(title: 'Adaptive content', children: [
                BloomNativeViewThatFits(
                    axes: BloomNativeFittingAxes.horizontal,
                    candidates: [
                      BloomNativeText('Wide candidate').frame(width: 600),
                      BloomNativeText('Compact candidate fits'),
                    ]),
              ]),
              BloomNativeSection(title: 'Native Canvas', children: [
                BloomNativeCanvas(
                    height: 90,
                    accessibilityLabel: 'Blue rectangle and green circle',
                    commands: [
                      BloomNativeCanvasRectCommand(
                          x: 0,
                          y: 0,
                          width: 100,
                          height: 60,
                          fillColor: const Color(0xff007aff)),
                      BloomNativeCanvasEllipseCommand(
                          x: 120,
                          y: 0,
                          width: 60,
                          height: 60,
                          fillColor: const Color(0xff34c759)),
                      BloomNativeCanvasTextCommand(
                          text: 'SwiftUI Canvas',
                          x: 0,
                          y: 70,
                          color: const Color(0xff777777)),
                    ]),
              ]),
            ]),
          ),
        ),
      );
}
