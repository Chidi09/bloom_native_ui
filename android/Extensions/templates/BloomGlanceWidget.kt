package dev.bloom.nativeui.templates

import android.content.Context
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.dp

/**
 * Reference Jetpack Glance AppWidget template consuming snapshots written by
 * `BloomNativeSystemExperiences` (`bloom_native_ui_widgets` SharedPreferences).
 *
 * Add `androidx.glance:glance-appwidget` and `androidx.glance:glance-material3`
 * to your host app's `app/build.gradle.kts` and register this receiver in
 * `AndroidManifest.xml`.
 */
object BloomGlanceSnapshotStore {
    fun readSnapshot(context: Context, kind: String = "default"): String {
        val prefs = context.getSharedPreferences("bloom_native_ui_widgets", Context.MODE_PRIVATE)
        return prefs.getString("widget_$kind", "") ?: ""
    }

    fun readControlEnabled(context: Context, key: String): Boolean {
        val prefs = context.getSharedPreferences("bloom_native_ui_widgets", Context.MODE_PRIVATE)
        return prefs.getBoolean("control_$key", false)
    }
}
