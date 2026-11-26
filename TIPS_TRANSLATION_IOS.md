# TipKit and translation presentation

`BloomNativeTipView` renders Apple's SwiftUI `TipView` backed by TipKit. It is
available on iOS 17 and later. Give each tip a stable, app-unique `id`; TipKit
uses that identity for persisted eligibility and display state. Native action
buttons report their configured action id through `onAction`.

TipKit setup belongs to the host app. Configure its display-frequency policy
once during app startup, before showing any Bloom tip:

```dart
await BloomNativeTips.configure(
  frequency: BloomNativeTipDisplayFrequency.daily,
);
```

This uses TipKit's default persistent datastore. If the app needs an App Group
or a custom datastore URL, configure TipKit from native host code with
`Tips.configure(...)` instead; do not call both setup paths.

Choose configuration options in the app that owns the policy. Do not call
`Tips.resetDatastore()` during ordinary startup: it erases persisted TipKit
eligibility and display state. Bloom does not configure TipKit or reset its
datastore implicitly. A host that uses an App Group or a custom datastore URL
must select that location through its own `Tips.configure(...)` call.

```dart
BloomNativeTipView(
  id: 'editor.selection',
  title: 'Format selected text',
  message: 'Select text to see the formatting menu.',
  systemImage: 'textformat',
  actions: const [
    BloomNativeTipAction(id: 'learn-more', title: 'Learn More'),
  ],
  onAction: (id) {
    if (id == 'learn-more') openFormattingHelp();
  },
)
```

For a contextual system popover anchored to a native control or content, use
`BloomNativePopoverTip`. It uses the same stable TipKit identity and action
callbacks, and supports the native arrow edge:

```dart
BloomNativePopoverTip(
  child: BloomNativeButton(label: 'Edit', onPressed: () {}),
  id: 'editor.edit-button',
  title: 'Edit this item',
  message: 'Open the editor to make changes.',
  systemImage: 'pencil',
  arrowEdge: BloomNativeTipArrowEdge.bottom,
  onAction: handleTipAction,
)
```

Both inline `TipView` and `popoverTip` require iOS 17 or later.

`BloomNativeTranslationPresentation` wraps native content in Apple's system
translation presentation. It is available on iOS 17.4 and later. Keep
`isPresented` controlled by Dart and set it to `false` when
`onPresentedChanged(false)` arrives after native dismissal. `onReplacement`
receives the translated string when the person selects Apple's replace action.
Omit `onReplacement` when the presentation should translate without a Replace
action. The native translation UI and language availability are managed by iOS.

```dart
BloomNativeTranslationPresentation(
  child: BloomNativeText(sourceText),
  text: sourceText,
  isPresented: showTranslation,
  onPresentedChanged: (value) => setState(() => showTranslation = value),
  onReplacement: (value) => setState(() => sourceText = value),
)
```

Both nodes report a typed `BloomNativeAvailabilityIssue` through
`onUnavailable` on systems below their minimum versions. Their native fallback
also displays an availability message in the view.
