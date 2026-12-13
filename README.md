# bloom_native_ui

Build native iOS views directly from Dart. `BloomNativeView` hosts a composable
SwiftUI hierarchy with native layout, controls, navigation, menus, presentations
and iOS 26 Liquid Glass. Application state and callbacks stay in Dart.

```dart
BloomNativeView(
  child: BloomNativeNavigation(
    title: 'Settings',
    child: BloomNativeForm(children: [
      BloomNativeToggle(
        key: 'notifications',
        label: 'Notifications',
        value: notifications,
        onChanged: (value) => setState(() => notifications = value),
      ),
    ]),
  ),
)
```

See [the native iOS guide](NATIVE_IOS.md) for all controls, shared glass/morphing,
native sheets and dialogs, state/identity, and registering custom SwiftUI or UIKit
views. Run `example/lib/native_catalog.dart` for a complete native demo.

System framework guides cover [maps and Look Around](MAPS_IOS.md),
[PDFs, drawing and scanning](example/DOCUMENTS_IOS.md),
[Safari, contacts and composers](PLATFORM_SHEETS_IOS.md),
[Apple sign-in and StoreKit](COMMERCE_AUTH_IOS.md),
[Apple Pay with shipping updates](APPLE_PAY_IOS.md), and
[interactive widgets and Live Activities](WIDGET_ACTIONS_IOS.md).
See [iOS coverage and verification](IOS_COVERAGE.md) for platform requirements
and remaining device/service checks.

The existing `BloomGlass*` widgets also provide individual SwiftUI and Jetpack
Compose controls, with Flutter fallbacks on other platforms. `BloomNativeView`
hosts a composable SwiftUI hierarchy on iOS and a Jetpack Compose Material 3
Expressive hierarchy on Android; provide `fallback` for web and desktop.

See [the native Android guide](NATIVE_ANDROID.md) and
[Android coverage ledger](ANDROID_COVERAGE.md) for Android 16, Material 3
Expressive, Adaptive navigation, and Jetpack Glance details.

## Install

```yaml
dependencies:
  bloom_native_ui:
    git: https://github.com/Chidi09/bloom_native_ui.git
```

Android hosts must compile against API 37 (`compileSdk = 37` in
`android/app/build.gradle.kts`), which needs Android Gradle plugin 9.1.1 or
newer. The current Flutter template pins AGP 9.1.0 and `flutter.compileSdkVersion`
(36), so update both in a new app.

The package pins Compose BOM `2026.09.00` and Material 3 `1.5.0`, whose AARs
declare `minCompileSdk=37` with minor level 0, so plain `compileSdk = 37` is
enough. Compose 1.13 (BOM `2026.11.01` and later) declares minor level 1. With
AGP 9.1.1, an app that pulls in Compose 1.13 still built against `android-37.0`
in our test. If a newer AGP's `checkDebugAarMetadata` asks for 37.1, install
"Android SDK Platform 37.1" and set:

```kotlin
android {
    compileSdk { version = release(37) { minorApiLevel = 1 } }
}
```

AGP 9.1.1 builds with this setting but warns that it was tested only up to
compile SDK 37.0. Add `android.suppressUnsupportedCompileSdk=37.1` to
`gradle.properties` to silence the warning, or use an AGP version tested
with 37.1.

## Usage

Import `package:bloom_native_ui/bloom_native_ui.dart`. When using the Flutter glass
fallback, initialize and wrap the app once:

```dart
Future<void> main() async {
  await BloomNativeUi.initialize();
  runApp(BloomNativeUi.wrap(const MyApp()));
}
```

```dart
import 'package:bloom_native_ui/bloom_native_ui.dart';

BloomGlassPanel(
  title: 'Now playing',
  subtitle: 'Quiet moments',
  icon: 'music.note',
)
```

On iOS, every control uses native rendering by default. The tab bar embeds
Apple's `UITabBarController` through SwiftUI, so iOS handles its Liquid Glass
lens, quick taps, drag tracking, and accessibility. On Android, panels and tab
bars use Flutter-rendered live glass by default; the other controls use Compose.
For example:

```dart
BloomGlassTabBar(
  items: const [
    BloomGlassTabItem(id: 'home', label: 'Home', icon: 'house'),
    BloomGlassTabItem(id: 'search', label: 'Search', icon: 'magnifyingglass'),
  ],
  selectedId: selectedId,
  onSelected: (id) => setState(() => selectedId = id),
)
```

Pass `renderer: BloomGlassRenderer.native` to request a native control, or
`renderer: BloomGlassRenderer.flutter` to use Flutter glass. The default is
`BloomGlassRenderer.auto`, which follows the platform choices above.

```dart
BloomGlassButton(
  label: 'Continue',
  style: BloomGlassButtonStyle.prominent,
  onPressed: continueFlow,
)
```

```dart
BloomGlassToggle(
  label: 'Airplane mode',
  value: airplaneMode,
  onChanged: (value) => setState(() => airplaneMode = value),
)
```

```dart
BloomGlassSegmentedControl(
  segments: const ['Day', 'Week', 'Month'],
  selectedIndex: selectedIndex,
  onSelected: (index) => setState(() => selectedIndex = index),
)
```

```dart
BloomGlassTabBar(
  items: const [
    BloomGlassTabItem(id: 'home', label: 'Home', icon: 'house'),
    BloomGlassTabItem(id: 'search', label: 'Search', icon: 'magnifyingglass'),
  ],
  selectedId: selectedId,
  onSelected: (id) => setState(() => selectedId = id),
)
```

## Platform support

| Platform | Rendering |
| --- | --- |
| iOS 15+ | SwiftUI material |
| iOS 26+ | SwiftUI Liquid Glass |
| Android | Jetpack Compose + Material 3 translucent surface |
| Web and desktop | Flutter frosted fallback |

Query the installed native implementation with
`final caps = await BloomNativeUi.capabilities();`. The result reports the
platform, native view support, native glass support, and OS version.

## Compositing limits

The `flutter` renderer uses a fragment shader to blur, refract, and add a
specular rim over live Flutter content when Impeller is available (Flutter
3.27+). On unsupported renderers or when the shader asset cannot load, it uses
a frosted blur with a painted rim.

The `native` renderer uses real Apple system controls or Jetpack Compose UI.
On iOS 26, native Liquid Glass can blur and refract the Flutter content behind
the platform view. Android's native Material surfaces do not provide Apple's
Liquid Glass effect.

`BloomGlassTabBar` reserves 80 logical pixels by default, allowing room for the
system selection lens. Its native bar uses the system's layout. Place it inside
Flutter's `SafeArea` when positioning it near screen edges.

## Performance and input

**Platform view mode.** On Android, `BloomNativeView` is created with
`PlatformViewsService.initSurfaceAndroidView`. Flutter uses Texture Layer
Hybrid Composition (TLHC) for it when it can and otherwise falls back to
Hybrid Composition. Flutter 3.44+ also has an experimental Hybrid
Composition++ mode (Android 14+, Vulkan, Impeller). An app opts in with
`<meta-data android:name="io.flutter.embedding.android.EnableHcpp"
android:value="true" />` inside `<application>` in its manifest, and Flutter
falls back to the normal mode where HCPP is unsupported. No frame-time numbers
are published yet: they will come from a profile build on a real mid-range
phone, not from an emulator.

**Adopting one screen at a time.** Each native control placed directly in a
Flutter widget tree (`BloomGlassButton`, `BloomGlassToggle` and the like) is
its own platform view with its own compositing surface. A Flutter `ListView`
holding many of them is slower than plain Flutter widgets. To move a busy
screen, such as a feed, settings or the tab shell, host it as one
`BloomNativeView` and build its contents from native nodes. The rest of the
app stays ordinary Flutter.

**Haptics.** `BloomNativeHaptics.play(BloomHaptic.confirm)` plays the
platform's own feedback from any Flutter widget, with no platform view. iOS
uses UIKit's feedback generators. Android uses `HapticFeedbackConstants`
(`CONFIRM`, `REJECT`, `TOGGLE_ON`, `SEGMENT_TICK` and others, with fallbacks
on older API levels) and honors the user's touch-feedback setting.

**Device signals.** `await BloomNativeUi.deviceProfile()` reports total
memory, Android's low-RAM flag and Low Power Mode or Battery Saver, so a
plain Flutter page can skip expensive blurs and shaders when they would cost
the most. Reduced motion and refresh rate are already available in Flutter
(`MediaQuery.disableAnimationsOf`, `PlatformDispatcher.instance.displays`).
Power state changes while the app runs; each call reads the current value.

**Video preloading.** `BloomNativeVideo.preload(urls)` writes the leading
bytes into Android's shared 100 MB Media3 disk cache. On iOS it keeps up to 8
assets that have opened their connection and loaded their playability; no
bytes are cached on disk, because AVFoundation has no shared cache for
progressive HTTP video.

**Tree updates.** Each `setState` rebuilds the Dart `BloomNativeNode` tree.
Only the changed nodes cross the channel (`patchTree`). The rebuild and the
diff walk run in Dart before that. Encoding is memoized by node identity: a
node instance reused at the same position keeps its encoding, and the differ
skips its whole subtree. For long feeds, `BloomNativeRowCache` keeps row
nodes between builds and builds a row again only when its item changes
(`==`), so `build()` code stays ordinary:

```dart
final _rows = BloomNativeRowCache<Message>(key: (m) => m.id);

BloomNativeNode buildTree() => BloomNativeLazyVStack(
      children: _rows.build(messages, (m) => BloomNativeLabel(m.text, key: m.id)),
    );
```

Give each row node a `key`, as above: an unkeyed row is placed by index, so
an insert or a reorder moves every row after it off the fast path. Use
immutable items with value equality. Call `_rows.clear()` when a row
depends on something outside its item, such as a theme or a selection held
elsewhere.

Measured with `flutter test tool/bench_tree.dart` on an Apple-silicon Mac,
with one toggle changing per update in a feed of 3-node rows:

| Rows (nodes) | Rebuilt every time: build + diff | Reused rows: build + diff |
| --- | --- | --- |
| 500 (2,000) | 3.3 ms + 0.7 ms | 0.11 ms + 0.03 ms |
| 2,000 (8,000) | 21 ms + 3.4 ms | 0.38 ms + 0.07 ms |
| 10,000 (40,000) | 123 ms + 19 ms | 1.9 ms + 0.4 ms |

The encoding cache and event handler table belong to each `BloomNativeView`.
A reused subtree is not visited at all; handlers of removed nodes are dropped
from the patch's removed list.

Nodes are treated as immutable. Do not mutate a node's props, children or
slots after building it.

**Controlled text fields.** `BloomNativeTextField(value:, onChanged:)` keeps
the text locally on the native side. Each keystroke sends a numbered `change`
event. A `value` arriving from Dart is applied only once Dart has acknowledged
the latest native revision, so an older echo never overwrites newer typing.
On Android, when Dart echoes back the text the field already shows, the
Compose `OutlinedTextField` state is unchanged, so the field keeps its own
selection and composing region. On iOS, the field is SwiftUI's `TextField`;
how marked text behaves when the echo arrives has not been verified yet. A different value from Dart that arrives while the
IME is composing replaces the text and can end that composition.
The same rule covers `focused`: an older focus echo does not dismiss the
keyboard. Fast `adb` typing has been tested on the Android emulator. CJK and
Yoruba IME composition have not yet been tested on a device. If a Dart
`onChanged` rewrites the text (for example to upper case), the field shows
the rewritten value once it is acknowledged, and the platform places the
cursor.

## Wire protocol

The plugin uses the `dev.bloom.native_ui` method channel. Its `capabilities`
method returns platform, native view and glass support, and OS version fields.
Platform view types use `dev.bloom.native_ui/<view-name>` and receive their
initial props through StandardMessageCodec. Each view gets a
`dev.bloom.views/<viewType>_<platformViewId>` method channel; Dart sends a full
replacement props map with `updateProps`, and native code invokes event names
with event payloads on that channel. Null props are omitted.

The view types are `glass_panel`, `glass_button`, `glass_toggle`,
`glass_segmented`, and `glass_tab_bar`. Events are `press`, `change` (new bool),
and `select` (index for segmented controls, item id for tab bars).

## Open source

This package is MIT licensed. All native source code is in this repository;
there are no prebuilt binaries or closed-source SDKs.

Flutter glass uses [liquid_glass_widgets](https://pub.dev/packages/liquid_glass_widgets)
under the MIT license. Requires Flutter 3.41+ and iOS 15+; compile with Xcode 26+
for iOS 26 Liquid Glass. Android uses the host's AGP/Kotlin versions and matches
its Compose compiler automatically.

## Testing

Set `BloomNativeUi.useNativeViews = false` to force Flutter fallbacks in widget
tests.


## iOS coverage review

The expanded native API and system-extension integration are in active review.
See [Native iOS guide](NATIVE_IOS.md), [coverage ledger](IOS_COVERAGE.md), and the
[extended example checklist](example/EXTENDED_CATALOG.md). Android's composable
native tree is deferred until the iOS work is verified.
