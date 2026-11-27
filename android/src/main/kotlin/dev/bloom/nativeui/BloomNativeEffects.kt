package dev.bloom.nativeui

import android.content.ClipData
import android.content.ClipDescription
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.draganddrop.dragAndDropSource
import androidx.compose.foundation.draganddrop.dragAndDropTarget
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.ExperimentalMaterial3ExpressiveApi
import androidx.compose.material3.MaterialShapes
import androidx.compose.material3.ripple
import androidx.compose.material3.toShape
import androidx.compose.ui.platform.LocalView
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.Surface
import androidx.compose.material3.TextButton
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draganddrop.DragAndDropEvent
import androidx.compose.ui.draganddrop.DragAndDropTarget
import androidx.compose.ui.draganddrop.DragAndDropTransferData
import androidx.compose.ui.draganddrop.mimeTypes
import androidx.compose.ui.draganddrop.toAndroidDragEvent
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner

@Composable
internal fun bloomEffectView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier = Modifier,
): Unit? = when (node.type) {
    "effect.backgroundExtension", "effect.scrollEdge", "effect.transitionSource",
    "effect.zoomTransition", "effect.locale", "effect.direction" -> {
        BloomTreeSlot(node, "content", store, modifier)
    }
    "effect.safeArea" -> {
        val m = if (node.bool("ignore", true)) modifier else modifier.windowInsetsPadding(WindowInsets.safeDrawing)
        BloomTreeSlot(node, "content", store, m)
    }
    "effect.safeAreaBar" -> {
        val isHorizontal = node.string("axis") == "horizontal"
        if (isHorizontal) {
            Row(modifier = modifier, verticalAlignment = Alignment.CenterVertically) {
                if (node.string("edge") == "leading") {
                    BloomTreeSlot(node, "bar", store)
                    BloomTreeSlot(node, "content", store, Modifier.weight(1f))
                } else {
                    BloomTreeSlot(node, "content", store, Modifier.weight(1f))
                    BloomTreeSlot(node, "bar", store)
                }
            }
        } else {
            Column(modifier = modifier) {
                if (node.string("edge") == "bottom") {
                    BloomTreeSlot(node, "content", store, Modifier.weight(1f))
                    BloomTreeSlot(node, "bar", store)
                } else {
                    BloomTreeSlot(node, "bar", store)
                    BloomTreeSlot(node, "content", store, Modifier.weight(1f))
                }
            }
        }
    }
    "effect.colorScheme" -> {
        val dark = when (node.string("value")) {
            "dark" -> true
            "light" -> false
            else -> isSystemInDarkTheme()
        }
        val scheme = if (dark) {
            darkColorScheme()
        } else {
            lightColorScheme(
                background = Color(0xFFFFFFFF),
                surface = Color(0xFFFFFFFF),
                surfaceContainerLowest = Color(0xFFFFFFFF),
                surfaceContainerLow = Color(0xFFF6F8FC),
                surfaceContainer = Color(0xFFEDF2FA),
            )
        }
        MaterialTheme(colorScheme = scheme) {
            Surface(color = MaterialTheme.colorScheme.background, modifier = modifier) {
                BloomTreeSlot(node, "content", store)
            }
        }
    }
    "effect.clip" -> {
        val radius = node.double("cornerRadius", 16.0).coerceAtLeast(0.0).dp
        BloomTreeSlot(node, "content", store, modifier.clip(RoundedCornerShape(radius)))
    }
    "effect.clipShape" -> BloomClipShapeEffect(node, store, modifier)
    "effect.tap" -> BloomTapEffect(node, store, modifier)
    "effect.drag" -> BloomDragSourceEffect(node, store, modifier)
    "effect.drop" -> BloomDropTargetEffect(node, store, modifier)
    "effect.windowActivity" -> BloomWindowActivityEffect(node, store, modifier)
    "tipView", "popoverTip" -> BloomTipView(node, store, modifier)
    "translationPresentation" -> BloomTranslationView(node, store, modifier)
    else -> null
}

@Composable
internal fun bloomGlassView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier = Modifier,
): Unit? = when (node.type) {
    "glass" -> {
        val material = node.string("material", "regular")
        if (material == "identity") {
            BloomTreeSlot(node, "content", store, modifier)
        } else {
            val shape = when (node.string("shape")) {
                "circle" -> CircleShape
                "capsule" -> RoundedCornerShape(50)
                else -> RoundedCornerShape(node.double("cornerRadius", 24.0).coerceAtLeast(0.0).dp)
            }
            val tint = node.color("tint")
            Box(
                modifier = modifier
                    .clip(shape)
                    .bloomGlass(node.double("cornerRadius", 24.0).dp, tint)
                    .padding(2.dp),
            ) {
                BloomTreeSlot(node, "content", store)
            }
        }
    }
    "glassGroup" -> {
        val spacing = node.double("layoutSpacing", 12.0).dp
        if (node.string("axis") == "vertical") {
            Column(modifier = modifier, verticalArrangement = Arrangement.spacedBy(spacing)) {
                for (cid in node.childIds) BloomTreeNodeById(id = cid, store = store)
            }
        } else {
            Row(modifier = modifier, horizontalArrangement = Arrangement.spacedBy(spacing)) {
                for (cid in node.childIds) BloomTreeNodeById(id = cid, store = store)
            }
        }
    }
    else -> null
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun BloomDragSourceEffect(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val kind = node.string("kind", "text")
    val value = node.string("value")
    val dragMod = modifier.dragAndDropSource(
        transferData = {
            val clip = if (kind == "url") {
                ClipData.newRawUri("url", Uri.parse(value))
            } else {
                ClipData.newPlainText("text", value)
            }
            DragAndDropTransferData(clipData = clip, flags = android.view.View.DRAG_FLAG_GLOBAL)
        },
    )
    BloomTreeSlot(node, "content", store, dragMod)
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun BloomDropTargetEffect(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val enabled = node.bool("enabled", true)
    val kind = node.string("kind", "text")
    val target = remember(node.id, enabled, kind) {
        object : DragAndDropTarget {
            override fun onEntered(event: DragAndDropEvent) {
                if (enabled) store.emitTreeEvent(node.id, "targeted", true)
            }

            override fun onExited(event: DragAndDropEvent) {
                if (enabled) store.emitTreeEvent(node.id, "targeted", false)
            }

            override fun onEnded(event: DragAndDropEvent) {
                if (enabled) store.emitTreeEvent(node.id, "targeted", false)
            }

            override fun onDrop(event: DragAndDropEvent): Boolean {
                if (!enabled) return false
                val dragEvent = event.toAndroidDragEvent()
                val clip = dragEvent.clipData ?: return false
                val items = ArrayList<String>(clip.itemCount)
                for (i in 0 until clip.itemCount) {
                    val item = clip.getItemAt(i)
                    val value = if (kind == "url") item.uri?.toString() else item.text?.toString()
                    if (!value.isNullOrEmpty()) items.add(value)
                }
                if (items.isEmpty()) return false
                store.emitTreeEvent(
                    node.id,
                    "drop",
                    mapOf("items" to items, "x" to dragEvent.x.toDouble(), "y" to dragEvent.y.toDouble()),
                )
                return true
            }
        }
    }
    val dropMod = if (enabled) {
        modifier.dragAndDropTarget(
            shouldStartDragAndDrop = { event ->
                event.mimeTypes().any {
                    it == ClipDescription.MIMETYPE_TEXT_PLAIN || it == ClipDescription.MIMETYPE_TEXT_URILIST
                }
            },
            target = target,
        )
    } else {
        modifier
    }
    BloomTreeSlot(node, "content", store, dropMod)
}

@Composable
private fun BloomWindowActivityEffect(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val lifecycleOwner = LocalLifecycleOwner.current
    DisposableEffect(lifecycleOwner, node.id) {
        val observer = LifecycleEventObserver { _, event ->
            when (event) {
                Lifecycle.Event.ON_RESUME -> store.emitTreeEvent(node.id, "active", true)
                Lifecycle.Event.ON_PAUSE -> store.emitTreeEvent(node.id, "active", false)
                else -> {}
            }
        }
        lifecycleOwner.lifecycle.addObserver(observer)
        store.emitTreeEvent(
            node.id,
            "active",
            lifecycleOwner.lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED),
        )
        onDispose { lifecycleOwner.lifecycle.removeObserver(observer) }
    }
    BloomTreeSlot(node, "content", store, modifier)
}

@Composable
private fun BloomTipView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val isPopover = node.type == "popoverTip"
    var dismissed by remember { mutableStateOf(false) }
    val title = node.string("title")
    val message = node.nullableString("message")
    val actions = node.mapList("actions")

    Column(modifier = modifier) {
        if (isPopover) {
            BloomTreeSlot(node, "content", store)
        }
        AnimatedVisibility(visible = !dismissed) {
            Card(
                colors = CardDefaults.cardColors(
                    containerColor = MaterialTheme.colorScheme.secondaryContainer,
                ),
                shape = RoundedCornerShape(16.dp),
                modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp),
            ) {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween,
                    ) {
                        Text(title, style = MaterialTheme.typography.titleSmall)
                        IconButton(
                            onClick = {
                                dismissed = true
                                store.emitTreeEvent(node.id, "dismiss", null)
                            },
                        ) {
                            Icon(Icons.Rounded.Close, contentDescription = "Dismiss")
                        }
                    }
                    if (!message.isNullOrEmpty()) {
                        Text(message, style = MaterialTheme.typography.bodySmall)
                    }
                    if (actions.isNotEmpty()) {
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            for (action in actions) {
                                val aid = action["id"] as? String ?: continue
                                val label = action["title"] as? String ?: continue
                                TextButton(onClick = { store.emitTreeEvent(node.id, "action", aid) }) {
                                    Text(label)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun BloomTranslationView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val context = LocalContext.current
    val presented = node.bool("presented")
    androidx.compose.runtime.LaunchedEffect(presented) {
        if (presented) {
            val intent = Intent(Intent.ACTION_TRANSLATE).apply {
                putExtra(Intent.EXTRA_TEXT, node.string("text"))
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            val started = runCatching {
                if (intent.resolveActivity(context.packageManager) != null) {
                    context.startActivity(intent)
                    true
                } else {
                    false
                }
            }.getOrDefault(false)
            if (!started) {
                store.emitTreeEvent(
                    node.id,
                    "unavailable",
                    mapOf(
                        "feature" to "Translation",
                        "minimumOSVersion" to "Android 14",
                        "currentOSVersion" to android.os.Build.VERSION.RELEASE,
                        "message" to "No system translation activity is installed on this device.",
                    ),
                )
            }
            store.emitTreeEvent(node.id, "dismiss", null)
        }
    }
    BloomTreeSlot(node, "content", store, modifier)
}

@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
private fun BloomClipShapeEffect(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val shape = when (node.string("shape", "roundedRectangle")) {
        "circle" -> CircleShape
        "pill" -> MaterialShapes.Pill.toShape()
        "oval" -> MaterialShapes.Oval.toShape()
        "arch" -> MaterialShapes.Arch.toShape()
        "clover4Leaf" -> MaterialShapes.Clover4Leaf.toShape()
        "clover8Leaf" -> MaterialShapes.Clover8Leaf.toShape()
        "cookie4Sided" -> MaterialShapes.Cookie4Sided.toShape()
        "cookie6Sided" -> MaterialShapes.Cookie6Sided.toShape()
        "cookie7Sided" -> MaterialShapes.Cookie7Sided.toShape()
        "cookie9Sided" -> MaterialShapes.Cookie9Sided.toShape()
        "cookie12Sided" -> MaterialShapes.Cookie12Sided.toShape()
        "softBurst" -> MaterialShapes.SoftBurst.toShape()
        "sunny" -> MaterialShapes.Sunny.toShape()
        "ghostish" -> MaterialShapes.Ghostish.toShape()
        "slanted" -> MaterialShapes.Slanted.toShape()
        else -> RoundedCornerShape(node.double("cornerRadius", 16.0).coerceAtLeast(0.0).dp)
    }
    BloomTreeSlot(node, "content", store, modifier.clip(shape))
}

@Composable
private fun BloomTapEffect(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val enabled = !LocalBloomDisabled.current
    val haptics = node.bool("haptics", true)
    val view = LocalView.current
    val interactionSource = remember(node.id) { MutableInteractionSource() }
    val tapMod = modifier
        .bloomPressScale(interactionSource = interactionSource, enabled = enabled)
        .clickable(
            enabled = enabled,
            interactionSource = interactionSource,
            indication = ripple(),
        ) {
            if (haptics) BloomHaptics.tap(view)
            store.emitTreeEvent(node.id, "tap", null)
        }
    BloomTreeSlot(node, "content", store, tapMod)
}

internal fun isReduceMotionEnabled(context: android.content.Context): Boolean {
    val scale = runCatching {
        Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f)
    }.getOrDefault(1f)
    return scale == 0f
}
