# Native iOS views from Dart

`BloomNativeView` hosts a real SwiftUI hierarchy in a Bloom/Flutter screen. Dart
owns application state and callbacks. iOS owns layout, controls, navigation,
keyboard focus, accessibility and presentation transitions.

## Start with a native screen

```dart
import 'package:bloom_native_ui/bloom_native_ui.dart';

// Inside your StatefulWidget's build method:
BloomNativeView(
  child: BloomNativeNavigation(
    title: 'Settings',
    child: BloomNativeForm(children: [
      BloomNativeSection(title: 'Account', children: [
        BloomNativeTextField(
          key: 'name',
          placeholder: 'Your name',
          value: name,
          onChanged: (value) => setState(() => name = value),
        ),
        BloomNativeToggle(
          key: 'notifications',
          label: 'Notifications',
          value: notifications,
          onChanged: (value) => setState(() => notifications = value),
        ),
      ]),
    ]),
  ),
)
```

Use this as a screen body or place it in `Expanded`. For an embedded fragment,
provide `height` or other bounded parent constraints. Native nodes are descriptions
of SwiftUI views, rather than Flutter `Widget`s. Place regular Flutter widgets
alongside `BloomNativeView`; compose native nodes inside it. One native hierarchy
allows system navigation, menus, presentations and shared glass effects to work
together.

Run the catalog from `example/` after creating an iOS host:

```sh
flutter create . --platforms=ios
flutter run -t lib/native_catalog.dart
```

## Available building blocks

| Area | Dart API | Native implementation |
| --- | --- | --- |
| Text and icons | `BloomNativeText`, `BloomNativeSymbol` | Dynamic Type `Text`, SF Symbols |
| Layout | `BloomNativeRow`, `Column`, `Stack`, `Spacer`, `Divider` | SwiftUI stacks and layout |
| Scrolling | `BloomNativeScrollView`, `BloomNativeScrollTarget`, `List`, `Form`, `Section` | Native scroll/list/form hierarchy, controlled target position, paging/view-aligned snapping, and target visibility callbacks |
| Actions | `BloomNativeButton`, `Menu` | System buttons, nested native menus and roles |
| State controls | `BloomNativeToggle`, `Slider`, `Stepper` | Native switches, sliders, steppers |
| Input | `BloomNativeTextField`, `TextEditor` | Native text editing; secure field and keyboard types |
| Selection | `BloomNativePicker`, `DatePicker` | Menu/segmented/wheel picker; compact/calendar/wheel date picker |
| Progress | `BloomNativeProgress` | Native determinate progress or activity indicator |
| Navigation | `BloomNativeNavigation`, `NavigationLink` | NavigationStack (NavigationView on iOS 15), native back gestures |
| Toolbars and search | Navigation `leading`, `trailing`, `bottomBar`, `searchText` | Native toolbar placements and searchable navigation |
| Tabs | `BloomNativeTabs`, `BloomNativeTab` | System TabView, selection and badges |
| Presentations | `BloomNativePresentation` | Native sheet, full-screen cover, popover |
| Dialogs | `BloomNativeAlert` | System alert or confirmation dialog |
| Glass | `BloomNativeGlass`, `GlassGroup`, `.glass()` | SwiftUI Liquid Glass, shared namespaces and native transitions |

Names abbreviated in the table retain the `BloomNative` prefix: for example,
`Column` means `BloomNativeColumn`.

Layout modifiers `.padding()`, `.frame()`, `.background()`, `.tint()`,
`.disabled()`, `.opacity()`, `.navigationTitle()` and `.accessibility()`
operate on the native tree. Apply `.frame(height: 120)` to a text editor or other
view that needs a constrained native height.

## Expanded iOS catalog

See [IOS_COVERAGE.md](IOS_COVERAGE.md) for the complete Apple HIG inventory and
current verification gaps. The package is still undergoing integration review.

| Module | Public APIs |
| --- | --- |
| Content and collections | `BloomNativeImage`, `BloomNativeLabel` (SF Symbol or custom native icon), `DisclosureGroup`, `GroupBox`, `OutlineGroup`, `Grid`, `GridRow`, `LazyGrid`, `LazyVStack`, `LazyHStack`, `Table`, `ContentUnavailable` |
| Selection and interaction | `BloomNativeColorPicker`, `MultiDatePicker`, `PageView`, `ContextMenu`, `SwipeActions`, `Refreshable`, `Link` |
| Charts | `BloomNativeChart`, `ChartDatum`, native line/bar/area/point/rule/rectangle/sector marks, axes, legend and x/y selection (iOS 17+) |
| Advanced navigation | `BloomNativeNavigationStack`, `NavigationSplitView`, inspector, tab sections, search-role tabs, sidebar adaptation, bottom accessory, minimization |
| System content | `BloomNativeWebView` (WebKit), `Map` (MapKit), `Video` (AVKit), `QuickLook` |
| System pickers | `BloomNativeShareSheet`, `DocumentPicker`, `PhotoPicker`, `Camera` |
| Framework system tools | `BloomNativePrintButton`, Wallet pass, media picker, ReplayKit broadcast picker |
| Text system | `BloomNativeTextView`, data detectors, text selection and edit-menu actions; text-field focus/content types/autofill/submit labels |
| Application | `BloomNativeApplication`, `QuickAction`, `ActivityRings`, iPad scene activation/destruction |
| System surfaces | `BloomNativeSystemExperiences`, notification services, App Group widget snapshots/reloads, Live Activity lifecycle, WidgetKit/ControlWidget/App Intents templates |

Some SwiftUI features need a newer OS than the package's iOS 15 baseline. On
iOS 15, Grid, Gauge, MultiDatePicker, and Swift Charts show an explicit native
availability message instead of becoming an unknown view. Their typed
`onUnavailable` callbacks receive a `BloomNativeAvailabilityIssue` with the
feature, minimum iOS version, current version, and message. Lazy grids use the
SwiftUI iOS 14 API and work on the iOS 15 baseline. Swift Charts renders on
iOS 16; chart selection and sector marks require iOS 17. Tables use SwiftUI
`List` row selection and sort buttons before iOS 17.4, when the dynamic native
`Table` API becomes available.

Use `example/lib/extended_catalog.dart` for components, charts and system content.
Keep a navigation stack inside each tab that needs navigation. Give destination
content a `.navigationTitle(...)`; nesting a second navigation stack inside a
stack destination interferes with native bars and transitions.

### iOS 26 native options

`BloomNativeTabs` accepts `minimizeBehavior`, `searchActivation`, search-role tabs,
`bottomAccessory` and `inlineAccessory`, plus iPad sidebar slots. A bottom
accessory uses native system placement; iOS manages its expanded/inline state.
For a sidebar-adaptable tab view, pass a stable `customizationKey` to persist
the person's tab visibility and ordering in the app's standard `UserDefaults`.
Tab ids become stable customization ids automatically; provide a stable
`customizationId` for each customizable `BloomNativeTabSection`. Set
`customizable: false` on a tab or section to keep it fixed. The customization
API is available on iOS 18+;
older systems keep the declared tab order and visibility. `tabBarVisibility`
and `tabBarBackgroundVisibility` let the native container manage tab-bar
visibility and its system background, including the iOS 26 glass background.

`BloomNativeNavigation` accepts `titleMenuItems` to attach native actions to
the navigation title, plus `toolbarVisibility` and
`toolbarBackgroundVisibility` preferences. Title menus require iOS 16+; on
iOS 15 the title menu is omitted. Toolbar background visibility is a system
preference and may be resolved by the surrounding navigation container.

`BloomNativePresentation` accepts custom fraction/height/system detents,
`selectedDetent` with `onSelectedDetentChanged`, background material/color,
background interaction, corner radius, compact adaptation and sizing. Native
availability determines which options are applied on older OS releases.

Modifiers `.backgroundExtension()`, `.scrollEdge()`, `.transitionSource()` and
`.zoomTransition()` use Apple's system APIs. A source and destination must share
a namespace in the same `BloomNativeView`; glass groups establish their own
namespace. `.colorScheme()`, `.locale()`, `.direction()` and `.safeArea()` configure
the native environment.

Text fields support keyboard type, content type, capitalization, submit label,
multiline axis and focus callbacks. Editable text editors support keyboard type,
content type, capitalization and autocorrection settings. Use stable keys for
text input and update controlled focus values when receiving focus events.

### Pickers, files and permissions

Native document/photo pickers return local files through typed Dart callbacks.
Keep the host mounted while a picker is presented. Set its `isPresented` value
to false in `onDismiss`. Camera capture requires the host's camera usage string;
video capture also requires a microphone usage string and permission. A simulator
without a camera reports an error. Web/video samples need network access.

### Widgets, Live Activities, controls and shortcuts

System extensions execute Swift independently of the Dart runtime. Supply their
state using App Group snapshots and customize their SwiftUI templates. The
[extension setup guide](ios/Extensions/templates/README.md) includes a generator
that creates a real Xcode target, embeds it, merges App Group entitlements, and
adds App Shortcuts and the iOS26 SnippetIntent to the main app target.

```sh
ruby tool/configure_ios_extensions.rb \
  --project /path/to/app/ios/Runner.xcodeproj --target Runner \
  --bundle-id com.example.app.BloomWidgets --app-group group.com.example.app
```

The script refuses existing targets/output folders. Run `flutter pub get` first
so the generated extension can use the app's version/build number. Keep extension
version/build numbers synchronized with the host for subsequent releases. Device
installation needs your team's App Group provisioning. Local notifications do
not require a notification server; APNs delivery needs host entitlements and a
server configured by the app developer.

`BloomNativeBroadcastPicker.onScreenCaptureChanged` reports the `UIScreen`
capture state for the display containing the picker, including its initial
state and later changes. iOS uses this state for screen recording and mirroring
as well as ReplayKit; it does not report whether a broadcast extension is
uploading or has finished processing. The picker tap event only confirms that
the person opened ReplayKit's system picker.

## State and identity

Controls use ordinary Dart values and callbacks. Update the matching value in
`setState`, a notifier or your app's state system. The native control responds
immediately; revision acknowledgements prevent older Dart updates from rolling
back newer typing, dragging or selection.

Give dynamically reordered siblings stable string `key`s. Keys must be unique
among siblings. Unkeyed children use their position. Keep the containing
`BloomNativeView` mounted to preserve focus, navigation and presentation state.
Callbacks are routed through the latest Dart tree and never serialized to iOS.

Native events carry a monotonically increasing per-node revision. The host echoes
received revisions with the next props update; built-in editors and controls keep
newer local edits until those revisions are acknowledged. Removed nodes and
replayed/out-of-order events do not invoke current callbacks.

## Shared glass and morphing

```dart
BloomNativeGlassGroup(
  children: [
    BloomNativeSymbol('pencil')
        .frame(width: 64, height: 64)
        .glass(key: 'pencil', effectId: 'pencil',
            shape: BloomNativeGlassShape.circle, interactive: true),
    if (expanded)
      BloomNativeSymbol('eraser.fill')
          .frame(width: 64, height: 64)
          .glass(key: 'eraser', effectId: 'eraser',
              shape: BloomNativeGlassShape.circle, interactive: true),
  ],
)
```

Use a glass group to share an effect container and namespace. `spacing` controls
when nearby glass shapes interact; `layoutSpacing` controls the space between
children. Insert/remove keyed children through normal Dart rebuilds to let iOS
animate the transition. `effectId`, `unionId` and `transition` map to SwiftUI's glass
identity, union and transition APIs. Reduced Motion disables the group's explicit
spring animation.

Materials: `regular`, `clear`, `identity`. Shapes: rounded rectangle, capsule,
circle. `tint`, `cornerRadius` and `interactive` configure custom native glass.
Buttons use the actual system `.glass`/`.glassProminent` style. Use standard controls
for their specialized interaction behavior.

On iOS 26, native glass can refract Flutter content behind the host. On iOS 15–25,
the package uses system materials and available control styles. Shared glass
morphing requires iOS 26 and a shared native host.

## Motion and animation

Transforms animate natively: SwiftUI animates each change, so Dart sends only
the new target value, not frames.

```dart
BloomNativeText('Breathe')
    .frame(width: 240, height: 240)
    .glass(shape: BloomNativeGlassShape.circle,
        material: BloomNativeGlassMaterial.clear)
    // Grows over 4 s whenever `inhaling` flips.
    .scale(inhaling ? 1 : .62,
        animation: const BloomNativeAnimation.easeInOut(duration: 4));

// An endless drift: flip `alive` once after the view appears.
glow.blur(24).offset(
  x: alive ? 60 : -70,
  animation: const BloomNativeAnimation.easeInOut(duration: 7).repeatForever(),
);
```

| Modifier | SwiftUI | Compose |
| --- | --- | --- |
| `.offset(x:, y:)` | `offset(x:y:)` | `graphicsLayer` translation |
| `.scale(value, y:, anchorX:, anchorY:)` | `scaleEffect(x:y:anchor:)` | `graphicsLayer` scale |
| `.rotation(degrees)` | `rotationEffect(_:anchor:)` | `graphicsLayer` rotationZ |
| `.blur(radius)` | `blur(radius:opaque:)` | `Modifier.blur` (Android 12+) |
| `.fade(value, animation:)` | `opacity` | `graphicsLayer` alpha |

`BloomNativeAnimation` offers `linear`, `easeIn`, `easeOut`, `easeInOut`,
`spring`, `bouncy` and `smooth`, with `delayed`, `speedMultiplier`, `repeated`
and `repeatForever`. Each modifier animates only its own value. Endless
animations last for the lifespan of the native view and are switched off with
Reduce Motion.

Liquid Glass blurs the content behind it and reflects surrounding color, so
moving color behind a clear glass shape is what makes it read as liquid.

`.onTap()` wraps content in a native button with a press-scale and a light
haptic. `.clipShape()` supports every `BloomNativeClipShape`; on iOS the organic
Material shapes (clover, cookie, burst, sunny, ghostish, slanted) are SwiftUI
paths that approximate Android's `MaterialShapes`. `BloomNativeStack(alignment:)`
accepts `topLeading`, `top`, `topTrailing`, `leading`, `trailing`,
`bottomLeading`, `bottom` and `bottomTrailing` (or the Compose `Start`/`End`
names).

`BloomNativeChart(seriesColors: {'Series': color})` maps series to colors with
`chartForegroundStyleScale`. Without it, Swift Charts uses the system palette.

## Sheets, popovers and alerts

```dart
BloomNativePresentation(
  child: nativePage,
  isPresented: showSheet,
  onDismiss: () => setState(() => showSheet = false),
  content: BloomNativeNavigation(
    title: 'Edit profile',
    child: nativeProfileForm,
  ),
)
```

Set `isPresented` from Dart. Native dismissals call `onDismiss`; set the value false
there. Sheet detents require iOS 16+; iOS 15 uses the system default sheet.
Sheet content shares the same Dart state and callbacks as the underlying
page. Configure medium/large detents, drag indicator and interactive dismissal.
Full-screen covers and popovers use `BloomNativePresentationStyle`; iOS adapts
popovers to the device and available space. Presentation content is native nodes.

`BloomNativeAlert` accepts native button actions with `normal`, `cancel` or
`destructive` roles. Set `confirmationDialog: true` for the system confirmation
presentation. Use `automatic` button style for actions in menus and dialogs.

## Add your own SwiftUI or UIKit view

Native content and controls need no application Swift code. System extensions,
scene hosting and the iPad main menu require the host setup described in their
guides. For an app-specific native view, register a builder after plugin
registration in your iOS AppDelegate:

```swift
import bloom_native_ui
import SwiftUI

BloomNativeViewRegistry.register("app.nativeAction") { context in
    AnyView(
        Button(context.props["title"] as? String ?? "Continue") {
            context.emit("press", nil)
        }
        .buttonStyle(.borderedProminent)
    )
}
```

Then use the registered type from Dart:

```dart
BloomNativeNode(
  type: 'app.nativeAction',
  props: {'title': 'Continue'},
  events: {'press': (_) => continueFlow()},
)
```

The builder receives `props`, rendered `children`, named `slots`, and `emit`.
Return a SwiftUI view erased to `AnyView`, or a `UIViewRepresentable` /
`UIViewControllerRepresentable` for UIKit. Builders run on the main thread. Use
app-specific type names rather than built-in names. Props support strings, finite
numbers, booleans, lists, and string-keyed maps. Unknown types invoke the host's
`onError`; without it, Flutter reports a developer error.

## Platforms and packaging

Additional system framework guides:

- [PDFKit, PencilKit and scanning](example/DOCUMENTS_IOS.md)
- [Apple sign-in and StoreKit views](COMMERCE_AUTH_IOS.md)
- [Apple Pay authorization](APPLE_PAY_IOS.md)
- [Safari, Contacts, composers and Calendar](PLATFORM_SHEETS_IOS.md)
- [MapKit controls, overlays and Look Around](MAPS_IOS.md)
- [Interactive widgets and Live Activities](WIDGET_ACTIONS_IOS.md)

The composable tree currently targets iOS. Supply `fallback` to render regular
Flutter content on Android, web or desktop. Existing `BloomGlass*` widgets still
provide their existing platform-specific rendering choices.

Requirements: Flutter 3.41+, iOS 15+, Xcode 26+ to compile iOS 26 Liquid Glass.
The plugin supports Swift Package Manager and CocoaPods. Include the package normally;
no application method-channel plumbing is needed. The standalone Flutter glass
renderer uses `liquid_glass_widgets` under its MIT license.

## Accessibility, localization and gestures

Native controls retain their system accessibility behavior. Composite content
can add a value, traits, grouping, named actions and adjustable actions:

```dart
BloomNativeText('Delivery').accessibility(
  label: 'Delivery progress',
  value: '80 percent',
  children: BloomNativeAccessibilityChildren.combine,
  traits: {BloomNativeAccessibilityTrait.header},
  actions: [BloomNativeAccessibilityAction(
    id: 'details', label: 'Show details', onPressed: openDetails,
  )],
);
```

`onAdjust` receives native increment/decrement accessibility actions. Both the
composable host and standalone glass views inherit Flutter's application locale
and text direction. System Dynamic Type continues to control semantic fonts.
VoiceOver focus can be requested and observed on an accessibility wrapper with
`focused` and `onFocusChanged`. Glass and zoom transitions and activity rings
honor the system Reduce Motion setting.

`BloomNativeView` defaults to `BloomNativeGestureMode.exclusive` so native
scrolling and controls respond immediately. Use `cooperative` when ancestor
Flutter gestures should participate; an ancestor that wins prevents the native
view from receiving that gesture. Prefer one native scroll hierarchy for a
screen instead of nesting competing Flutter and native scroll views.

Use stable target IDs for native paging or to move to a target from Dart.
`onTargetChanged` reports the target selected by a user's scroll gesture;
updating `targetId` scrolls to the requested target. Position and snapping use
SwiftUI's iOS 17 APIs and fall back to ordinary scrolling on iOS 15–16.
Visibility callbacks use SwiftUI's iOS 18 API and are ignored on iOS 15–17.
Target IDs must be unique in a scroll view.

```dart
BloomNativeScrollView(
  targetId: selectedCardId,
  targetBehavior: BloomNativeScrollTargetBehavior.viewAligned,
  anchor: BloomNativeScrollAnchor.center,
  onTargetChanged: (id) => setState(() => selectedCardId = id),
  child: BloomNativeColumn(children: [
    for (final card in cards)
      BloomNativeScrollTarget(
        id: card.id,
        onVisibilityChanged: (visible) => updateVisibility(card.id, visible),
        child: card.nativeView,
      ),
  ]),
);
```


## Widget and Live Activity content from Dart

`BloomNativeWidgetContent` accepts the static native subset supported by the
extension renderer: text, symbols, stacks, spacing, native asset images, links,
progress/gauges, padding, frames, backgrounds and tint. It rejects callbacks and
unsupported nodes at construction. Asset images must be included in the
extension's own asset catalog. WidgetKit controls run App Intents in Swift.

```dart
final content = BloomNativeWidgetContent(
  BloomNativeColumn(children: [
    BloomNativeText('Delivery', style: BloomNativeTextStyle.headline),
    BloomNativeText('Arriving in 5 minutes'),
    BloomNativeProgress(value: 0.8),
  ]).padding(12),
);
await updateWidgetContent(
  appGroupIdentifier: 'group.com.example.app',
  kind: 'com.example.app.BloomWidgets.snapshot',
  content: content,
);
// The same content can be used for a Live Activity's expanded regions:
await BloomNativeSystemExperiences.startActivity(
  identifier: 'Delivery',
  snapshot: content.toActivitySnapshot(detail: 'Arriving soon'),
);
```

Live Activities expose stale dates, relevance and dismissal policies. Request
an activity push token explicitly when using an APNs provider; push-to-start
updates are opt-in on iOS17.2+. Token rotation arrives on native event streams.
A server, APNs credentials and host entitlements remain application setup.

Control Widgets share their boolean with the host through the configured App
Group. The generator's key is `<extension bundle id>.control.enabled`:

```dart
final enabled = await BloomNativeSystemExperiences.readControlValue(
  appGroupIdentifier: 'group.com.example.app',
  key: 'com.example.app.BloomWidgets.control.enabled',
);
await BloomNativeSystemExperiences.updateControlValue(
  appGroupIdentifier: 'group.com.example.app',
  key: 'com.example.app.BloomWidgets.control.enabled',
  value: !enabled,
);
```

Read again when the app resumes to reflect changes made in Control Center.
Updating the value requests a system control reload. Both operations require
iOS18+ and the same App Group entitlement in the host and extension.


## iPad windows and application status bar

The [multiwindow setup guide](ios/Extensions/templates/BloomSceneDelegate.md)
provides a native scene delegate with one Flutter engine per window, stable
scene identity, URL/shortcut lifecycle forwarding and initial scene state.
`BloomNativeApplication.activateScene` reuses an existing session for the given
identifier or requests a new session; UIKit reports asynchronous failures on
`sceneErrors`. Enable multiwindow in the host before using this API.

`BloomNativeStatusBar(visible: false, child: ...)` owns status-bar visibility
while its native content is active. The most recently activated wrapper wins;
removing the last one restores visibility. `BloomNativeApplication.setStatusBarStyle`
sets light/dark content through the platform service. Both APIs affect the
application's actual status bar rather than rendering a replacement.

`BloomNativeSystemUi` can set `statusBarVisible` and
`homeIndicatorAutoHidden` independently. Omitted preferences inherit an earlier
active wrapper; removing the final wrapper restores visible chrome. These are
application chrome preferences. iOS decides when to hide the home indicator
and can reveal it again after a gesture.

## Video and Picture in Picture

`BloomNativeVideo` exposes `allowsPictureInPicture`,
`automaticallyStartsPictureInPicture`, automatic full-screen entry/exit and
`requiresLinearPlayback`. `onPictureInPictureState` reports native start/stop
and failure lifecycle events; failures also reach `onError`.

Configure a playback audio session and the host's Audio, AirPlay and Picture in
Picture background mode for background video. Device capability and AVKit
policy determine whether PiP can start. These options configure Apple's
`AVPlayerViewController`; the package does not draw a floating video substitute.


## iPad main menu and hardware shortcuts

UIKit's main menu is built by the application delegate. Follow the
[menu setup guide](ios/Extensions/templates/BloomNativeMenuSystem.md): import
`bloom_native_ui` and use `BloomNativeAppDelegate` as the existing AppDelegate's
base class, or forward the three documented menu methods from your current
base class. Plugin registration stays in your app's existing registration path.
`BloomNativeMenuBar` then contributes real menus and native keyboard commands.
Use unique menu namespaces within a window. The coordinator resolves the active
responder's window; it does not choose an arbitrary scene or steal text focus.

### Native drag and drop

On iOS 16+, `draggableText` and `draggableUrl` use SwiftUI's real transferable
system drag sources. Both accept an optional native `preview`. A
`dropDestination(onDrop: ..., urls: true)` receives URL values; the default
receives plain text. `BloomNativeDrop` includes ordered `items` and local `x`/`y`
coordinates in points. `onTargetedChanged` supports native hover highlighting.
Set `enabled: false` to reject transfers. System transfer acceptance happens
before the Dart callback; validate application data in the callback. iOS 15
retains the content without installing these interactions.

```dart
BloomNativeText('Drag link')
    .draggableUrl(Uri.parse('https://example.com'));
BloomNativeText('Drop links here').dropDestination(
  urls: true,
  onDrop: (drop) => receiveLinks(drop.items),
);
```

These modifiers operate inside the shared native view host and support system
cross-app transfers. Cross-app gestures still need device verification.

## TipKit and system translation

Use [`BloomNativeTipView` and `BloomNativeTranslationPresentation`](TIPS_TRANSLATION_IOS.md)
for native TipKit tips and Apple's translation popover. TipKit requires one
explicit app-level `BloomNativeTips.configure(...)` call before showing tips.

### Native form and adaptive layout building blocks

`BloomNativeLabeledContent(title: 'Version', child: BloomNativeText('1.0'))`
uses SwiftUI's native label/value alignment in forms and other containers. Use
`label:` instead of `title:` for a custom native label. It requires iOS 16;
iOS 15 shows the label/value row plus an availability report.

`BloomNativeForm(style: BloomNativeFormStyle.columns, children: [...])` selects
native columns, grouped, or automatic form styling (explicit styles iOS 16+).
On iOS 15 the default system form remains available.

`BloomNativeControlGroup(controls: [...], label: ..., style: ...)` groups real
native buttons and controls. Automatic/navigation styles require iOS 15,
menu/compactMenu require iOS 16.4, and palette requires iOS 17. Labels use the
native labeled group on iOS 16+ and remain visible above the group on iOS 15.
Unavailable styles fall back to the default group with an availability report.

`BloomNativeViewThatFits(candidates: [...], axes: ...)` asks native SwiftUI to
choose the first candidate whose ideal size fits, in horizontal, vertical, or
both axes (iOS 16+). Order candidates from most detailed to most compact. iOS 15
shows the first candidate and reports availability. These components accept
`onUnavailable` for typed OS availability events.

### More iOS 26 views

`BloomNativeRichTextEditor` edits attributed documents through the iOS 26 native
text system, with styled runs and controlled or native selection. See
[RICH_TEXT_EDITOR_IOS.md](RICH_TEXT_EDITOR_IOS.md).

`BloomNativeChart3D` adds numeric 3D marks, grid-backed native surfaces, camera
poses/projections and axis domains. See [CHARTS_3D_IOS.md](CHARTS_3D_IOS.md).

`BloomNativeGraphics` renders SwiftUI shapes using native colors, materials,
gradients and meshes. See [GRAPHICS_IOS.md](GRAPHICS_IOS.md). A runnable combined
example is `example/lib/ios26_catalog.dart`.
