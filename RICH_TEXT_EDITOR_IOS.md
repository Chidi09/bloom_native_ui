# Native rich text editor

`BloomNativeRichTextEditor` is a distinct editable document control. The
existing `BloomNativeText.rich` and `BloomNativeTextView.rich` APIs remain
display-oriented and are unchanged.

```dart
BloomNativeRichTextEditor(
  runs: const [
    BloomNativeRichTextRun(text: 'Read '),
    BloomNativeRichTextRun(
      text: 'Bloom docs',
      bold: true,
      underline: true,
      color: Color(0xFF1769AA),
      link: 'https://bloom.dev',
      fontFamily: 'Georgia',
      fontSize: 18,
      fontWeight: 700,
    ),
  ],
  selection: BloomNativeRichTextSelection(baseOffset: 5, extentOffset: 10),
  onChanged: (runs) {},
  onSelectionChanged: (selection) {},
)
```

Runs are immutable and flat. Each run carries text plus optional bold, italic,
underline, strikethrough, foreground/background colors, link, font family, font
size, and numeric font weight. Run and selection maps contain only values
supported by Flutter's standard message codec. `BloomNativeRichTextRun.fromMap`
and `toMap` provide a round-trip for persistence or transport. If `onChanged` is
omitted, the editor is read-only so native edits cannot go unreported.

Selection offsets count UTF-16 code units, matching Dart's `String.length` and
the native editor bridge. `BloomNativeRichTextSelection(baseOffset:,
extentOffset:)` controls one range. Use `ranges:` for discontiguous selection,
or `insertionPoint:` for a caret. Omit `selection` to let the native editor own
selection. Selection changes are emitted with every native range or insertion
point. When converting an external offset to an attributed-string index, native
code clamps it to the current document and backs up to a valid scalar boundary
if the offset falls inside a surrogate pair.

On iOS 26, the editor uses SwiftUI's `TextEditor` initializer over
`AttributedString`, including the SDK's native formatting controls and selection
support. Styles are written to SwiftUI's attributed-string scope; colors and
fonts are resolved through the active SwiftUI environment when edits are
encoded back into runs. Native edits and formatting operations are encoded back
into styled runs. Revisions protect the in-progress native document and selection from
stale Dart echoes until the matching event is acknowledged. Native attributes
outside the Dart run schema stay attached to the live native document through a
matching edit echo. On earlier iOS versions, an availability message identifies
the iOS 26 minimum and the fallback shows a standard plain-text `TextEditor`.
That fallback does not retain inline styling: edits return as a single unstyled
run, and selection callbacks are unavailable. Use `onUnavailable` to receive a
typed `BloomNativeAvailabilityIssue` when the fallback is shown.

Import `package:bloom_native_ui/bloom_native_ui.dart` and place the editor inside
`BloomNativeView`. The native renderer is included; no custom Swift registration
is required. A runnable example is `example/lib/ios26_catalog.dart`.
