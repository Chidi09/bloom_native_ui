# Native Android views from Dart

`BloomNativeView` hosts a real Jetpack Compose + Material 3 Expressive hierarchy
on Android (API 24+, targeting Android 16 / API 36), sharing the exact same
`BloomNativeNode` Dart API as iOS.

## Architecture & Performance

- **Incremental tree diffing (`patchTree`)**: `BloomNativeTreeDiff` computes
  per-node structural deltas on Dart rebuilds and transmits only changed nodes
  and revision acknowledgements across the platform channel.
- **Fine-grained Compose reactivity (`BloomTreeStore`)**: Each node is stored in
  its own `MutableState<BloomTreeNode>` inside `Snapshot.withMutableSnapshot`,
  keeping recomposition `O(changed nodes)` instead of invalidating the full
  screen.
- **Zero-latency optimistic state**: Controls (`Switch`, `Slider`, `TextField`,
  `Picker`, `Tabs`) update local Compose state immediately and reconcile with
  Dart using monotonically increasing revision acknowledgements.
- **Material 3 Expressive & Adaptive**: Root hosts wrap content in
  `MaterialExpressiveTheme` with `MotionScheme.expressive()`, Android 12+
  dynamic color, `NavigationSuiteScaffold` for adaptive phone/tablet/foldable
  tabs, Predictive Back (`BackHandler`), and RTL/locale forwarding.

## System Integrations

- **Web & Media**: `android.webkit.WebView`, Media3 `ExoPlayer` + Picture-in-Picture.
- **Files & Sheets**: Storage Access Framework document picker/exporter,
  Android Photo Picker / MediaStore, Chrome Custom Tabs (`BloomNativeSafariSheet`),
  Contacts/Calendar/Mail/SMS intents, and `PrintManager`.
- **Documents**: Built-in `android.graphics.pdf.PdfRenderer` paged viewer and
  low-latency Compose stylus/finger ink canvas.
- **Android 16 Live Updates & Glance**: `BloomNativeSystemExperiences` maps
  Live Activities to ongoing progress notifications (`setRequestPromotedOngoing`
  on API 36+) and writes widget snapshots for Jetpack Glance (`android/Extensions/templates/`).

## Build Speed & Runtime Performance

- **No `material-icons-extended`**: Uses `material-icons-core` only (~35 MB smaller dependency graph, 30–50% faster Android debug builds).
- **Single-ABI debug builds**: Pass `--target-platform=android-arm64` during local development (`flutter build apk --debug --target-platform=android-arm64`).
- **R8 & ProGuard**: Ships `android/consumer-rules.pro` so release builds can shrink aggressively without breaking plugin or registry reflection.
- **Unused resources**: the plugin ships 272 small vector symbols (`bloom_sym_*`). Release builds with `isMinifyEnabled = true` and `isShrinkResources = true` drop the ones your app never references; resource shrinking requires minification.
- **Gradle caching**: `org.gradle.caching=true` and `org.gradle.parallel=true` in the app's `gradle.properties` reuse task outputs across builds.
- **Lazy video engine**: the Media3 disk cache opens when the first video starts loading, on the player's loader thread, not at app start.
- **Background and memory**: hosted Compose views follow the activity lifecycle, so animations pause while the app is in the background, and the decoded image cache shrinks when Android reports the UI hidden or the app backgrounded.
- **Tab state**: each tab's saved state (scroll positions, lazy list positions) is kept when you switch tabs and restored when you come back.
- **GPU-phase transforms**: Opacity and animations use `Modifier.graphicsLayer` to avoid unnecessary layout/recomposition passes.

## Custom Compose Views

Register app-specific `@Composable` builders via `BloomNativeViewRegistry`:

```kotlin
BloomNativeViewRegistry.register("app.nativeBanner") { ctx ->
    Text(ctx.props["title"] as? String ?: "Hello")
}
```
