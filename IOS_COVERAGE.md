# iOS native UI coverage ledger

Scope: every iOS 26 / iPadOS 26 component category in Apple's [HIG catalog](https://developer.apple.com/design/human-interface-guidelines/components), including system surfaces explicitly requested by the user. Inventory retrieved 2026-10-23. An API existing does **not** mean every property or lifecycle is verified.

Status: **implementation and review in progress; not ready to declare iOS complete.** Android remains deferred.

## Component inventory

Apple uses “Tab views” for a macOS component; iOS system tabs appear under “Tab bars.” Non-iOS categories remain in this table to make exclusions reviewable.

| Category | Bloom implementation / remaining work | Verification |
| --- | --- | --- |
| [Charts](https://developer.apple.com/design/human-interface-guidelines/charts) | BloomNativeChart (Swift Charts) | Dart coverage; native/runtime review pending |
| [Image views](https://developer.apple.com/design/human-interface-guidelines/image-views) | BloomNativeImage, BloomNativeSymbol | Dart coverage; native/runtime review pending |
| [Text views](https://developer.apple.com/design/human-interface-guidelines/text-views) | BloomNativeText, TextEditor, TextView (UITextView), AttributedString/Markdown across Text and TextView | Dart coverage; native/runtime review pending |
| [Web views](https://developer.apple.com/design/human-interface-guidelines/web-views) | BloomNativeWebView (WKWebView) | Dart coverage; native/runtime review pending |
| [Boxes](https://developer.apple.com/design/human-interface-guidelines/boxes) | BloomNativeGroupBox | Dart coverage; native/runtime review pending |
| [Collections](https://developer.apple.com/design/human-interface-guidelines/collections) | BloomNativeGrid, LazyGrid, LazyVStack, LazyHStack | Dart coverage; native/runtime review pending |
| [Column views](https://developer.apple.com/design/human-interface-guidelines/column-views) | Not an iOS/iPadOS component: macOS | Not applicable |
| [Disclosure controls](https://developer.apple.com/design/human-interface-guidelines/disclosure-controls) | BloomNativeDisclosureGroup | Dart coverage; native/runtime review pending |
| [Labels](https://developer.apple.com/design/human-interface-guidelines/labels) | BloomNativeLabel | Dart coverage; native/runtime review pending |
| [Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables) | BloomNativeList, Form, EditableList (move/delete/selection), Table (sort/selection) | Dart coverage; native/runtime review pending |
| [Lockups](https://developer.apple.com/design/human-interface-guidelines/lockups) | Not an iOS/iPadOS component: tvOS | Not applicable |
| [Outline views](https://developer.apple.com/design/human-interface-guidelines/outline-views) | Not an iOS/iPadOS component: macOS; Bloom also exposes SwiftUI OutlineGroup | Not applicable |
| [Split views](https://developer.apple.com/design/human-interface-guidelines/split-views) | BloomNativeNavigationSplitView + inspector | Dart coverage; native/runtime review pending |
| [Tab views](https://developer.apple.com/design/human-interface-guidelines/tab-views) | Not an iOS/iPadOS component: macOS; iOS tabs are tracked under Tab bars | Not applicable |
| [Activity views](https://developer.apple.com/design/human-interface-guidelines/activity-views) | BloomNativeShareSheet | Dart coverage; native/runtime review pending |
| [Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons) | BloomNativeButton, Toggle(style: button) | Dart coverage; native/runtime review pending |
| [Context menus](https://developer.apple.com/design/human-interface-guidelines/context-menus) | BloomNativeContextMenu | Dart coverage; native/runtime review pending |
| [Dock menus](https://developer.apple.com/design/human-interface-guidelines/dock-menus) | Not an iOS/iPadOS component: macOS | Not applicable |
| [Edit menus](https://developer.apple.com/design/human-interface-guidelines/edit-menus) | BloomNativeTextView.editMenuActions | Dart coverage; native/runtime review pending |
| [Home Screen quick actions](https://developer.apple.com/design/human-interface-guidelines/home-screen-quick-actions) | BloomNativeApplication quick actions (application + scene lifecycle) | Implemented; runtime/device checks below |
| [Menus](https://developer.apple.com/design/human-interface-guidelines/menus) | BloomNativeMenu | Dart coverage; native/runtime review pending |
| [Ornaments](https://developer.apple.com/design/human-interface-guidelines/ornaments) | Not an iOS/iPadOS component: visionOS | Not applicable |
| [Pop-up buttons](https://developer.apple.com/design/human-interface-guidelines/pop-up-buttons) | BloomNativePicker(style: menu) | Dart coverage; native/runtime review pending |
| [Pull-down buttons](https://developer.apple.com/design/human-interface-guidelines/pull-down-buttons) | BloomNativeMenu | Dart coverage; native/runtime review pending |
| [The menu bar](https://developer.apple.com/design/human-interface-guidelines/the-menu-bar) | BloomNativeMenuBar (iPadOS 26) | Dart coverage; native/runtime review pending |
| [Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars) | Navigation toolbar slots/groups/spacers, title menus, bar/background visibility preferences | Dart coverage; native/runtime review pending |
| [Path controls](https://developer.apple.com/design/human-interface-guidelines/path-controls) | Not an iOS/iPadOS component: macOS | Not applicable |
| [Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields) | BloomNativeNavigation(searchText: …) | Dart coverage; native/runtime review pending |
| [Sidebars](https://developer.apple.com/design/human-interface-guidelines/sidebars) | NavigationSplitView, sidebar-adaptable tabs | Dart coverage; native/runtime review pending |
| [Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars) | BloomNativeTabs; native tab role/minimize/accessory, persisted sidebar customization, fixed/customizable tabs and sections, bar/background visibility preferences | Dart coverage; native/runtime review pending |
| [Token fields](https://developer.apple.com/design/human-interface-guidelines/token-fields) | Not an iOS/iPadOS component: macOS | Not applicable |
| [Action sheets](https://developer.apple.com/design/human-interface-guidelines/action-sheets) | BloomNativeAlert(confirmationDialog: true) | Dart coverage; native/runtime review pending |
| [Alerts](https://developer.apple.com/design/human-interface-guidelines/alerts) | BloomNativeAlert | Dart coverage; native/runtime review pending |
| [Page controls](https://developer.apple.com/design/human-interface-guidelines/page-controls) | BloomNativePageView (native page TabView) | Dart coverage; native/runtime review pending |
| [Panels](https://developer.apple.com/design/human-interface-guidelines/panels) | Not an iOS/iPadOS component: macOS | Not applicable |
| [Popovers](https://developer.apple.com/design/human-interface-guidelines/popovers) | BloomNativePresentation(style: popover) | Dart coverage; native/runtime review pending |
| [Scroll views](https://developer.apple.com/design/human-interface-guidelines/scroll-views) | BloomNativeScrollView, native scroll-edge modifiers | Dart coverage; native/runtime review pending |
| [Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets) | BloomNativePresentation; detents/background/adaptation | Dart coverage; native/runtime review pending |
| [Windows](https://developer.apple.com/design/human-interface-guidelines/windows) | BloomNativeApplication scene API + FlutterEngineGroup scene delegate template | Implemented; runtime/device checks below |
| [Color wells](https://developer.apple.com/design/human-interface-guidelines/color-wells) | BloomNativeColorPicker | Dart coverage; native/runtime review pending |
| [Combo boxes](https://developer.apple.com/design/human-interface-guidelines/combo-boxes) | Not an iOS/iPadOS component: macOS | Not applicable |
| [Digit entry views](https://developer.apple.com/design/human-interface-guidelines/digit-entry-views) | Not an iOS/iPadOS component: tvOS | Not applicable |
| [Image wells](https://developer.apple.com/design/human-interface-guidelines/image-wells) | Not an iOS/iPadOS component: macOS | Not applicable |
| [Pickers](https://developer.apple.com/design/human-interface-guidelines/pickers) | BloomNativePicker, DatePicker, MultiDatePicker | Dart coverage; native/runtime review pending |
| [Segmented controls](https://developer.apple.com/design/human-interface-guidelines/segmented-controls) | BloomNativePicker(style: segmented) | Dart coverage; native/runtime review pending |
| [Sliders](https://developer.apple.com/design/human-interface-guidelines/sliders) | BloomNativeSlider; native ticks, neutral value, enabled bounds, thumb visibility | Implemented; runtime/device checks below |
| [Steppers](https://developer.apple.com/design/human-interface-guidelines/steppers) | BloomNativeStepper | Dart coverage; native/runtime review pending |
| [Text fields](https://developer.apple.com/design/human-interface-guidelines/text-fields) | BloomNativeTextField; focus, submit, capitalization, content types, multiline axis | Implemented; runtime/device checks below |
| [Toggles](https://developer.apple.com/design/human-interface-guidelines/toggles) | BloomNativeToggle | Dart coverage; native/runtime review pending |
| [Virtual keyboards](https://developer.apple.com/design/human-interface-guidelines/virtual-keyboards) | Native text input keyboard/content type/submit options | Dart coverage; native/runtime review pending |
| [Activity rings](https://developer.apple.com/design/human-interface-guidelines/activity-rings) | BloomNativeActivityRings (HKActivityRingView) | Implemented; runtime/device checks below |
| [Gauges](https://developer.apple.com/design/human-interface-guidelines/gauges) | BloomNativeGauge | Dart coverage; native/runtime review pending |
| [Progress indicators](https://developer.apple.com/design/human-interface-guidelines/progress-indicators) | BloomNativeProgress | Dart coverage; native/runtime review pending |
| [Rating indicators](https://developer.apple.com/design/human-interface-guidelines/rating-indicators) | Not an iOS/iPadOS component: macOS | Not applicable |
| [App Shortcuts](https://developer.apple.com/design/human-interface-guidelines/app-shortcuts) | AppIntents templates + generator; host target linked, metadata extracted | Implemented; runtime/device checks below |
| [Complications](https://developer.apple.com/design/human-interface-guidelines/complications) | Not an iOS/iPadOS component: watchOS | Not applicable |
| [Controls](https://developer.apple.com/design/human-interface-guidelines/controls) | ControlWidget + SetValueIntent; extension linked, metadata extracted | Implemented; runtime/device checks below |
| [Live Activities](https://developer.apple.com/design/human-interface-guidelines/live-activities) | ActivityKit lifecycle, stale/relevance/dismissal/push tokens; native expanded/compact regions | Implemented; runtime/device checks below |
| [Notifications](https://developer.apple.com/design/human-interface-guidelines/notifications) | UN authorization, categories/actions/attachments, foreground/delivered/APNs callbacks | Implemented; runtime/device checks below |
| [Snippets](https://developer.apple.com/design/human-interface-guidelines/snippets) | iOS26 SnippetIntent template; host target linked | Implemented; runtime/device checks below |
| [Status bars](https://developer.apple.com/design/human-interface-guidelines/status-bars) | BloomNativeStatusBar visibility + app style; parent-controller fix in review | Implemented; runtime/device checks below |
| [Top Shelf](https://developer.apple.com/design/human-interface-guidelines/top-shelf) | Not an iOS/iPadOS component: tvOS | Not applicable |
| [Watch faces](https://developer.apple.com/design/human-interface-guidelines/watch-faces) | Not an iOS/iPadOS component: watchOS | Not applicable |
| [Widgets](https://developer.apple.com/design/human-interface-guidelines/widgets) | Dart static native content + WidgetBundle/extension generator, all iOS widget families | Implemented; runtime/device checks below |

## iOS 26 design features and platform integration

| Feature | Current state |
| --- | --- |
| Real system Liquid Glass controls / containers | SwiftUI glass effects, identity/union/morphing, native button styles and real tab controller; simulator checked for original glass controls |
| Shared transition namespaces | Root namespace + glass group namespaces; zoom source/destination modifiers added; runtime review pending |
| Button border shape / sizing | `BloomNativeButton(shape:, sizing:)` maps to `buttonBorderShape` (iOS 17+) and iOS 26 `buttonSizing`; ignored on older systems; runtime review pending |
| Scroll edges / extended backgrounds | Actual iOS26 modifiers added; runtime review pending |
| Native drag and drop | Text/URL Transferable sources, native previews, typed multi-item drops with local coordinates and targeting callbacks (iOS16+); cross-app runtime checks pending |
| safeAreaBar | iOS26 horizontal/vertical safeAreaBar with spacing; extends scroll edge effects unlike safeAreaInset; Dart+Swift added 2026-10-23 |
| Search tab / minimizing tabs / bottom accessory | Native SwiftUI APIs added; iPad/iPhone runtime review pending |
| Sidebar tab customization | Stable tab/section customization IDs and optional UserDefaults persistence added; runtime review pending |
| Toolbar grouping / title menus / visibility | Multiple groups/spacers preserved in caller order; title menus and bar/background visibility preferences added; iPad runtime visual review pending |
| Navigation subtitle | iOS26 navigationSubtitle on BloomNativeNavigation; Dart+Swift added 2026-10-23 |
| List section index / spacing / margins | iOS26 sectionIndexLabel + listSectionIndexVisibility; iOS17 listSectionSpacing; iOS26 listSectionMargins; Dart+Swift added 2026-10-23 |
| Label icon spacing | iOS26 labelIconToTitleSpacing + labelReservedIconWidth on BloomNativeLabel; Dart+Swift added 2026-10-23 |
| Rich text / AttributedString | AttributedString runs (traits/colors/links) and markdown across SwiftUI Text and UIKit UITextView; Dart+Swift added 2026-10-23 |
| Presentation styling / sizing / detents | Native APIs added; current simulator checks cover basic sheet/fullscreen/popover only |
| Text input / selection / edit menus / focus | Native text system; focus reconciliation reviewed; IME/hardware keyboard checks pending |
| Media / files / maps / WebKit | iPhone runtime: web load/location, map pin/pan retention across Dart updates, native video play/pause, photos select/cancel, file/share cancel |
| SwiftPM + CocoaPods | SwiftPM + CocoaPods supported; both host builds verified |
| Host extensions / App Groups / App Intents metadata | Generator creates/embeds real extension; full app link/install + metadata/privacy verified |
| Accessibility / localization / RTL / reduced motion | Native semantics, custom/adjustable actions, controlled VoiceOver focus, locale/RTL and reduced-motion behavior implemented; assistive-technology device audit pending |
| Multiwindow / multiple engines / containment | iPad runtime: second scene with launch state, independent counters, close/reopen; existing-session activation and restoration review pending |
| OS/device matrix | iOS15/26 source typechecks and iOS26 simulator host builds; iPhone17 Pro + iPad Pro11/M5 simulators. No physical devices connected |

## Evidence log

- Initial composable tree: 33 Dart tests, clean analysis, iOS15/26 Swift typechecks, simulator build and live input/navigation/presentation/glass checks (see HANDOFF).
- Expanded modules integrated: root ran full Dart analysis clean and **61 tests passed**. Agent work continues, so these results are not a final gate.
- Extension templates were separated from the Flutter-linked plugin: compile the shared ActivityAttributes source directly into the extension target. Full host target link and simulator installation verified; signed-device provisioning remains unverified.

## Apple Dev Docs gap closure & performance pass (2026-11-26)

- Added incremental tree diffing (`BloomNativeTreeDiffer` -> `patchTree`),
  per-node SwiftUI `BloomNodeBox` / `BloomTreeNodeBoxView` observation (with
  `let model: BloomPropsModel` on tree subviews so unchanged nodes never
  re-evaluate), `BloomImageCache` / `BloomCachedAsyncImage` off-thread
  decoding, `BloomHaptics`, and zero-hop main-thread dispatch.
- Added iOS 26 native SwiftUI `WebView` / `WebPage` (with `findNavigator`,
  `webViewContentBackground`, `webViewMagnificationGestures`, `webViewLinkPreviews`)
  and `WKWebView` fallback for iOS 15–25.
- Added `BloomNativeDocumentExporter` (`UIDocumentPickerViewController(forExporting:)`),
  toolbar `sharedBackgroundVisibility` / `pinnedTrailing` / `visibilityPriority` /
  `toolbarMinimizeBehavior`, `.windowActivity` (`@Environment(\.appearsActive)`),
  configurable `BloomNativeWritingToolsBehavior`, `BloomNativeImagePlayground`,
  and `BloomNativeRealityView` (weak-linked in `bloom_native_ui.podspec`).

## Completion gate

Every applicable row must have a public documented API, actual system implementation, availability behavior, focused protocol coverage, native compilation/link evidence, and runtime checks where the environment permits. Templates must be exercised as real host targets. Device/signing limitations and any missing properties must be reported explicitly. Do not infer completeness from a passing Dart suite.

## Specialized native framework UI

The HIG component catalog does not enumerate every framework-provided view.
The user's expanded scope also includes these integrations. This list is active;
an implementation in progress is not a completed public API.

| Framework surface | Implementation | Verification |
| --- | --- | --- |
| PDFKit document viewer | BloomNativePDFView: paging, scale, display configuration/events | iPad rendered local PDF with two-page count and scale callback |
| PencilKit drawing and tool picker | BloomNativePencilCanvas: archives, finger/pencil input, revisioned undo/redo/clear | iPad native canvas/picker rendered; modal picker lifecycle fix under runtime review |
| VisionKit document scanning | BloomNativeDocumentScanner: page files, cancel/error/capability handling | iPad simulator presented actual scanner and camera prompt; camera denial displayed; no scans captured |
| AuthenticationServices Apple sign-in | BloomNativeSignInWithApple: real button/controller, scopes/state/nonce, credential/errors | Native button rendered; account/entitlement flow unverified |
| StoreKit product/store/subscription views | BloomNativeProductView/StoreView/SubscriptionStoreView | Native unavailable store UI rendered for demo IDs; configured products/purchases unverified |
| Store review request | BloomNativeRequestReview: explicit system request | System decides whether a prompt appears; no request made in tests |
| PassKit button and authorization | BloomNativePaymentButton + BloomNativeApplePay; request/attempt IDs, one-shot result, timeout, exact decimal amounts | Button tap reached Dart; authorization/processor flow unverified; shipping selection callbacks implemented; coupon/card/merchant updates added in latest pass |
| SafariServices browser presentation | BloomNativeSafariSheet | iPad loaded developer.apple.com, initial-load event and native close callback verified |
| ContactsUI picker | BloomNativeContactPicker | iPad showed private-access picker; selected simulator sample contact and dismissed |
| MessageUI mail/message composers | BloomNativeMailComposer/MessageComposer | iPad unavailable paths returned/dismissed without configured services; no messages sent |
| EventKitUI event editing/viewing | BloomNativeEventEditor/Viewer; permission-free new editor on iOS17+, versioned read access | iPad rendered native new-event editor; no calendar changes made; existing-event viewer unverified |
| Control Widget shared state | Dart read/update API and App Group boolean storage | 12 focused service tests; Control Center lifecycle pending |

## Expanded integration evidence (2026-10-23)

- Root full package run: **95 tests passed**, clean analysis and rebuilt SwiftPM advanced catalog after focus/picker/status-bar fixes. Subsequent source changes require another gate.
- Full SwiftPM host with generated Widget Extension builds and installs on the iOS26.5 iPhone simulator. Separate fresh CocoaPods host build succeeds with canonical migrated Swift sources.
- Generator verification caught/fixed a Flutter Thin Binary dependency cycle, missing extension executable metadata, and an ignored host Info build setting. Latest generator creates a full host whose built Info enables Live Activities; extension contains its executable, App Intents metadata and privacy manifest. Version/build match the host.
- Root exercised native notification authorization and delivery callback, wrote an App Group widget snapshot, started a Live Activity, and viewed the real compact and expanded Dynamic Island.
- iPad native adaptive tabs, search-role tab, bottom accessory, three-column split/inspector appeared. Inspector hide action worked through the native accessibility interface. Status-bar visibility initially failed because Flutter's parent controller owned the bar; the platform-service lifecycle fix now hides the actual bar in the rebuilt iPad catalog. Removing the last wrapper still needs a live restoration check.
- The multiwindow catalog initially launched with a missing Directionality error; root wrapped the example in WidgetsApp. The rebuilt real scene host created `bloom-second` with supplied launch state. Its counter incremented independently, closing it returned to Home, and reopening the host preserved the primary counter while recreating the second with a fresh counter.
- Root integrated PDFKit/PencilKit/VisionKit and AuthenticationServices/StoreKit/PassKit button modules. Focused document+commerce tests passed 9/9; runtime catalog checks remain. Root added application locale/text-direction forwarding into the SwiftUI environment; 13 tree tests pass, including Arabic/RTL host payload.
- Latest root full run: **120 tests passed**, analyzer clean. Complete SwiftPM advanced host built/installed after all new framework dispatchers were integrated; a fresh CocoaPods full-package documents host built too. Source continues changing for the shared PencilKit modal lifecycle fix, so another native build/typecheck is required afterward.
- Added native accessibility values/traits/grouping/named and adjustable actions; standalone and composable hosts inherit application locale/direction. Cooperative gesture mode is opt-in; exclusive native interaction remains default. Glass transitions/activity rings honor Reduce Motion. VoiceOver and RTL visual audits remain outstanding.
- Older-iOS audit fixed unnecessary lazy-grid gating, explicit availability for Grid/Gauge/MultiDatePicker and Charts features, and native List selection/sort controls when newer Table APIs are unavailable. Root caught a widget Gauge metadata regression in the full suite and removed unused callback metadata from static widget payloads.
- Multiwindow template and catalog compile in an independent host. APNs delivery, push-to-start, device signing, and Siri/Control Center lifecycle remain device/system verification items, not server services supplied by this package.

## Latest implementation follow-up (2026-10-23)

This follow-up builds on the existing `feat/bloom-native-ui-ios26` branch,
including its rich-text additions. See [IMPLEMENTATION_STATUS.md](IMPLEMENTATION_STATUS.md)
for the concise added/remaining handoff.

- Native Transferable drag/drop (iOS16+): text and URL sources, optional native
  previews, ordered transferred items, local drop coordinates, targeting events,
  and enabled-state control. Cross-app runtime checks remain pending.
- Native scroll positioning/snapping (iOS17+) and per-target visibility events
  (iOS18+), including stable outer target identities and duplicate-ID checks.
- Apple Pay coupon/card/merchant-session updates: exact summary amounts,
  one-shot IDs, cancellation/timeout cleanup, native coupon errors, and explicit
  backend rejection. No financial transaction was performed.
- TipKit inline/popover tips and explicit Dart startup configuration (iOS17+), plus
  native translation presentation (iOS17.4+) with optional replacement action,
  controlled dismissal and accurate minor-version availability reporting.

Root final combined gate for this follow-up: **182 tests passed**, clean package
analysis, full isolated Swift source typechecks for iOS15/26, and a successful
CocoaPods simulator host build after refreshing source discovery with pod install.
TipKit and Translation are weak-linked in the built plugin. The new interactions
were not exercised on a phone in this pass. Earlier native warnings remain.

## Additional native UI pass (2026-10-23)

- Native search now includes suggestions/completions, scopes, submit/cancel,
  optional controlled presentation/focus; see [SEARCH_IOS.md](SEARCH_IOS.md).
- Added LabeledContent, ControlGroup platform styles, ViewThatFits and Form styles.
- Added SwiftUI Canvas; see [CANVAS_IOS.md](CANVAS_IOS.md). Actual native drawing
  includes paths, shapes, text, assets/symbols and scoped graphics contexts.
- Added PHLivePhotoView display/playback from paired local resources; see
  [LIVE_PHOTO_IOS.md](LIVE_PHOTO_IOS.md). Valid-pair playback remains unverified.
- Root combined gate: **199 tests passed**, clean analysis, full-source iOS15/26
  typechecks and CocoaPods simulator host build. iPhone17 rendered native form
  rows/control groups/adaptive fitting/Canvas and displayed search suggestions.
  Search query/scope/submit runtime and Live Photo resources still need checks.

## iOS26-specific completion pass (2026-10-23)

Added native attributed TextEditor, Chart3D (including mixed surface/mark
content and full camera angles), and SwiftUI shapes/gradient/material/mesh
styles. Public guides and examples are linked from NATIVE_IOS.md. Root verified
**216 tests**, clean analysis, complete frozen-source iOS15/26 typechecks, and
a CocoaPods simulator build using the current source. iPhone17 rendered the
3D surface and gradient shape. Attributed editor styling was corrected and
verified visually before/after editing; its replay passed all5 evaluated steps.
Native search query/scope/submit now pass a recorded13-step replay. Broader
runtime/device/service completion gates remain open; these results do not prove
exhaustive coverage of every SDK view/modifier.
