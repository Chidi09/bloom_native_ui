package dev.bloom.nativeui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.AnimationSpec
import androidx.compose.animation.core.DurationBasedAnimationSpec
import androidx.compose.animation.core.Easing
import androidx.compose.animation.core.FastOutLinearInEasing
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.LinearOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.repeatable
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.BlurredEdgeTreatment
import androidx.compose.ui.draw.blur
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.dp
import kotlin.math.PI
import kotlin.math.max
import kotlin.math.pow

/**
 * Compose side of Dart's motion modifiers (offset, scale, rotation, blur and
 * animated opacity). Each transform animates its own value with the spec
 * decoded from Dart's `BloomNativeAnimation`.
 */
@Composable
internal fun bloomMotionView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier = Modifier,
): Unit? = when (node.type) {
    "effect.offset" -> {
        val x = bloomAnimatedFloat(node, "x", node.double("x").toFloat())
        val y = bloomAnimatedFloat(node, "y", node.double("y").toFloat())
        val density = LocalDensity.current
        BloomTreeSlot(
            node, "content", store,
            modifier.graphicsLayer {
                translationX = with(density) { x.dp.toPx() }
                translationY = with(density) { y.dp.toPx() }
            },
        )
    }
    "effect.scale" -> {
        val x = bloomAnimatedFloat(node, "x", node.double("x", 1.0).toFloat())
        val y = bloomAnimatedFloat(node, "y", node.double("y", 1.0).toFloat())
        val origin = TransformOrigin(
            node.double("anchorX", 0.5).toFloat(), node.double("anchorY", 0.5).toFloat())
        BloomTreeSlot(
            node, "content", store,
            modifier.graphicsLayer {
                scaleX = x
                scaleY = y
                transformOrigin = origin
            },
        )
    }
    "effect.rotation" -> {
        val degrees = bloomAnimatedFloat(node, "degrees", node.double("degrees").toFloat())
        val origin = TransformOrigin(
            node.double("anchorX", 0.5).toFloat(), node.double("anchorY", 0.5).toFloat())
        BloomTreeSlot(
            node, "content", store,
            modifier.graphicsLayer {
                rotationZ = degrees
                transformOrigin = origin
            },
        )
    }
    "effect.blur" -> {
        val radius = bloomAnimatedFloat(
            node, "radius", node.double("radius").toFloat().coerceAtLeast(0f))
        // Modifier.blur is a no-op before Android 12 (API 31).
        BloomTreeSlot(node, "content", store, modifier.blur(
            radius.dp,
            edgeTreatment = if (node.bool("opaque")) BlurredEdgeTreatment.Rectangle else BlurredEdgeTreatment.Unbounded,
        ))
    }
    else -> null
}

/** Opacity for the existing "opacity" node, animated when Dart sends a spec. */
@Composable
internal fun bloomAnimatedOpacity(node: BloomTreeNode): Float =
    bloomAnimatedFloat(node, "value", node.double("value", 1.0).toFloat().coerceIn(0f, 1f))

/**
 * Follows [target]. Without an animation spec, or for endless motion under
 * Reduce Motion, it snaps. Endless specs loop between the previous and new value.
 */
@Composable
private fun bloomAnimatedFloat(node: BloomTreeNode, key: String, target: Float): Float {
    val context = LocalContext.current
    val reduceMotion = remember(context) { isReduceMotionEnabled(context) }
    val spec = BloomAnimationSpec.parse(node.props["animation"])
    val animatable = remember(node.id, key) { Animatable(target) }
    LaunchedEffect(target, spec) {
        when {
            spec == null || (reduceMotion && spec.repeatForever) -> animatable.snapTo(target)
            else -> animatable.animateTo(target, spec.toCompose(reduceMotion))
        }
    }
    return animatable.value
}

private data class BloomAnimationSpec(
    val kind: String,
    val duration: Double,
    val response: Double,
    val dampingFraction: Double,
    val delay: Double,
    val speed: Double,
    val repeatCount: Int?,
    val autoreverses: Boolean,
) {
    val repeatForever: Boolean get() = repeatCount == -1

    private fun millis(seconds: Double): Int = max(0.0, seconds / max(speed, 0.01) * 1000).toInt()

    private val easing: Easing
        get() = when (kind) {
            "linear" -> LinearEasing
            "easeIn" -> FastOutLinearInEasing
            "easeOut" -> LinearOutSlowInEasing
            else -> FastOutSlowInEasing
        }

    private fun tweenSpec(seconds: Double): DurationBasedAnimationSpec<Float> =
        tween(durationMillis = millis(seconds), delayMillis = millis(delay), easing = easing)

    fun toCompose(reduceMotion: Boolean): AnimationSpec<Float> {
        if (reduceMotion) return tween(durationMillis = 200, easing = FastOutSlowInEasing)
        val isSpring = kind == "spring" || kind == "bouncy" || kind == "smooth"
        val mode = if (autoreverses) RepeatMode.Reverse else RepeatMode.Restart
        // Springs cannot repeat in Compose; loop a tween of the spring's response.
        val base = tweenSpec(if (isSpring) response else duration)
        return when {
            repeatForever -> infiniteRepeatable(base, mode)
            repeatCount != null && repeatCount > 0 -> repeatable(repeatCount, base, mode)
            isSpring -> {
                val damping = when (kind) {
                    "bouncy" -> 0.6
                    "smooth" -> 1.0
                    else -> dampingFraction
                }
                // SwiftUI's response is the undamped period: stiffness = (2π / response)².
                val stiffness = (2 * PI / max(response / max(speed, 0.01), 0.01)).pow(2)
                spring(dampingRatio = damping.toFloat(), stiffness = stiffness.toFloat())
            }
            else -> base
        }
    }

    companion object {
        fun parse(value: Any?): BloomAnimationSpec? {
            val map = value as? Map<*, *> ?: return null
            val kind = map["kind"] as? String ?: return null
            fun number(key: String, fallback: Double): Double =
                (map[key] as? Number)?.toDouble()?.takeIf { it.isFinite() } ?: fallback
            return BloomAnimationSpec(
                kind = kind,
                duration = max(0.0, number("duration", 0.35)),
                response = max(0.01, number("response", 0.5)),
                dampingFraction = max(0.0, number("dampingFraction", 0.825)),
                delay = max(0.0, number("delay", 0.0)),
                speed = max(0.01, number("speed", 1.0)),
                repeatCount = (map["repeatCount"] as? Number)?.toInt(),
                autoreverses = map["autoreverses"] as? Boolean ?: true,
            )
        }
    }
}
