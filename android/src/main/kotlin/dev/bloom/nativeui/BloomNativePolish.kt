package dev.bloom.nativeui

import android.content.ComponentCallbacks2
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Build
import android.util.LruCache
import android.view.HapticFeedbackConstants
import android.view.View
import androidx.compose.animation.core.AnimationSpec
import androidx.compose.animation.core.FiniteAnimationSpec
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.spring
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.PressInteraction
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.Measurable
import androidx.compose.ui.layout.MeasureResult
import androidx.compose.ui.layout.MeasureScope
import androidx.compose.ui.node.CompositionLocalConsumerModifierNode
import androidx.compose.ui.node.LayoutModifierNode
import androidx.compose.ui.node.ModifierNodeElement
import androidx.compose.ui.node.currentValueOf
import androidx.compose.ui.platform.InspectorInfo
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.async
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.ConcurrentHashMap

internal val LocalBloomReduceMotion = staticCompositionLocalOf { false }
internal val LocalBloomBottomBarInset = staticCompositionLocalOf { 0.dp }

/**
 * Material 3 Expressive spring physics tokens with automatic `snap()` fallback
 * when system Reduce Motion is enabled.
 */
internal object BloomMotion {
    fun <T> fastSpatial(reduceMotion: Boolean): FiniteAnimationSpec<T> =
        if (reduceMotion) snap()
        else spring(dampingRatio = 0.6f, stiffness = 800f)

    fun <T> defaultSpatial(reduceMotion: Boolean): FiniteAnimationSpec<T> =
        if (reduceMotion) snap()
        else spring(dampingRatio = 0.8f, stiffness = 380f)

    fun <T> slowSpatial(reduceMotion: Boolean): FiniteAnimationSpec<T> =
        if (reduceMotion) snap()
        else spring(dampingRatio = 0.8f, stiffness = 200f)

    fun <T> fastEffects(reduceMotion: Boolean): FiniteAnimationSpec<T> =
        if (reduceMotion) snap()
        else spring(dampingRatio = 1.0f, stiffness = 3800f)

    fun <T> defaultEffects(reduceMotion: Boolean): FiniteAnimationSpec<T> =
        if (reduceMotion) snap()
        else spring(dampingRatio = 1.0f, stiffness = 1600f)

    fun <T> spatial(reduceMotion: Boolean): FiniteAnimationSpec<T> = defaultSpatial(reduceMotion)

    fun <T> effects(reduceMotion: Boolean): FiniteAnimationSpec<T> = defaultEffects(reduceMotion)

    fun pressScaleSpec(reduceMotion: Boolean): FiniteAnimationSpec<Float> = fastSpatial(reduceMotion)
}

/**
 * Hardware-tuned haptic feedback mapped to Android's native haptic vocabulary
 * (API 30+ CONFIRM/REJECT, API 34+ TOGGLE/SEGMENT ticks, with safe fallbacks).
 */
internal object BloomHaptics {
    fun tap(view: View) {
        view.performHapticFeedback(HapticFeedbackConstants.CONTEXT_CLICK)
    }

    fun confirm(view: View) {
        val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            HapticFeedbackConstants.CONFIRM
        } else {
            HapticFeedbackConstants.CONTEXT_CLICK
        }
        view.performHapticFeedback(code)
    }

    fun reject(view: View) {
        val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            HapticFeedbackConstants.REJECT
        } else {
            HapticFeedbackConstants.LONG_PRESS
        }
        view.performHapticFeedback(code)
    }

    fun toggle(view: View, on: Boolean) {
        val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            if (on) HapticFeedbackConstants.TOGGLE_ON else HapticFeedbackConstants.TOGGLE_OFF
        } else {
            HapticFeedbackConstants.CLOCK_TICK
        }
        view.performHapticFeedback(code)
    }

    fun tick(view: View) {
        val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            HapticFeedbackConstants.SEGMENT_TICK
        } else {
            HapticFeedbackConstants.CLOCK_TICK
        }
        view.performHapticFeedback(code)
    }

    fun frequentTick(view: View) {
        val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            HapticFeedbackConstants.SEGMENT_FREQUENT_TICK
        } else {
            HapticFeedbackConstants.CLOCK_TICK
        }
        view.performHapticFeedback(code)
    }

    fun longPress(view: View) {
        view.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
    }

    /** Plays a haptic named by `BloomNativeHaptics` in Dart; false if unknown. */
    fun play(view: View, kind: String): Boolean {
        when (kind) {
            "tap" -> tap(view)
            "selection" -> tick(view)
            "toggleOn" -> toggle(view, on = true)
            "toggleOff" -> toggle(view, on = false)
            "confirm" -> confirm(view)
            "reject" -> reject(view)
            "longPress" -> longPress(view)
            else -> return false
        }
        return true
    }
}

/**
 * Press-scale spring as a [Modifier.Node]: the scale is read only inside the
 * placement layer block, so pressing re-runs that layer and never recomposes
 * or re-measures the control.
 */
internal fun Modifier.bloomPressScale(
    interactionSource: MutableInteractionSource,
    enabled: Boolean = true,
    pressedScale: Float = 0.97f,
): Modifier = if (enabled) this then BloomPressScaleElement(interactionSource, pressedScale) else this

private data class BloomPressScaleElement(
    val interactionSource: MutableInteractionSource,
    val pressedScale: Float,
) : ModifierNodeElement<BloomPressScaleNode>() {
    override fun create() = BloomPressScaleNode(interactionSource, pressedScale)

    override fun update(node: BloomPressScaleNode) {
        node.update(interactionSource, pressedScale)
    }

    override fun InspectorInfo.inspectableProperties() {
        name = "bloomPressScale"
        properties["pressedScale"] = pressedScale
    }
}

private class BloomPressScaleNode(
    private var interactionSource: MutableInteractionSource,
    private var pressedScale: Float,
) : Modifier.Node(), LayoutModifierNode, CompositionLocalConsumerModifierNode {
    private val scale = Animatable(1f)
    private var collectJob: Job? = null
    private var animationJob: Job? = null

    override fun onAttach() {
        // A node detached mid-press (scrolled away in a lazy list) keeps its
        // last value; start every attachment from rest.
        coroutineScope.launch { scale.snapTo(1f) }
        collectPresses()
    }

    override fun onReset() {
        // Reused for another item while attached.
        animationJob?.cancel()
        coroutineScope.launch { scale.snapTo(1f) }
    }

    fun update(source: MutableInteractionSource, pressed: Float) {
        pressedScale = pressed
        if (source != interactionSource) {
            interactionSource = source
            collectJob?.cancel()
            coroutineScope.launch { scale.snapTo(1f) }
            collectPresses()
        }
    }

    private fun collectPresses() {
        collectJob = coroutineScope.launch {
            val presses = mutableListOf<PressInteraction.Press>()
            interactionSource.interactions.collect { interaction ->
                when (interaction) {
                    is PressInteraction.Press -> presses.add(interaction)
                    is PressInteraction.Release -> presses.remove(interaction.press)
                    is PressInteraction.Cancel -> presses.remove(interaction.press)
                }
                val reduceMotion = currentValueOf(LocalBloomReduceMotion)
                val target = if (presses.isNotEmpty() && !reduceMotion) pressedScale else 1f
                animationJob?.cancel()
                animationJob = launch {
                    scale.animateTo(target, BloomMotion.pressScaleSpec(reduceMotion))
                }
            }
        }
    }

    override fun MeasureScope.measure(
        measurable: Measurable,
        constraints: Constraints,
    ): MeasureResult {
        val placeable = measurable.measure(constraints)
        return layout(placeable.width, placeable.height) {
            placeable.placeWithLayer(0, 0) {
                scaleX = scale.value
                scaleY = scale.value
            }
        }
    }
}

/**
 * Byte-budgeted decoded [ImageBitmap] cache with in-flight deduplication and
 * `inSampleSize` downsampling so scrolling grids stay at 120Hz without GC spikes.
 */
internal object BloomImageLoader {
    private val cacheSizeBytes = minOf(
        24 * 1024 * 1024,
        (Runtime.getRuntime().maxMemory() / 8L).toInt().coerceAtLeast(4 * 1024 * 1024),
    )

    private val cache = object : LruCache<String, ImageBitmap>(cacheSizeBytes) {
        override fun sizeOf(key: String, value: ImageBitmap): Int =
            (value.width * value.height * 4).coerceAtLeast(1)
    }

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val inFlight = ConcurrentHashMap<String, Deferred<ImageBitmap?>>()

    fun cached(key: String): ImageBitmap? = cache.get(key)

    /**
     * Gives decoded bitmaps back under memory pressure. Since API 34 only
     * `TRIM_MEMORY_UI_HIDDEN` and `TRIM_MEMORY_BACKGROUND` are delivered: hidden
     * UI halves the cache so returning to the app stays quick, background
     * empties it. Levels are compared with `>=`, as the docs ask.
     */
    fun trimMemory(level: Int) {
        when {
            level >= ComponentCallbacks2.TRIM_MEMORY_BACKGROUND -> cache.evictAll()
            level >= ComponentCallbacks2.TRIM_MEMORY_UI_HIDDEN -> cache.trimToSize(cache.maxSize() / 2)
        }
    }

    /**
     * Cache key for one source decoded for one requested size. Decodes are
     * downsampled to the request, so a small decode must never be served for
     * a larger request.
     */
    fun cacheKey(url: String?, assetName: String?, reqWidthPx: Int?, reqHeightPx: Int?): String? {
        val base = url ?: assetName ?: return null
        return if (reqWidthPx == null && reqHeightPx == null) base else "$base#${reqWidthPx ?: 0}x${reqHeightPx ?: 0}"
    }

    fun computeSampleSize(
        srcWidth: Int,
        srcHeight: Int,
        reqWidth: Int,
        reqHeight: Int,
    ): Int {
        if (srcWidth <= 0 || srcHeight <= 0 || reqWidth <= 0 || reqHeight <= 0) return 1
        var inSampleSize = 1
        if (srcHeight > reqHeight || srcWidth > reqWidth) {
            val halfHeight = srcHeight / 2
            val halfWidth = srcWidth / 2
            while ((halfHeight / inSampleSize) >= reqHeight && (halfWidth / inSampleSize) >= reqWidth) {
                inSampleSize *= 2
            }
        }
        return inSampleSize
    }

    suspend fun load(
        context: Context,
        url: String?,
        assetName: String?,
        reqWidthPx: Int?,
        reqHeightPx: Int?,
    ): ImageBitmap? {
        val key = cacheKey(url, assetName, reqWidthPx, reqHeightPx) ?: return null
        cache.get(key)?.let { return it }

        val existing = inFlight[key]
        if (existing != null) return existing.await()

        val created = scope.async {
            try {
                val bmp = when {
                    url != null -> decodeUrl(url, reqWidthPx, reqHeightPx)
                    assetName != null -> decodeAsset(context, assetName, reqWidthPx, reqHeightPx)
                    else -> null
                }?.asImageBitmap()
                if (bmp != null) cache.put(key, bmp)
                bmp
            } finally {
                inFlight.remove(key)
            }
        }
        val raced = inFlight.putIfAbsent(key, created)
        return (raced ?: created).await()
    }

    private suspend fun decodeUrl(
        urlStr: String,
        reqWidthPx: Int?,
        reqHeightPx: Int?,
    ): Bitmap? = withContext(Dispatchers.IO) {
        runCatching {
            val conn = (URL(urlStr).openConnection() as HttpURLConnection).apply {
                connectTimeout = 10_000
                readTimeout = 15_000
                instanceFollowRedirects = true
            }
            try {
                val bytes = conn.inputStream.use { it.readBytes() }
                decodeBytes(bytes, reqWidthPx, reqHeightPx)
            } finally {
                conn.disconnect()
            }
        }.getOrNull()
    }

    private suspend fun decodeAsset(
        context: Context,
        assetName: String,
        reqWidthPx: Int?,
        reqHeightPx: Int?,
    ): Bitmap? = withContext(Dispatchers.IO) {
        runCatching {
            val resId = context.resources.getIdentifier(assetName, "drawable", context.packageName)
            if (resId == 0) return@runCatching null
            if (reqWidthPx != null && reqHeightPx != null && reqWidthPx > 0 && reqHeightPx > 0) {
                val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeResource(context.resources, resId, bounds)
                val opts = BitmapFactory.Options().apply {
                    inSampleSize = computeSampleSize(bounds.outWidth, bounds.outHeight, reqWidthPx, reqHeightPx)
                }
                BitmapFactory.decodeResource(context.resources, resId, opts)
            } else {
                BitmapFactory.decodeResource(context.resources, resId)
            }
        }.getOrNull()
    }

    private fun decodeBytes(
        bytes: ByteArray,
        reqWidthPx: Int?,
        reqHeightPx: Int?,
    ): Bitmap? {
        if (bytes.isEmpty()) return null
        return if (reqWidthPx != null && reqHeightPx != null && reqWidthPx > 0 && reqHeightPx > 0) {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
            val opts = BitmapFactory.Options().apply {
                inSampleSize = computeSampleSize(bounds.outWidth, bounds.outHeight, reqWidthPx, reqHeightPx)
            }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts)
        } else {
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
        }
    }
}
