package dev.bloom.nativeui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.GenericShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.unit.dp

@Composable
internal fun bloomGraphicsView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier = Modifier,
): Unit? {
    if (node.type != "graphics") return null
    val shape = when (node.string("shape", "roundedRectangle")) {
        "circle" -> CircleShape
        "capsule" -> RoundedCornerShape(50)
        "rectangle" -> RoundedCornerShape(0.dp)
        "ellipse" -> GenericShape { size, _ ->
            addOval(androidx.compose.ui.geometry.Rect(0f, 0f, size.width, size.height))
        }
        "unevenRoundedRectangle" -> RoundedCornerShape(
            topStart = node.double("topLeadingRadius", 0.0).dp,
            topEnd = node.double("topTrailingRadius", 0.0).dp,
            bottomEnd = node.double("bottomTrailingRadius", 0.0).dp,
            bottomStart = node.double("bottomLeadingRadius", 0.0).dp,
        )
        else -> RoundedCornerShape(node.double("cornerRadius", 16.0).dp)
    }

    val fillMap = node.map("fill")
    val fillKind = (fillMap?.get("kind") as? String) ?: (fillMap?.get("type") as? String)
    val stopColors = (fillMap?.get("stops") as? List<*>)
        ?.mapNotNull { (it as? Map<*, *>)?.get("argb") }
        ?.mapNotNull { BloomNativeRichTextHelper.colorFromNumber(it) }
        ?: emptyList()
    val rawColors = (fillMap?.get("colors") as? List<*>)
        ?.mapNotNull { BloomNativeRichTextHelper.colorFromNumber(it) }
        ?: emptyList()
    val colors = if (stopColors.isNotEmpty()) stopColors else rawColors

    val brush: Brush = when (fillKind) {
        "linearGradient" -> Brush.linearGradient(
            colors = if (colors.size >= 2) colors else listOf(MaterialTheme.colorScheme.primary, MaterialTheme.colorScheme.tertiary),
        )
        "radialGradient" -> Brush.radialGradient(
            colors = if (colors.size >= 2) colors else listOf(MaterialTheme.colorScheme.primary, MaterialTheme.colorScheme.secondaryContainer),
        )
        "angularGradient", "sweepGradient" -> Brush.sweepGradient(
            colors = if (colors.size >= 2) colors else listOf(MaterialTheme.colorScheme.primary, MaterialTheme.colorScheme.tertiary, MaterialTheme.colorScheme.primary),
        )
        "meshGradient" -> {
            if (colors.size >= 2) {
                Brush.linearGradient(colors = colors, start = Offset.Zero, end = Offset.Infinite)
            } else {
                SolidColor(MaterialTheme.colorScheme.primaryContainer)
            }
        }
        "material" -> SolidColor(MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.8f))
        "color" -> SolidColor(
            BloomNativeRichTextHelper.colorFromNumber(fillMap?.get("argb"))
                ?: BloomNativeRichTextHelper.colorFromNumber(fillMap?.get("color"))
                ?: node.color("color")
                ?: MaterialTheme.colorScheme.primaryContainer,
        )
        else -> SolidColor(
            node.color("color")
                ?: BloomNativeRichTextHelper.colorFromNumber(fillMap?.get("argb"))
                ?: BloomNativeRichTextHelper.colorFromNumber(fillMap?.get("color"))
                ?: MaterialTheme.colorScheme.primaryContainer,
        )
    }

    val strokeMap = node.map("stroke")
    val strokeStopColor = (strokeMap?.get("stops") as? List<*>)
        ?.firstOrNull()
        ?.let { (it as? Map<*, *>)?.get("argb") }
        ?.let { BloomNativeRichTextHelper.colorFromNumber(it) }
    val strokeColor = BloomNativeRichTextHelper.colorFromNumber(strokeMap?.get("argb"))
        ?: strokeStopColor
        ?: node.color("strokeColor")
    val strokeWidth = node.double("lineWidth", node.double("strokeWidth", 0.0))

    var m = modifier.fillMaxSize().clip(shape).background(brush)
    if (strokeColor != null && strokeWidth > 0) {
        m = m.border(strokeWidth.dp, strokeColor, shape)
    }
    Box(modifier = m)
    return Unit
}
