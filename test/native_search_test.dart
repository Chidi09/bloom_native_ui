import 'package:flutter_test/flutter_test.dart';
import 'package:bloom_native_ui/src/native/content.dart';
import 'package:bloom_native_ui/src/native/node.dart';
import 'package:bloom_native_ui/src/native/structure.dart';

void main() {
  group('native search', () {
    test('serializes suggestions, scopes, and controlled presentation state',
        () {
      final navigation = BloomNativeNavigation(
        title: 'Library',
        child: BloomNativeText('Results'),
        searchText: 'map',
        searchPresented: true,
        searchFocused: false,
        searchScope: 'places',
        searchScopes: const [
          BloomNativeSearchScope(id: 'places', label: 'Places'),
          BloomNativeSearchScope(id: 'people', label: 'People'),
        ],
        searchSuggestions: [
          BloomNativeSearchSuggestion(
            query: 'maps',
            child: BloomNativeText('Maps'),
          ),
        ],
      );
      final tree = navigation.toMap();
      final props = tree['props'] as Map;
      final slots = tree['slots'] as Map;
      expect(props['searchScopes'], [
        {'id': 'places', 'label': 'Places'},
        {'id': 'people', 'label': 'People'},
      ]);
      expect(props['searchScope'], 'places');
      expect(props['searchPresented'], isTrue);
      expect(props['searchFocused'], isFalse);
      final suggestions = slots['searchSuggestions'] as Map;
      final suggestion = (suggestions['children'] as List).single as Map;
      expect((suggestion['props'] as Map)['query'], 'maps');
      expect(((suggestion['slots'] as Map)['content'] as Map)['type'], 'text');
      expect(suggestion['id'], 'root/s:searchSuggestions/k:maps');
    });

    test('keeps presentation and focus uncontrolled when props are omitted',
        () {
      final navigation = BloomNativeNavigation(
        title: 'Library',
        child: BloomNativeText('Results'),
        searchText: '',
        searchScopes: const [
          BloomNativeSearchScope(id: 'all', label: 'All'),
          BloomNativeSearchScope(id: 'recent', label: 'Recent'),
        ],
      );
      final props = navigation.toMap()['props'] as Map;
      expect(props.containsKey('searchScope'), isFalse);
      expect(props.containsKey('searchPresented'), isFalse);
      expect(props.containsKey('searchFocused'), isFalse);
    });

    test('routes typed search values and ignores malformed event payloads', () {
      final events = <String>[];
      final values = <Object?>[];
      final navigation = BloomNativeNavigation(
        title: 'Library',
        child: BloomNativeText('Results'),
        searchText: '',
        searchScopes: const [BloomNativeSearchScope(id: 'all', label: 'All')],
        onSearchChanged: (value) => events.add('change:$value'),
        onSearchSubmitted: (value) => events.add('submit:$value'),
        onSearchScopeChanged: (value) => events.add('scope:$value'),
        onSearchPresentedChanged: (value) => values.add(value),
        onSearchFocusChanged: (value) => values.add(value),
        onSearchCancelled: () => events.add('cancel'),
      );
      final tree = BloomNativeTree(navigation);

      expect(tree.dispatch({'id': 'root', 'name': 'search', 'value': 'x'}),
          isTrue);
      expect(
          tree.dispatch({'id': 'root', 'name': 'searchSubmit', 'value': 'x'}),
          isTrue);
      expect(
          tree.dispatch({'id': 'root', 'name': 'searchScope', 'value': 'all'}),
          isTrue);
      expect(
          tree.dispatch(
              {'id': 'root', 'name': 'searchScope', 'value': 'not-a-scope'}),
          isTrue);
      expect(
          tree.dispatch(
              {'id': 'root', 'name': 'searchPresented', 'value': true}),
          isTrue);
      expect(
          tree.dispatch(
              {'id': 'root', 'name': 'searchFocused', 'value': false}),
          isTrue);
      expect(tree.dispatch({'id': 'root', 'name': 'searchCancelled'}), isTrue);
      expect(tree.dispatch({'id': 'root', 'name': 'searchSubmit', 'value': 7}),
          isTrue);
      expect(
          tree.dispatch(
              {'id': 'root', 'name': 'searchCancelled', 'value': false}),
          isTrue);
      expect(events, ['change:x', 'submit:x', 'scope:all', 'cancel']);
      expect(values, [true, false]);
      expect(tree.dispatch({'id': 'root', 'name': 5, 'value': 'x'}), isFalse);
      expect(tree.dispatch({'id': 'missing', 'name': 'search', 'value': 'x'}),
          isFalse);
    });

    test('rejects duplicate or unknown selected scopes', () {
      BloomNativeNavigation build(List<BloomNativeSearchScope> scopes,
              {String? selected}) =>
          BloomNativeNavigation(
            title: 'Library',
            child: BloomNativeText('Results'),
            searchText: '',
            searchScopes: scopes,
            searchScope: selected,
          );

      expect(
        () => build(const [
          BloomNativeSearchScope(id: 'all', label: 'All'),
          BloomNativeSearchScope(id: 'all', label: 'Everything'),
        ]),
        throwsArgumentError,
      );
      expect(
        () => build(
          const [BloomNativeSearchScope(id: 'all', label: 'All')],
          selected: 'people',
        ),
        throwsArgumentError,
      );
      expect(
        () => build([BloomNativeSearchScope(id: '', label: 'All')]),
        throwsArgumentError,
      );
      expect(
        () => build([BloomNativeSearchScope(id: 'all', label: '')]),
        throwsArgumentError,
      );
      expect(
        () => build(const [], selected: 'all'),
        throwsArgumentError,
      );
    });
  });
}
