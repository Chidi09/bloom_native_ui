# Android native UI coverage ledger

Target: Android 16 (API 36), Jetpack Compose BOM `2025.12.01`, Material 3 `1.4.0`,
Material 3 Adaptive `1.2.0`, Media3 `1.8.0`, Browser `1.9.0`.

## Core & Material 3 Expressive Coverage

| Category | Android Implementation | Status |
| --- | --- | --- |
| Tree Host & Diffing | `ComposeHostedView`, `BloomTreeStore`, `patchTree` + `updateProps` | Implemented; Kotlin unit tested |
| Layout & Containers | `Column`, `Row`, `Box`, `LazyColumn`/`LazyRow`, `LazyVerticalGrid`, `SubcomposeLayout` (`ViewThatFits`), M3 Expressive grouped `Section` cards | Implemented |
| Controls | M3 `Button`/`FilledTonalButton`/`ElevatedButton`/`OutlinedButton`, `Switch` & toggle button, `Slider`, `Stepper`, `OutlinedTextField`, `Picker`, `DatePicker`/`DateRangePicker`, `LoadingIndicator`/`LinearWavyProgressIndicator`, `DropdownMenu` | Implemented |
| Navigation & Adaptive | `Scaffold` + `LargeTopAppBar`, `DockedSearchBar`, `NavigationSuiteScaffold` (Bottom Bar / Rail / Drawer), `BackHandler` Predictive Back, `ListDetail` split view, `ModalBottomSheet`, `AlertDialog` | Implemented |
| Rich Text & Editor | `AnnotatedString` spans/links/markdown, `BasicTextField` rich-text editor with formatting bar | Implemented |
| Canvas, Graphics & Charts | Compose `Canvas`, linear/radial/sweep/mesh brushes, 2D `Chart` (bar/line/area/point/sector/donut) | Implemented |
| System Views & Sheets | `WebView`, Media3 `ExoPlayer` + PiP, Share/QuickLook/SAF/PhotoPicker/Camera, Chrome Custom Tabs, Contacts/Calendar/Mail/SMS, `PrintManager`, `PdfRenderer`, Compose Ink Canvas | Implemented |
| System Experiences | `NotificationManagerCompat` + Android 16 Live Updates, `ShortcutManagerCompat` quick actions, Glance SharedPreferences store | Implemented |
| iOS-Exclusive Surfaces | `Chart3D`, `ImagePlayground`, `RealityView`, `StoreKit`, `PassKit`, `VisionKit`, `LivePhoto`, `MenuBar` | Graceful fallback + typed `onUnavailable` + `BloomNativeViewRegistry` overrideable |

## Verification Status

- Kotlin unit tests (`BloomNativeTreeTest.kt`): `BloomTreeStore` full-tree + `patchTree` O(changed) identity preservation, removal, `BloomIconMapper`, `BloomImageLoader.computeSampleSize`.
- Native feel & runtime polish: single-pass `BloomNativeTreeDiffer`, GPU-only `bloomPressScale`, hardware-mapped `BloomHaptics`, `PredictiveBackHandler` with directional push/pop parallax, byte-budgeted downsampled `BloomImageLoader`, and `baseline-prof.txt` ART Baseline Profile.
- Gradle debug APK build + `:bloom_native_ui:testDebugUnitTest` against `compileSdk = 36` (`0` Kotlin compiler warnings).
- Physical device / emulator interactive visual audit remains recommended for TalkBack, foldables, and Android 16 Live Updates UI.
