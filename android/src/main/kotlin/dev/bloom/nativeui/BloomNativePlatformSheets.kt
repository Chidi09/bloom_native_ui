package dev.bloom.nativeui

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.print.PrintManager
import android.webkit.WebView
import androidx.browser.customtabs.CustomTabsIntent
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ElevatedCard
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat

@Composable
internal fun bloomPlatformSheetView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier = Modifier,
): Unit? = when (node.type) {
    "platform.safariSheet" -> BloomCustomTabSheet(node, store, modifier)
    "platform.contactPicker" -> BloomPlatformIntentSheet(node, store, modifier, Intent(Intent.ACTION_PICK, android.provider.ContactsContract.Contacts.CONTENT_URI))
    "platform.eventEditor", "platform.eventViewer" -> BloomPlatformIntentSheet(node, store, modifier, Intent(Intent.ACTION_INSERT).setType("vnd.android.cursor.item/event"))
    "platform.mailComposer" -> {
        val recipients = node.stringList("recipients").joinToString(",")
        val intent = Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:$recipients")).apply {
            putExtra(Intent.EXTRA_SUBJECT, node.string("subject"))
            putExtra(Intent.EXTRA_TEXT, node.string("body"))
        }
        BloomPlatformIntentSheet(node, store, modifier, intent)
    }
    "platform.messageComposer" -> {
        val recipients = node.stringList("recipients").joinToString(";")
        val intent = Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:$recipients")).apply {
            putExtra("sms_body", node.string("body"))
        }
        BloomPlatformIntentSheet(node, store, modifier, intent)
    }
    "systemTools.print" -> {
        val context = LocalContext.current
        Button(
            onClick = {
                val pm = context.getSystemService(PrintManager::class.java)
                val web = WebView(context)
                web.loadDataWithBaseURL(null, node.string("html", "<p>${node.string("title", "Document")}</p>"), "text/html", "UTF-8", null)
                pm?.print(node.string("jobName", "Bloom Document"), web.createPrintDocumentAdapter("BloomDocument"), null)
                store.emitTreeEvent(node.id, "press", null)
            },
            modifier = modifier,
        ) {
            Text(node.string("label", "Print"))
        }
    }
    "activityRings" -> BloomAndroidActivityRings(node, modifier)
    "nativeStatusBar" -> BloomAndroidSystemUiNode(node, store, modifier)
    "nativeMenuBar", "menuBarMenu", "menuBarCommand" -> Unit
    "authentication.local", "authentication.passkey", "authentication.webSession",
    "vision.dataScanner", "vision.imageAnalysis",
    "signInWithApple", "store", "storeProduct", "subscriptionStore",
    "requestReview", "applePayButton", "applePayAuthorization",
    "systemTools.addWalletPass", "systemTools.mediaPicker", "systemTools.broadcastPicker" -> {
        BloomPlatformUnavailableNode(node, store, modifier)
    }
    else -> null
}

@Composable
private fun BloomCustomTabSheet(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    val context = LocalContext.current
    val presented = node.bool("presented")
    LaunchedEffect(presented) {
        if (presented) {
            val url = node.string("url")
            runCatching {
                val intent = CustomTabsIntent.Builder().build()
                intent.intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                intent.launchUrl(context, Uri.parse(url))
                store.emitTreeEvent(node.id, "initialLoad", true)
            }.onFailure { err ->
                store.emitTreeEvent(node.id, "error", mapOf("code" to "browser_failed", "message" to (err.message ?: "Unable to open URL")))
            }
            store.emitTreeEvent(node.id, "dismiss", null)
        }
    }
    BloomTreeSlot(node, "content", store, modifier)
}

@Composable
private fun BloomPlatformIntentSheet(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
    intent: Intent,
) {
    val context = LocalContext.current
    val presented = node.bool("presented")
    LaunchedEffect(presented) {
        if (presented) {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            runCatching {
                if (intent.resolveActivity(context.packageManager) != null) {
                    context.startActivity(intent)
                    store.emitTreeEvent(node.id, "complete", true)
                } else {
                    store.emitTreeEvent(node.id, "unavailable", mapOf("feature" to node.type, "minimumOSVersion" to "Android", "currentOSVersion" to Build.VERSION.RELEASE, "message" to "No matching Android app installed."))
                }
            }
            store.emitTreeEvent(node.id, "dismiss", null)
        }
    }
    BloomTreeSlot(node, "content", store, modifier)
}

@Composable
private fun BloomAndroidActivityRings(node: BloomTreeNode, modifier: Modifier) {
    val moveGoal = node.double("moveGoal", 1.0).coerceAtLeast(0.001)
    val exerciseGoal = node.double("exerciseGoal", 1.0).coerceAtLeast(0.001)
    val standGoal = node.double("standGoal", 1.0).coerceAtLeast(0.001)
    val move = (node.double("move", 0.0) / moveGoal).toFloat().coerceIn(0f, 1.5f)
    val exercise = (node.double("exercise", 0.0) / exerciseGoal).toFloat().coerceIn(0f, 1.5f)
    val stand = (node.double("stand", 0.0) / standGoal).toFloat().coerceIn(0f, 1.5f)
    val size = node.double("size", 120.0).dp
    Canvas(modifier = modifier.size(size)) {
        val stroke = size.toPx() * 0.11f
        val gap = stroke * 1.25f
        val rings = listOf(
            Color(0xFFFA114F) to move,
            Color(0xFF92E82A) to exercise,
            Color(0xFF00D7FF) to stand,
        )
        rings.forEachIndexed { idx, (color, progress) ->
            val inset = idx * gap + stroke / 2f
            val arcSize = androidx.compose.ui.geometry.Size(this.size.width - inset * 2, this.size.height - inset * 2)
            val topLeft = androidx.compose.ui.geometry.Offset(inset, inset)
            drawArc(color.copy(alpha = 0.22f), 0f, 360f, false, topLeft, arcSize, style = Stroke(stroke))
            drawArc(color, -90f, 360f * progress.coerceAtMost(1f), false, topLeft, arcSize, style = Stroke(stroke, cap = StrokeCap.Round))
        }
    }
}

@Composable
private fun BloomAndroidSystemUiNode(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    val visible = node.props["visible"] as? Boolean
    val homeHidden = node.props["homeIndicatorAutoHidden"] as? Boolean
    DisposableEffect(node.id, visible, homeHidden) {
        store.emitSystemUi(node.id, active = true, visible = visible, homeIndicatorAutoHidden = homeHidden)
        val activity = BloomNativeUiPlugin.currentActivity
        if (activity != null) {
            val controller = WindowCompat.getInsetsController(activity.window, activity.window.decorView)
            controller.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            if (visible == false) controller.hide(WindowInsetsCompat.Type.statusBars())
            else if (visible == true) controller.show(WindowInsetsCompat.Type.statusBars())
        }
        onDispose {
            store.emitSystemUi(node.id, active = false)
        }
    }
    BloomTreeSlot(node, "content", store, modifier)
}

@Composable
private fun BloomPlatformUnavailableNode(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    LaunchedEffect(node.id, node.type) {
        if (node.bool("hasUnavailableHandler")) {
            store.emitTreeEvent(
                node.id,
                "unavailable",
                mapOf(
                    "feature" to node.type,
                    "minimumOSVersion" to "iOS",
                    "currentOSVersion" to "Android ${Build.VERSION.RELEASE}",
                    "message" to "${node.type} is an iOS-specific surface unless overridden in BloomNativeViewRegistry.",
                ),
            )
        }
    }
    if (node.slotIds.containsKey("content")) {
        BloomTreeSlot(node, "content", store, modifier)
    } else {
        ElevatedCard(
            shape = RoundedCornerShape(14.dp),
            colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainerLow),
            modifier = modifier.fillMaxWidth(),
        ) {
            Box(modifier = Modifier.padding(12.dp), contentAlignment = Alignment.CenterStart) {
                Text(node.type, style = MaterialTheme.typography.labelMedium)
            }
        }
    }
}
