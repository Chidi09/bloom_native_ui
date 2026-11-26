# Android Jetpack Glance & Live Updates Setup

`bloom_native_ui` writes widget snapshots and control state into the host
application's `bloom_native_ui_widgets` `SharedPreferences`, and maps Live
Activities to Android 16 promoted ongoing Live Update notifications on the
`dev.bloom.native_ui/system` channel.

## Host App Integration

1. Add Jetpack Glance to your app module's `build.gradle.kts`:
   ```kotlin
   implementation("androidx.glance:glance-appwidget:1.1.1")
   implementation("androidx.glance:glance-material3:1.1.1")
   ```
2. Copy `BloomGlanceWidget.kt` into your app's Kotlin source set and bind your
   `GlanceAppWidget` UI to `BloomGlanceSnapshotStore.readSnapshot(context, kind)`.
3. For Android 16 (API 36+) Live Updates, declare `POST_PROMOTED_NOTIFICATIONS`
   and `POST_NOTIFICATIONS` in your app's `AndroidManifest.xml` as needed.
