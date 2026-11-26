package dev.bloom.nativeui

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

internal class BloomNativeSystemExperiencesBridge(
    private val context: Context,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "dev.bloom.native_ui/system")
    private val prefs = context.getSharedPreferences("bloom_native_ui_widgets", Context.MODE_PRIVATE)
    private val liveActivities = HashMap<String, Int>()
    private var nextNotificationId = 4100

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val args = call.arguments.asStringKeyMap()
        when (call.method) {
            "requestNotificationAuthorization" -> {
                val enabled = NotificationManagerCompat.from(context).areNotificationsEnabled()
                result.success(enabled)
            }
            "scheduleNotification" -> {
                ensureChannel()
                val title = args["title"] as? String ?: "Notification"
                val body = args["body"] as? String ?: ""
                val id = (args["identifier"] as? String)?.hashCode() ?: nextNotificationId++
                val notif = NotificationCompat.Builder(context, CHANNEL_ID)
                    .setSmallIcon(android.R.drawable.ic_dialog_info)
                    .setContentTitle(title)
                    .setContentText(body)
                    .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                    .build()
                runCatching {
                    NotificationManagerCompat.from(context).notify(id, notif)
                }
                result.success(null)
            }
            "startActivity", "updateActivity" -> {
                ensureChannel()
                val identifier = args["identifier"] as? String ?: "default"
                val snapshot = args["snapshot"].asStringKeyMap()
                val title = snapshot["title"] as? String ?: identifier
                val detail = snapshot["detail"] as? String ?: ""
                val progress = ((snapshot["progress"] as? Number)?.toDouble() ?: 0.0)
                    .coerceIn(0.0, 1.0)
                val notifId = liveActivities.getOrPut(identifier) { nextNotificationId++ }
                val builder = NotificationCompat.Builder(context, CHANNEL_ID)
                    .setSmallIcon(android.R.drawable.ic_dialog_info)
                    .setContentTitle(title)
                    .setContentText(detail)
                    .setOngoing(true)
                    .setOnlyAlertOnce(true)
                    .setProgress(100, (progress * 100).toInt(), false)
                if (Build.VERSION.SDK_INT >= 36) {
                    builder.extras.putBoolean("android.requestPromotedOngoing", true)
                }
                runCatching {
                    NotificationManagerCompat.from(context).notify(notifId, builder.build())
                }
                result.success(identifier)
            }
            "endActivity" -> {
                val identifier = args["identifier"] as? String ?: "default"
                val notifId = liveActivities.remove(identifier)
                if (notifId != null) {
                    NotificationManagerCompat.from(context).cancel(notifId)
                }
                result.success(null)
            }
            "updateWidgetContent" -> {
                val kind = args["kind"] as? String ?: "default"
                val payload = args["content"]?.toString() ?: ""
                prefs.edit().putString("widget_$kind", payload).apply()
                result.success(null)
            }
            "readControlValue" -> {
                val key = args["key"] as? String ?: ""
                result.success(prefs.getBoolean("control_$key", false))
            }
            "updateControlValue" -> {
                val key = args["key"] as? String ?: ""
                val value = args["value"] as? Boolean ?: false
                prefs.edit().putBoolean("control_$key", value).apply()
                result.success(null)
            }
            else -> result.success(null)
        }
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = context.getSystemService(NotificationManager::class.java) ?: return
            if (nm.getNotificationChannel(CHANNEL_ID) == null) {
                nm.createNotificationChannel(
                    NotificationChannel(
                        CHANNEL_ID,
                        "Bloom Live Updates",
                        NotificationManager.IMPORTANCE_DEFAULT,
                    ),
                )
            }
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
    }

    private companion object {
        const val CHANNEL_ID = "bloom_native_ui_updates"
    }
}
