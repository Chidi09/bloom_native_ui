# Native iOS search

`BloomNativeNavigation` uses SwiftUI's native searchable navigation field. Set
`searchText` to enable it and pass the latest value back from
`onSearchChanged` to keep the field controlled.

```dart
BloomNativeNavigation(
  title: 'Library',
  child: results,
  searchText: query,
  searchPrompt: 'Search places or people',
  searchScopes: const [
    BloomNativeSearchScope(id: 'places', label: 'Places'),
    BloomNativeSearchScope(id: 'people', label: 'People'),
  ],
  searchScope: selectedScope,
  searchSuggestions: [
    BloomNativeSearchSuggestion(
      query: 'nearby places',
      child: BloomNativeText('Nearby places'),
    ),
  ],
  searchPresented: isSearchPresented,
  searchFocused: isSearchFocused,
  onSearchChanged: (value) => setState(() => query = value),
  onSearchScopeChanged: (value) => setState(() => selectedScope = value),
  onSearchSubmitted: (value) => runSearch(value),
  onSearchPresentedChanged: (value) =>
      setState(() => isSearchPresented = value),
  onSearchFocusChanged: (value) => setState(() => isSearchFocused = value),
  onSearchCancelled: clearSearch,
)
```

When `searchPresented` or `searchFocused` is supplied, that value is controlled
state; respond to its callback by rebuilding with the accepted value. If omitted,
SwiftUI keeps presentation and focus state locally. Native edits remain visible
while Dart processes an event; revision acknowledgments prevent older props from
overwriting newer native changes. A native cancel/dismiss action emits
`onSearchCancelled` when search closes without a submit. Submit reports the
current query and does not report cancellation.

`searchScopes` uses unique, non-empty string IDs and display labels. When scopes
are provided, `searchScope` must be one of those IDs; when omitted, the first
scope is selected. Suggestions render native node content; choosing one applies
its `query` through SwiftUI search completion. Suggestion identity defaults to
its query and can be overridden with the node's `key`.

Availability follows SwiftUI: searchable navigation and text completions work
from iOS 15; suggestions and scopes are shown from iOS 16; explicit search
presentation control is used from iOS 17; and explicit search focus is
available from iOS 18. On iOS 15 and 16, the system controls search
presentation. Toolbar minimization retains its existing iOS 18 behavior.
