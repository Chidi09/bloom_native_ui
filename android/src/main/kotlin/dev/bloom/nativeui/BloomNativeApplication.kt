package dev.bloom.nativeui

import android.content.Context
import android.content.Intent
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.view.WindowCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

internal class BloomNativeApplicationBridge(
    private val context: Context,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "dev.bloom.native_ui/application")

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val args = call.arguments.asStringKeyMap()
        when (call.method) {
            "setQuickActions" -> {
                val raw = args["actions"] as? List<*> ?: emptyList<Any?>()
                val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
                    ?: Intent(Intent.ACTION_MAIN)
                val shortcuts = raw.mapNotNull { item ->
                    val map = item.asStringKeyMapOrNull() ?: return@mapNotNull null
                    val id = map["type"] as? String ?: return@mapNotNull null
                    val title = map["title"] as? String ?: id
                    ShortcutInfoCompat.Builder(context, id)
                        .setShortLabel(title)
                        .setLongLabel(map["subtitle"] as? String ?: title)
                        .setIntent(
                            Intent(launchIntent).apply {
                                action = Intent.ACTION_VIEW
                                putExtra("bloom_quick_action", id)
                            },
                        )
                        .build()
                }
                runCatching {
                    ShortcutManagerCompat.setDynamicShortcuts(context, shortcuts)
                }
                result.success(null)
            }
            "clearQuickActions" -> {
                runCatching { ShortcutManagerCompat.removeAllDynamicShortcuts(context) }
                result.success(null)
            }
            "setStatusBarStyle" -> {
                val style = args["style"] as? String
                val activity = BloomNativeUiPlugin.currentActivity
                if (activity != null) {
                    val controller = WindowCompat.getInsetsController(activity.window, activity.window.decorView)
                    controller.isAppearanceLightStatusBars = style == "darkContent"
                }
                result.success(null)
            }
            "configureTips" -> result.success(null)
            else -> result.notImplemented()
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
    }
}
