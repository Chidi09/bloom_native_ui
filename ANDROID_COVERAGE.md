# Android native UI coverage ledger

Target: Android 17 (`compileSdk = 37`), Jetpack Compose BOM `2026.09.00`, Material 3 `1.5.0`,
Material 3 Adaptive Navigation Suite `1.5.0`, Media3 `1.8.0`, Browser `1.9.0`.

## Core & Material 3 Expressive Coverage

| Category | Android Implementation | Status |
| --- | --- | --- |
| Tree Host & Diffing | `ComposeHostedView` (`createLifecycleAwareWindowRecomposer` for `FlutterActivity`), `BloomTreeStore`, `patchTree` + `updateProps` | Implemented; Kotlin unit tested |
| Layout & Containers | `Column`, `Row`, `Box`, `LazyColumn`/`LazyRow`, `LazyVerticalGrid`, `SubcomposeLayout` (`ViewThatFits`), M3 Expressive `ListItemDefaults.segmentedShapes` + `SegmentedGap` cards | Implemented; live verified |
| Controls | M3 `ButtonDefaults.shapes` (`Button`/`FilledTonalButton`/`ElevatedButton`/`OutlinedButton`), `Switch`, `FilledTonalToggleButton`, `ButtonGroupDefaults.ConnectedSpaceBetween`, `Slider`, `Stepper`, `OutlinedTextField`, `Picker`, `DatePicker`/`DateRangePicker`, `ContainedLoadingIndicator`, `LinearWavyProgressIndicator`, `DropdownMenu` | Implemented; live verified |
| Navigation & Adaptive | `MaterialExpressiveTheme` (`MotionScheme.expressive()`), `Scaffold` + `LargeTopAppBar`, `DockedSearchBar`, `HorizontalFloatingToolbar` (+ `FloatingToolbarDefaults.StandardFloatingActionButton`) on compact screens & `NavigationRail` on medium/expanded screens, `PredictiveBackHandler`, `ListDetail` split view, `ModalBottomSheet`, `AlertDialog` | Implemented; live verified |
| Rich Text & Editor | `AnnotatedString` spans/links/markdown, `BasicTextField` rich-text editor with formatting bar | Implemented |
| Canvas, Graphics & Charts | Compose `Canvas`, linear/radial/sweep/mesh brushes, 2D `Chart` (bar/line/area/point/sector/donut) | Implemented |
| System Views & Sheets | `WebView`, Media3 `ExoPlayer` + PiP, Share/QuickLook/SAF/PhotoPicker/Camera, Chrome Custom Tabs, Contacts/Calendar/Mail/SMS, `PrintManager`, `PdfRenderer`, Compose Ink Canvas | Implemented |
| System Experiences | `NotificationManagerCompat` + Android 16 Live Updates, `ShortcutManagerCompat` quick actions, Glance SharedPreferences store | Implemented |
| iOS-Exclusive Surfaces | `Chart3D`, `ImagePlayground`, `RealityView`, `StoreKit`, `PassKit`, `VisionKit`, `LivePhoto`, `MenuBar` | Graceful fallback + typed `onUnavailable` + `BloomNativeViewRegistry` overrideable |

## Design notes

- Compact tab bar: a flat capsule after Samsung One UI (no blur or shadow;
  icon over label; a selected pill with filled icon), with the Material 3
  Expressive `HorizontalFloatingToolbar` available as `floatingToolbar`. Platform
  backdrop blur (`RenderNode.setBackdropRenderEffect`) is only in API 37.2, so
  no Android surface fakes a frosted backdrop.
- Icons: SF Symbol names resolve to Material Symbols Rounded vector drawables
  (`res/drawable/bloom_sym_*`), as Android recommends in place of
  `material-icons-extended`.

## Verification Status

- Kotlin unit tests (`BloomNativeTreeTest.kt`): `BloomTreeStore` full-tree + `patchTree` O(changed) identity preservation, removal, `BloomIconMapper`, `BloomImageLoader.computeSampleSize`.
- Native feel & runtime polish: single-pass `BloomNativeTreeDiffer`, GPU-only `bloomPressScale`, hardware-mapped `BloomHaptics`, `PredictiveBackHandler` with directional push/pop parallax, byte-budgeted downsampled `BloomImageLoader`, and `baseline-prof.txt` ART Baseline Profile.
- Gradle debug APK build + `:bloom_native_ui:testDebugUnitTest` against `compileSdk = 37` with `androidx.compose.material3:material3:1.5.0`.
- Live `Pixel_10_API_35` (`emulator-5554`) verification of `example/lib/android_expressive_catalog.dart`: verified `HorizontalFloatingToolbar` navigation, `ContainedLoadingIndicator`, `LinearWavyProgressIndicator`, `FilledTonalToggleButton`, `ListItemDefaults.segmentedShapes`, `ButtonGroupDefaults.ConnectedSpaceBetween`, `ModalBottomSheet`, and native Compose Charts + Activity Rings with `0` runtime exceptions in `logcat`.
- Halo sample app on a Pixel 9 emulator (API 36): Today, Journey, Rituals and
  Search tabs, the capsule bar, search typing and back, quick moments, the
  breathing sheet's clear-glass orb, and series chart colors, with 0 runtime
  exceptions after the fixes above.
- Physical device / emulator interactive visual audit remains recommended for TalkBack, foldables, and Android 16 Live Updates UI.
