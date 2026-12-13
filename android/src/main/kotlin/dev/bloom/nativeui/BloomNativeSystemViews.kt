package dev.bloom.nativeui

import android.annotation.SuppressLint
import android.app.PictureInPictureParams
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.pdf.PdfRenderer
import android.net.Uri
import android.os.Build
import android.os.ParcelFileDescriptor
import android.util.Rational
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.Clear
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ElevatedCard
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.media3.common.MediaItem
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.ui.PlayerView
import java.io.File

@Composable
internal fun bloomSystemView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier = Modifier,
): Unit? = when (node.type) {
    "system.webView" -> BloomAndroidWebView(node, store, modifier)
    "system.video" -> BloomAndroidVideoView(node, store, modifier)
    "system.shareSheet" -> BloomAndroidShareSheet(node, store, modifier)
    "system.quickLook" -> BloomAndroidQuickLook(node, store, modifier)
    "system.documentPicker" -> BloomAndroidFileIntent(node, store, modifier, Intent.ACTION_OPEN_DOCUMENT)
    "system.documentExporter" -> BloomAndroidFileIntent(node, store, modifier, Intent.ACTION_CREATE_DOCUMENT)
    "system.photoPicker" -> BloomAndroidFileIntent(node, store, modifier, Intent.ACTION_GET_CONTENT, "image/*")
    "system.camera" -> BloomAndroidCameraView(node, store, modifier)
    "system.pdf" -> BloomAndroidPdfView(node, store, modifier)
    "system.pencilCanvas" -> BloomAndroidInkCanvas(node, store, modifier)
    "system.map", "system.lookAround", "system.documentScanner", "system.livePhoto",
    "system.imagePlayground", "system.realityView" -> BloomAndroidSpecializedFallback(node, store, modifier)
    else -> null
}

@SuppressLint("SetJavaScriptEnabled")
@Composable
private fun BloomAndroidWebView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val url = node.string("url")
    val findPresented = node.bool("findNavigatorPresented")
    var webViewRef by remember { mutableStateOf<WebView?>(null) }

    LaunchedEffect(findPresented) {
        if (!findPresented) webViewRef?.clearMatches()
    }

    AndroidView(
        modifier = modifier.fillMaxSize(),
        factory = { context ->
            WebView(context).apply {
                settings.javaScriptEnabled = true
                settings.domStorageEnabled = true
                settings.setSupportZoom(node.bool("magnificationGesturesEnabled", true))
                settings.builtInZoomControls = node.bool("magnificationGesturesEnabled", true)
                settings.displayZoomControls = false
                if (node.bool("contentBackgroundHidden")) {
                    setBackgroundColor(android.graphics.Color.TRANSPARENT)
                }
                webViewClient = object : WebViewClient() {
                    override fun onPageStarted(view: WebView?, url: String?, favicon: Bitmap?) {
                        store.emitTreeEvent(node.id, "loading", true)
                    }

                    override fun onPageFinished(view: WebView?, url: String?) {
                        store.emitTreeEvent(node.id, "loading", false)
                        if (url != null) store.emitTreeEvent(node.id, "navigation", url)
                        val title = view?.title
                        if (!title.isNullOrEmpty()) store.emitTreeEvent(node.id, "title", title)
                    }

                    override fun onReceivedError(
                        view: WebView?,
                        request: WebResourceRequest?,
                        error: WebResourceError?,
                    ) {
                        store.emitTreeEvent(node.id, "loading", false)
                        store.emitTreeEvent(
                            node.id,
                            "error",
                            mapOf(
                                "code" to "web_load_failed",
                                "message" to (error?.description?.toString() ?: "Failed to load page"),
                            ),
                        )
                    }
                }
                loadUrl(url)
                webViewRef = this
            }
        },
        update = { view ->
            if (view.url != url && url.startsWith("http")) {
                view.loadUrl(url)
            }
        },
    )
}

@androidx.annotation.OptIn(androidx.media3.common.util.UnstableApi::class)
@Composable
private fun BloomAndroidVideoView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val context = LocalContext.current
    val url = node.string("url")
    val loop = node.bool("loop")
    val autoplay = node.bool("autoplay")
    val showControls = node.bool("showControls", true)
    val player = remember(context) {
        BloomVideoEngine.acquirePlayer(context)
    }

    val tabActive = LocalBloomTabActive.current.value
    val currentTabActive by rememberUpdatedState(tabActive)
    LaunchedEffect(player, url, loop, autoplay) {
        player.setMediaItem(MediaItem.fromUri(url))
        player.repeatMode = if (loop) Player.REPEAT_MODE_ALL else Player.REPEAT_MODE_OFF
        player.playWhenReady = autoplay && currentTabActive
        player.prepare()
    }
    // A video in a hidden tab pauses, and resumes on return only if it was
    // playing when the tab was hidden.
    val resumeOnShow = remember { booleanArrayOf(false) }
    LaunchedEffect(player, tabActive) {
        if (!tabActive) {
            resumeOnShow[0] = player.playWhenReady
            player.playWhenReady = false
        } else if (resumeOnShow[0]) {
            resumeOnShow[0] = false
            player.playWhenReady = true
        }
    }

    DisposableEffect(player) {
        val listener = object : Player.Listener {
            override fun onIsPlayingChanged(isPlaying: Boolean) {
                store.emitTreeEvent(node.id, "playback", if (isPlaying) "playing" else "paused")
            }

            override fun onPlaybackStateChanged(playbackState: Int) {
                if (playbackState == Player.STATE_ENDED) {
                    store.emitTreeEvent(node.id, "playback", "ended")
                }
            }
        }
        player.addListener(listener)
        onDispose {
            player.removeListener(listener)
            BloomVideoEngine.releasePlayer(player)
        }
    }

    Box(modifier = modifier.fillMaxWidth()) {
        AndroidView(
            factory = { ctx ->
                PlayerView(ctx).apply {
                    this.player = player
                    useController = showControls
                    setKeepContentOnPlayerReset(true)
                }
            },
            update = { view ->
                if (view.player !== player) view.player = player
                view.useController = showControls
            },
            modifier = Modifier.fillMaxSize(),
        )
        if (node.bool("allowsPictureInPicture", true) && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            IconButton(
                onClick = {
                    val activity = BloomNativeUiPlugin.currentActivity
                    if (activity != null) {
                        val params = PictureInPictureParams.Builder()
                            .setAspectRatio(Rational(16, 9))
                            .build()
                        val ok = runCatching { activity.enterPictureInPictureMode(params) }.getOrDefault(false)
                        store.emitTreeEvent(node.id, "pictureInPicture", if (ok) "didStart" else "failed")
                    }
                },
                modifier = Modifier.align(Alignment.TopEnd).padding(8.dp),
            ) {
                Icon(Icons.Rounded.PlayArrow, contentDescription = "Picture in Picture", tint = Color.White)
            }
        }
    }
}

@Composable
private fun BloomAndroidShareSheet(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    val context = LocalContext.current
    val presented = node.bool("presented")
    LaunchedEffect(presented) {
        if (presented) {
            val items = node.props["items"] as? List<*> ?: emptyList<Any?>()
            val text = items.mapNotNull {
                when (it) {
                    is String -> it
                    is Map<*, *> -> (it["text"] as? String) ?: (it["url"] as? String)
                    else -> null
                }
            }.joinToString("\n")
            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                type = "text/plain"
                putExtra(Intent.EXTRA_TEXT, text)
            }
            runCatching {
                context.startActivity(
                    Intent.createChooser(shareIntent, "Share").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                )
                store.emitTreeEvent(node.id, "complete", true)
            }.onFailure {
                store.emitTreeEvent(node.id, "complete", false)
            }
            store.emitTreeEvent(node.id, "dismiss", null)
        }
    }
    BloomTreeSlot(node, "content", store, modifier)
}

@Composable
private fun BloomAndroidQuickLook(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    val context = LocalContext.current
    val presented = node.bool("presented")
    LaunchedEffect(presented) {
        if (presented) {
            val rawUrl = node.string("url")
            runCatching {
                val intent = Intent(Intent.ACTION_VIEW)
                    .setData(Uri.parse(rawUrl))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION)
                context.startActivity(Intent.createChooser(intent, "Open").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            }.onFailure { err ->
                store.emitTreeEvent(node.id, "error", mapOf("code" to "quicklook_failed", "message" to (err.message ?: "Unable to preview file")))
            }
            store.emitTreeEvent(node.id, "dismiss", null)
        }
    }
    BloomTreeSlot(node, "content", store, modifier)
}

@Composable
private fun BloomAndroidFileIntent(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
    action: String,
    mimeType: String = "*/*",
) {
    val context = LocalContext.current
    val presented = node.bool("presented")
    LaunchedEffect(presented) {
        if (presented) {
            val intent = Intent(action).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = mimeType
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            runCatching {
                if (intent.resolveActivity(context.packageManager) != null) {
                    context.startActivity(intent)
                } else {
                    store.emitTreeEvent(node.id, "error", mapOf("code" to "picker_unavailable", "message" to "No system file handler available"))
                }
            }
            store.emitTreeEvent(node.id, "dismiss", null)
        }
    }
    BloomTreeSlot(node, "content", store, modifier)
}

@Composable
private fun BloomAndroidCameraView(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    val context = LocalContext.current
    val presented = node.bool("presented")
    LaunchedEffect(presented) {
        if (presented) {
            val intent = Intent(android.provider.MediaStore.ACTION_IMAGE_CAPTURE).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            runCatching {
                if (intent.resolveActivity(context.packageManager) != null) {
                    context.startActivity(intent)
                } else {
                    store.emitTreeEvent(node.id, "error", mapOf("code" to "camera_unavailable", "message" to "No camera app available"))
                }
            }
            store.emitTreeEvent(node.id, "dismiss", null)
        }
    }
    BloomTreeSlot(node, "content", store, modifier)
}

@Composable
private fun BloomAndroidPdfView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val rawUrl = node.string("url")
    var pageIndex by remember { mutableIntStateOf(node.int("pageIndex", 0)) }
    var pageCount by remember { mutableIntStateOf(0) }
    var renderedBitmap by remember { mutableStateOf<Bitmap?>(null) }

    LaunchedEffect(rawUrl, pageIndex) {
        kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) {
            runCatching {
                val file = File(Uri.parse(rawUrl).path ?: rawUrl)
                if (file.exists()) {
                    ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { descriptor ->
                        PdfRenderer(descriptor).use { pdf ->
                            val count = pdf.pageCount
                            pageCount = count
                            if (count > 0) {
                                val safeIdx = pageIndex.coerceIn(0, count - 1)
                                pdf.openPage(safeIdx).use { page ->
                                    val bmp = Bitmap.createBitmap(page.width * 2, page.height * 2, Bitmap.Config.ARGB_8888)
                                    page.render(bmp, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                                    renderedBitmap = bmp
                                    kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.Main) {
                                        store.emitTreeEvent(node.id, "document", mapOf("pageCount" to count, "pageIndex" to safeIdx))
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Column(modifier = modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .weight(1f, fill = false)
                .height(320.dp)
                .background(MaterialTheme.colorScheme.surfaceContainerLowest),
            contentAlignment = Alignment.Center,
        ) {
            val bmp = renderedBitmap
            if (bmp != null) {
                Image(bitmap = bmp.asImageBitmap(), contentDescription = "PDF Page", contentScale = ContentScale.Fit, modifier = Modifier.fillMaxSize())
            } else {
                Text("PDF ready (${if (pageCount > 0) "$pageCount pages" else "local file"})", style = MaterialTheme.typography.bodyMedium)
            }
        }
        if (pageCount > 1) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.Center,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                IconButton(enabled = pageIndex > 0, onClick = { pageIndex-- }) {
                    Icon(Icons.AutoMirrored.Rounded.KeyboardArrowLeft, contentDescription = "Previous page")
                }
                Text("Page ${pageIndex + 1} / $pageCount", style = MaterialTheme.typography.labelMedium)
                IconButton(enabled = pageIndex < pageCount - 1, onClick = { pageIndex++ }) {
                    Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, contentDescription = "Next page")
                }
            }
        }
    }
}

@Composable
private fun BloomAndroidInkCanvas(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val strokes = remember { mutableStateListOf<List<Offset>>() }
    var activeStroke by remember { mutableStateOf<List<Offset>>(emptyList()) }
    val inkColor = MaterialTheme.colorScheme.onSurface

    Column(modifier = modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp),
            horizontalArrangement = Arrangement.End,
        ) {
            IconButton(
                enabled = strokes.isNotEmpty(),
                onClick = {
                    if (strokes.isNotEmpty()) strokes.removeAt(strokes.lastIndex)
                    store.emitTreeEvent(node.id, "change", mapOf("strokeCount" to strokes.size))
                },
            ) { Icon(Icons.AutoMirrored.Rounded.ArrowBack, contentDescription = "Undo") }
            IconButton(
                enabled = strokes.isNotEmpty(),
                onClick = {
                    strokes.clear()
                    store.emitTreeEvent(node.id, "change", mapOf("strokeCount" to 0))
                },
            ) { Icon(Icons.Rounded.Clear, contentDescription = "Clear") }
        }
        Canvas(
            modifier = Modifier
                .fillMaxWidth()
                .height(240.dp)
                .background(MaterialTheme.colorScheme.surfaceContainerLowest, RoundedCornerShape(16.dp))
                .pointerInput(Unit) {
                    detectDragGestures(
                        onDragStart = { start -> activeStroke = listOf(start) },
                        onDrag = { change, _ ->
                            change.consume()
                            activeStroke = activeStroke + change.position
                        },
                        onDragEnd = {
                            if (activeStroke.isNotEmpty()) strokes.add(activeStroke)
                            activeStroke = emptyList()
                            store.emitTreeEvent(node.id, "change", mapOf("strokeCount" to strokes.size))
                        },
                    )
                },
        ) {
            fun drawStroke(pts: List<Offset>) {
                if (pts.size < 2) return
                val path = Path().apply {
                    moveTo(pts.first().x, pts.first().y)
                    for (i in 1 until pts.size) lineTo(pts[i].x, pts[i].y)
                }
                drawPath(path, color = inkColor, style = Stroke(width = 6f, cap = StrokeCap.Round, join = StrokeJoin.Round))
            }
            for (s in strokes) drawStroke(s)
            drawStroke(activeStroke)
        }
    }
}

@Composable
private fun BloomAndroidSpecializedFallback(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    LaunchedEffect(node.id, node.type) {
        if (node.bool("hasUnavailableHandler")) {
            store.emitTreeEvent(
                node.id,
                "unavailable",
                mapOf(
                    "feature" to node.type,
                    "minimumOSVersion" to "iOS",
                    "currentOSVersion" to "Android ${Build.VERSION.RELEASE}",
                    "message" to "${node.type} uses a specialized iOS framework unless overridden via BloomNativeViewRegistry.",
                ),
            )
        }
    }
    ElevatedCard(
        shape = RoundedCornerShape(16.dp),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainerLow),
        modifier = modifier.fillMaxWidth(),
    ) {
        Row(
            modifier = Modifier.padding(14.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            Text(node.type, style = MaterialTheme.typography.labelLarge)
            if (node.bool("presented")) {
                FilledTonalButton(onClick = { store.emitTreeEvent(node.id, "dismiss", null) }) {
                    Text("Close")
                }
            }
        }
    }
}
