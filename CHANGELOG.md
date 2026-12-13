## Unreleased

- Dart: `BloomNativeHaptics.play(BloomHaptic)` plays native haptics from any
  Flutter widget without a platform view: UIKit feedback generators on iOS,
  `HapticFeedbackConstants` on Android (`CONFIRM`, `REJECT`, `TOGGLE_ON` and
  `TOGGLE_OFF`, `SEGMENT_TICK`, with fallbacks below API 30 and 34).
- Dart: `BloomNativeRowCache` keeps feed row nodes between builds and builds a
  row again only when its item changes, so reused rows skip encoding and
  diffing without manual caching.
- Dart: `BloomNativeUi.deviceProfile()` reports total memory, Android's
  low-RAM flag and Low Power Mode or Battery Saver, read fresh on each call.
- iOS: `BloomNativeUi.preloadVideos` now works. It keeps up to 8 assets that
  have opened their connection and loaded their playability, and a video
  player for the same URL starts from that asset. No bytes are cached on
  disk; Android still fills its Media3 disk cache. A call warms at most 8
  URLs, and an asset pushed out of the pool stops loading.
- Docs: the README explains why many small native controls inside a
  Flutter list are slower than hosting the screen as one `BloomNativeView`.
- Android: the Media3 video cache no longer opens at app start; it opens on
  the player's loader thread when the first video loads.
- Android: hosted Compose views follow the host activity's lifecycle, so the
  recomposer's frame clock pauses in the background. Disposal moves straight
  to DESTROYED instead of replaying pause and stop.
- Android: the decoded image cache halves on `TRIM_MEMORY_UI_HIDDEN` and
  empties on `TRIM_MEMORY_BACKGROUND`.
- Android: visited tabs stay composed, so switching back reuses the tab
  instead of rebuilding it. Only the active tab is measured, placed and
  exposed to accessibility; tabs that leave the tree are disposed. On a
  Galaxy S23 (120 Hz) the slowest 5% of tab-switch frames dropped from 77 ms
  to 15 ms. Saved state (scroll and lazy list positions) still covers tabs
  that are disposed or shown while the tab bar is hidden.
- Android: the stepper's decrement button shows a minus symbol instead of a
  cross.
- Android: tabs that stay composed while hidden no longer take the Back
  button from navigation stacks or links inside them, and a video in a hidden
  tab pauses, resuming on return only if it was playing
  (`LocalBloomTabActive`).
- Android: the incoming tab starts its fade from transparent instead of
  drawing one frame at full opacity first.
- Android: a tab switch no longer recomposes the tab bodies (activity is read
  through state in layout and draw), and the capsule tab bar draws its
  selection highlight in the draw phase instead of recomposing every item on
  each animation frame.
- Android: parsed symbol vectors are cached per resource. Tabs flipping
  between outline and filled icons no longer re-parse vector XML on every
  switch.
- iOS: tab customizations are decoded once per key instead of on every
  TabView update; tab change detection uses `childIds`.
- Dart: `BloomNativeUi.initialize()` skips Flutter glass shader preloading on
  iOS 26+, where glass is native. Glass widgets still load shaders on mount.

- iOS: nodes are dispatched to their renderer family with one table lookup
  (`BloomNodeDispatch`) instead of asking up to 23 families in turn, and the
  built-in layout, text and control nodes render through a typed
  `@ViewBuilder` without `AnyView`. Motion and effect modifiers and the feed
  primitives (`label`, `asyncImage`, `lazyVStack`, `lazyHStack`, `lazyGrid`)
  render as typed views too, and their content slots no longer go through
  `AnyView`. The other families sit behind a single `AnyView` branch, so the
  node view's type no longer repeats the core renderer for every family.
  Slots rendered with `BloomTreeSlotView` carry the same SwiftUI identity as
  other children (scroll target id, or id and type).

- Fixes from review:
  - Dart: removed nodes are forgotten on every build, also before the
    platform view exists, and the native view resets its encoder on dispose.
    The patch reuses the build's root diff.
  - Android: lazy item content types are cached and read without snapshot
    observation, so an edit inside a row no longer re-measures the list. The
    press scale returns to rest when a node is reattached or reset and uses
    the Reduce Motion spec. Image cache keys include the requested size, and
    prefetch requests the node's real size, concurrently. Standalone lazy
    stacks and lazy grids use structural content types.
  - iOS: an async image whose URL or decode size changes shows the
    placeholder or failure state instead of the previous image. Slot lookups
    resolve only the slot asked for, lazy containers iterate child ids,
    prefetch runs concurrently at the view's display scale (also in lazy
    grids and sections), and the full-tree path refreshes ancestors like the
    patch path.

- iOS: tree nodes store child and slot ids and resolve them through the host's
  node table, so a full tree parses each node once and a patch is applied in
  one pass without re-comparing props Dart already diffed. Ancestors that read
  their children's props (tabs, menus, pages) refresh, up to 3 levels, when
  only a descendant is patched; plain containers stop the walk. Slots that were rendered from a stale copy
  (sheets, popovers, Apple Pay, tips, safe-area bars) now render through their
  observed box. Remote images are decoded with ImageIO at their display size,
  and lazy stacks and lists prefetch images for the next 5 items.

- Android: the node and acknowledgement tables are plain maps of per-node
  state, so inserting or removing a row no longer invalidates every other row.
  The first acknowledgement still reaches a field that read 0. Lazy items get
  a structural content type (`column[asyncImage,text]`) so rows of different
  layouts stop sharing compositions. The color scheme and locale configuration
  are memoized, and the press-scale effect is a `Modifier.Node` that never
  recomposes the control.

- Each native view now owns its encoding cache and a persistent event handler
  table, so a reused subtree is never visited (2,000 reused rows: 1.5 ms to
  0.4 ms per update). Nodes no longer copy empty props, children, slots or
  events. New `tool/bench_tree.dart` benchmark.

- Dart tree encoding is memoized by node identity, and the tree differ now walks
  both trees together and skips identical subtrees. Reusing unchanged row nodes
  cuts a 2,000-row update from about 26 ms to about 1.5 ms; fully rebuilt trees
  diff about 3x faster.
- README: platform view composition mode (TLHC with HC fallback, HCPP opt-in),
  controlled text field and IME behavior, and the compileSdk 37.1 note for
  Compose 1.13.

- iOS now compiles with Xcode 26.6 (iOS 26.5 SDK): fix the ImagePlayground
  sheet overloads, iOS 15-safe toolbar builders and the non-optional WebPage title.
- Use Apple's iOS 27 `toolbarMinimizationBehavior(_:for: .navigationBar)`, gated
  on Swift 6.4 (Xcode 27). Add `BloomNativeToolbarMinimizeBehavior.onScrollUp`.
- Read `appearsActive` on iOS 18+, where Apple made it available. It was
  previously gated on iOS 27.
- Add `onTap` and `clipShape` on iOS. They were Android-only.
- Honor `BloomNativeStack(alignment:)` on iOS.
- Add native motion modifiers `offset`, `scale`, `rotation`, `blur` and `fade`
  with `BloomNativeAnimation` on iOS and Android.
- Add `BloomNativeChart(seriesColors:)`.
- Document Android host requirements: `compileSdk` 37 and AGP 9.1.1+.
- Android: add a flat One UI-style capsule tab bar as the default on compact
  screens (`BloomNativeTabs(androidTabBarStyle:)`). It shows icons above labels,
  a soft pill behind the selected tab, and search as a round button beside it.
  The Material 3 floating toolbar stays available as `floatingToolbar`.
- Android: map SF Symbol names to Google's Material Symbols (Rounded), shipped
  as vector drawables with outline and filled variants. Most symbols used to
  render blank or as a generic icon.
- Android: `.safeArea()` now lets backgrounds run under a clear top app bar,
  matching SwiftUI's `ignoresSafeArea`. The bar turns solid once you scroll.
- Android fixes:
  - Search no longer crashes inside a FlutterActivity. The host now provides a
    back dispatcher, wired to the platform back gesture on Android 13+. Under a
    ComponentActivity (FlutterFragmentActivity) it uses the activity's own
    dispatcher.
  - Navigation stack pages are opaque, so a transparent scaffold doesn't show
    the outgoing page through it.
  - The search field no longer drops typed characters to stale Dart echoes.
  - Siblings that expand to full width share a row instead of the first one
    taking all of it.
  - Scroll views keep their column spacing and scroll clear of the floating
    tab bar and accessory.
  - Charts draw each series with its own mark, honor `seriesColors`, report
    numeric x selections, and expose their accessibility label.
  - Clear glass is now see-through, tints mix by their own alpha, and the
    glass border follows circle and capsule shapes.
  - A non-opaque `.blur()` spills past its bounds instead of showing a hard box.

## 0.1.0 - 2026-10-23

- Add native button border shapes (`ButtonBorderShape`, iOS 17+) and iOS 26
  `ButtonSizing` (fitted/flexible) through `BloomNativeButton`.
- Add iOS 26 attributed TextEditor, full UTF-16 selection and native formatting.
- Add native Chart3D marks, mixed grid surfaces and full camera pose callbacks.
- Add SwiftUI shape/material/gradient/mesh builders with OS availability reports.
- Correct rich editor attribute scopes and preservation across Dart edit echoes.
- Record native search and attributed editing e2e flows for the iPhone.

- Add native search suggestions, scopes, submit/cancel, presentation/focus options
  and state reconciliation that preserves uncontrolled native interaction.
- Add native LabeledContent, ControlGroup styles, ViewThatFits and Form styles.
- Add native Canvas command drawing and PHLivePhotoView resource/playback support.
- Add a runnable native feature additions catalog.

- Add native text/URL drag sources, custom previews, typed drop destinations and
  targeting callbacks.
- Add controlled native scroll positioning, target identities, paging and aligned
  snapping, and visibility callbacks.
- Add Apple Pay coupon and card-selection summary updates, merchant-session
  replies, native coupon errors and explicit merchant-validation rejection.
- Add TipKit inline/popover tips, explicit Dart configuration and native translation
  presentation with optional replacement actions.
- Add OS minor-version availability reporting for iOS 17.4 translation support.


- Add composable native iOS hierarchies from Dart with `BloomNativeView` and
  typed native content, layout, controls, forms, navigation, search and tabs.
- Add native menus, sheets, full-screen covers, popovers, alerts and confirmation
  dialogs with Dart state and callbacks.
- Add shared Liquid Glass containers, materials, shapes, tint, effect identities,
  unions and native morphing transitions, with system materials on older iOS.
- Add a public Swift view registry for custom SwiftUI/UIKit components.
- Preserve newer native edits while earlier Dart state echoes are in flight.
- Add a native catalog example and native iOS developer guide.

- Extend the iOS catalog with native Charts, collection layouts, editable lists,
  sortable/selectable tables, text selection/edit menus, advanced tabs,
  toolbars, split views, inspectors and presentation options.
- Add native WebKit, MapKit, AVKit, document/photo/camera/share/QuickLook views.
- Add activity rings, quick actions, per-scene hosting, notification services,
  WidgetKit/ControlWidget/App Intents/Snippet templates and ActivityKit lifecycle.
- Add validated static native widget/Live Activity content composed from Dart,
  a real extension-target generator, SwiftPM support and a privacy manifest.
- Correct stale focus updates, sheet-detent reconciliation, map panning echoes,
  ordered photo results, picker dismissal and multi-engine notification routing.
- Add PDFKit, PencilKit and document scanning; Safari, Contacts, Mail, Messages
  and Calendar system interfaces; native Apple authorization and StoreKit views.
- Add Apple Pay authorization with exact decimal amounts, controlled one-shot
  authorization/shipping results, timeout handling and native validation errors.
- Add MapKit camera/style/POI controls, overlays, opt-in location and Look Around.
- Add interactive widget/Live Activity App Intent buttons and shared toggles.
- Add native accessibility values, traits and actions, inherited locale/direction,
  cooperative gestures, Picture in Picture options and home-indicator preferences.
- Honor Reduce Motion, hold PencilKit focus through modal dismissal, and provide
  explicit availability reports and native table fallbacks on older iOS.

- Initial release of standalone native glass platform views for Flutter.
- Add SwiftUI and Jetpack Compose view hosts with a Flutter frosted fallback.
- Add capabilities reporting and controlled widget APIs.
- Embed Apple's system tab controller on iOS, replacing the custom lens with
  native Liquid Glass touch tracking, quick-tap feedback, and accessibility.
