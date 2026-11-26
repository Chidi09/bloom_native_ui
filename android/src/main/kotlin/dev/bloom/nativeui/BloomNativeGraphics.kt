package dev.bloom.nativeui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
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
import androidx.compose.ui.graphics.Shape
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
        else -> RoundedCornerShape(node.double("cornerRadius", 16.0).dp)
    }

    val fillMap = node.map("fill")
    val colors = (fillMap?.get("colors") as? List<*>)
        ?.mapNotNull { BloomNativeRichTextHelper.colorFromNumber(it) }
        ?: emptyList()
    val brush: Brush = when (fillMap?.get("type") as? String) {
        "linearGradient" -> Brush.linearGradient(colors = if (colors.size >= 2) colors else listOf(MaterialTheme.colorScheme.primary, MaterialTheme.colorScheme.tertiary))
        "radialGradient" -> Brush.radialGradient(colors = if (colors.size >= 2) colors else listOf(MaterialTheme.colorScheme.primary, MaterialTheme.colorScheme.secondaryContainer))
        "angularGradient", "sweepGradient" -> Brush.sweepGradient(colors = if (colors.size >= 2) colors else listOf(MaterialTheme.colorScheme.primary, MaterialTheme.colorScheme.tertiary, MaterialTheme.colorScheme.primary))
        "meshGradient" -> {
            val meshColors = (fillMap["colors"] as? List<*>)?.mapNotNull { BloomNativeRichTextHelper.colorFromNumber(it) }
            if (meshColors != null && meshColors.size >= 2) {
                Brush.linearGradient(colors = meshColors, start = Offset.Zero, end = Offset.Infinite)
            } else {
                SolidColor(MaterialTheme.colorScheme.primaryContainer)
            }
        }
        "material" -> SolidColor(MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.8f))
        else -> SolidColor(node.color("color") ?: BloomNativeRichTextHelper.colorFromNumber(fillMap?.get("color")) ?: MaterialTheme.colorScheme.primaryContainer)
    }

    val strokeColor = node.color("strokeColor")
    val strokeWidth = node.double("strokeWidth", 0.0)
    var m = modifier.clip(shape).background(brush)
    if (strokeColor != null && strokeWidth > 0) {
        m = m.border(strokeWidth.dp, strokeColor, shape)
    }
    Box(modifier = m)
    return Unit
}
