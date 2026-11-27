package dev.bloom.nativeui

import android.graphics.Paint
import android.graphics.Typeface
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.unit.dp

@Composable
internal fun bloomCanvasView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier = Modifier,
): Unit? {
    if (node.type != "canvas") return null
    val commands = node.mapList("commands")
    val ops = if (commands.isNotEmpty()) commands else node.mapList("operations")
    val isModernFormat = commands.isNotEmpty()

    var m = modifier
    val w = (node.props["width"] as? Number)?.toDouble()
    val h = (node.props["height"] as? Number)?.toDouble()
    if (w != null && w >= 0) m = m.width(w.dp)
    if (h != null && h >= 0) m = m.height(h.dp)

    Canvas(modifier = m) {
        executeCanvasOps(ops, scale = if (isModernFormat) density else 1f)
    }
    return Unit
}

private fun DrawScope.executeCanvasOps(ops: List<Map<String, Any?>>, scale: Float) {
    for (op in ops) {
        val kind = (op["op"] as? String) ?: (op["type"] as? String) ?: continue
        when (kind) {
            "clear" -> drawRect(color = Color.Transparent)
            "rect" -> {
                val x = ((op["x"] as? Number)?.toFloat() ?: 0f) * scale
                val y = ((op["y"] as? Number)?.toFloat() ?: 0f) * scale
                val w = ((op["width"] as? Number)?.toFloat() ?: 0f) * scale
                val h = ((op["height"] as? Number)?.toFloat() ?: 0f) * scale
                val fillColor = BloomNativeRichTextHelper.colorFromNumber(op["fillColor"])
                val strokeColor = BloomNativeRichTextHelper.colorFromNumber(op["strokeColor"])
                val legacyColor = BloomNativeRichTextHelper.colorFromNumber(op["color"])
                val strokeWidth = ((op["lineWidth"] as? Number)?.toFloat()
                    ?: (op["strokeWidth"] as? Number)?.toFloat() ?: 1f) * scale
                if (fillColor != null) {
                    drawRect(color = fillColor, topLeft = Offset(x, y), size = Size(w, h))
                }
                if (strokeColor != null) {
                    drawRect(color = strokeColor, topLeft = Offset(x, y), size = Size(w, h), style = Stroke(strokeWidth))
                }
                if (fillColor == null && strokeColor == null && legacyColor != null) {
                    val fill = op["fill"] as? Boolean ?: true
                    if (fill) {
                        drawRect(color = legacyColor, topLeft = Offset(x, y), size = Size(w, h))
                    } else {
                        drawRect(color = legacyColor, topLeft = Offset(x, y), size = Size(w, h), style = Stroke(strokeWidth))
                    }
                }
            }
            "ellipse" -> {
                val x = ((op["x"] as? Number)?.toFloat() ?: 0f) * scale
                val y = ((op["y"] as? Number)?.toFloat() ?: 0f) * scale
                val w = ((op["width"] as? Number)?.toFloat() ?: 0f) * scale
                val h = ((op["height"] as? Number)?.toFloat() ?: 0f) * scale
                val fillColor = BloomNativeRichTextHelper.colorFromNumber(op["fillColor"])
                val strokeColor = BloomNativeRichTextHelper.colorFromNumber(op["strokeColor"])
                val legacyColor = BloomNativeRichTextHelper.colorFromNumber(op["color"])
                val strokeWidth = ((op["lineWidth"] as? Number)?.toFloat()
                    ?: (op["strokeWidth"] as? Number)?.toFloat() ?: 1f) * scale
                if (fillColor != null) {
                    drawOval(color = fillColor, topLeft = Offset(x, y), size = Size(w, h))
                }
                if (strokeColor != null) {
                    drawOval(color = strokeColor, topLeft = Offset(x, y), size = Size(w, h), style = Stroke(strokeWidth))
                }
                if (fillColor == null && strokeColor == null && legacyColor != null) {
                    val fill = op["fill"] as? Boolean ?: true
                    if (fill) {
                        drawOval(color = legacyColor, topLeft = Offset(x, y), size = Size(w, h))
                    } else {
                        drawOval(color = legacyColor, topLeft = Offset(x, y), size = Size(w, h), style = Stroke(strokeWidth))
                    }
                }
            }
            "path" -> {
                val elements = (op["elements"] as? List<*>)?.mapNotNull { it.asStringKeyMapOrNull() }
                    ?: (op["commands"] as? List<*>)?.mapNotNull { it.asStringKeyMapOrNull() }
                    ?: emptyList()
                val path = Path()
                for (cmd in elements) {
                    val cType = (cmd["op"] as? String) ?: (cmd["type"] as? String) ?: continue
                    val x = ((cmd["x"] as? Number)?.toFloat() ?: 0f) * scale
                    val y = ((cmd["y"] as? Number)?.toFloat() ?: 0f) * scale
                    when (cType) {
                        "moveTo", "move" -> path.moveTo(x, y)
                        "lineTo", "line" -> path.lineTo(x, y)
                        "quadTo", "quad" -> {
                            val cx = ((cmd["controlX"] as? Number)?.toFloat() ?: (cmd["cx"] as? Number)?.toFloat() ?: 0f) * scale
                            val cy = ((cmd["controlY"] as? Number)?.toFloat() ?: (cmd["cy"] as? Number)?.toFloat() ?: 0f) * scale
                            path.quadraticTo(cx, cy, x, y)
                        }
                        "cubicTo" -> {
                            val c1x = ((cmd["control1X"] as? Number)?.toFloat() ?: 0f) * scale
                            val c1y = ((cmd["control1Y"] as? Number)?.toFloat() ?: 0f) * scale
                            val c2x = ((cmd["control2X"] as? Number)?.toFloat() ?: 0f) * scale
                            val c2y = ((cmd["control2Y"] as? Number)?.toFloat() ?: 0f) * scale
                            path.cubicTo(c1x, c1y, c2x, c2y, x, y)
                        }
                        "close" -> path.close()
                    }
                }
                val fillColor = BloomNativeRichTextHelper.colorFromNumber(op["fillColor"])
                val strokeColor = BloomNativeRichTextHelper.colorFromNumber(op["strokeColor"])
                val legacyColor = BloomNativeRichTextHelper.colorFromNumber(op["color"])
                val strokeWidth = ((op["lineWidth"] as? Number)?.toFloat()
                    ?: (op["strokeWidth"] as? Number)?.toFloat() ?: 2f) * scale
                if (fillColor != null) {
                    drawPath(path, color = fillColor)
                }
                if (strokeColor != null) {
                    drawPath(path, color = strokeColor, style = Stroke(width = strokeWidth, cap = StrokeCap.Round))
                }
                if (fillColor == null && strokeColor == null && legacyColor != null) {
                    val fill = op["fill"] as? Boolean ?: false
                    if (fill) {
                        drawPath(path, color = legacyColor)
                    } else {
                        drawPath(path, color = legacyColor, style = Stroke(width = strokeWidth, cap = StrokeCap.Round))
                    }
                }
            }
            "text" -> {
                val text = op["text"] as? String ?: continue
                val x = ((op["x"] as? Number)?.toFloat() ?: 0f) * scale
                val y = ((op["y"] as? Number)?.toFloat() ?: 0f) * scale
                val sizePx = ((op["fontSize"] as? Number)?.toFloat() ?: 14f) * density
                val color = BloomNativeRichTextHelper.colorFromNumber(op["color"]) ?: Color.Black
                val weight = op["weight"] as? String
                val isBold = weight == "bold" || weight == "semibold" || weight == "heavy" || weight == "black"
                drawContext.canvas.nativeCanvas.drawText(
                    text,
                    x,
                    y + sizePx * 0.85f,
                    Paint(Paint.ANTI_ALIAS_FLAG).apply {
                        this.color = color.toArgb()
                        this.textSize = sizePx
                        if (isBold) this.typeface = Typeface.DEFAULT_BOLD
                    },
                )
            }
            "group" -> {
                val children = (op["commands"] as? List<*>)?.mapNotNull { it.asStringKeyMapOrNull() }
                    ?: (op["operations"] as? List<*>)?.mapNotNull { it.asStringKeyMapOrNull() }
                    ?: emptyList()
                val tx = ((op["translateX"] as? Number)?.toFloat() ?: 0f) * scale
                val ty = ((op["translateY"] as? Number)?.toFloat() ?: 0f) * scale
                val rot = (op["rotationDegrees"] as? Number)?.toFloat() ?: 0f
                val sx = (op["scaleX"] as? Number)?.toFloat() ?: 1f
                val sy = (op["scaleY"] as? Number)?.toFloat() ?: 1f
                val clip = op["clip"] as? Map<*, *>
                withTransform({
                    translate(tx, ty)
                    rotate(rot, pivot = Offset.Zero)
                    scale(sx, sy, pivot = Offset.Zero)
                }) {
                    if (clip != null) {
                        val cx = ((clip["x"] as? Number)?.toFloat() ?: 0f) * scale
                        val cy = ((clip["y"] as? Number)?.toFloat() ?: 0f) * scale
                        val cw = ((clip["width"] as? Number)?.toFloat() ?: size.width) * scale
                        val ch = ((clip["height"] as? Number)?.toFloat() ?: size.height) * scale
                        clipRect(cx, cy, cx + cw, cy + ch) {
                            executeCanvasOps(children, scale)
                        }
                    } else {
                        executeCanvasOps(children, scale)
                    }
                }
            }
        }
    }
}
