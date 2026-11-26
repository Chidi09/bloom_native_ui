package dev.bloom.nativeui

import android.graphics.Paint
import androidx.compose.foundation.Canvas
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb

@Composable
internal fun bloomCanvasView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier = Modifier,
): Unit? {
    if (node.type != "canvas") return null
    val ops = node.mapList("operations")
    Canvas(modifier = modifier) {
        executeCanvasOps(ops)
    }
    return Unit
}

private fun DrawScope.executeCanvasOps(ops: List<Map<String, Any?>>) {
    for (op in ops) {
        val kind = op["type"] as? String ?: continue
        when (kind) {
            "clear" -> drawRect(color = Color.Transparent)
            "rect" -> {
                val x = (op["x"] as? Number)?.toFloat() ?: 0f
                val y = (op["y"] as? Number)?.toFloat() ?: 0f
                val w = (op["width"] as? Number)?.toFloat() ?: 0f
                val h = (op["height"] as? Number)?.toFloat() ?: 0f
                val color = BloomNativeRichTextHelper.colorFromNumber(op["color"]) ?: Color.Black
                val fill = op["fill"] as? Boolean ?: true
                val strokeWidth = (op["strokeWidth"] as? Number)?.toFloat() ?: 2f
                if (fill) {
                    drawRect(color = color, topLeft = Offset(x, y), size = Size(w, h))
                } else {
                    drawRect(color = color, topLeft = Offset(x, y), size = Size(w, h), style = Stroke(strokeWidth))
                }
            }
            "ellipse" -> {
                val x = (op["x"] as? Number)?.toFloat() ?: 0f
                val y = (op["y"] as? Number)?.toFloat() ?: 0f
                val w = (op["width"] as? Number)?.toFloat() ?: 0f
                val h = (op["height"] as? Number)?.toFloat() ?: 0f
                val color = BloomNativeRichTextHelper.colorFromNumber(op["color"]) ?: Color.Black
                val fill = op["fill"] as? Boolean ?: true
                val strokeWidth = (op["strokeWidth"] as? Number)?.toFloat() ?: 2f
                if (fill) {
                    drawOval(color = color, topLeft = Offset(x, y), size = Size(w, h))
                } else {
                    drawOval(color = color, topLeft = Offset(x, y), size = Size(w, h), style = Stroke(strokeWidth))
                }
            }
            "path" -> {
                val commands = (op["commands"] as? List<*>)?.mapNotNull { it.asStringKeyMapOrNull() } ?: emptyList()
                val path = Path()
                for (cmd in commands) {
                    val cType = cmd["type"] as? String ?: continue
                    val x = (cmd["x"] as? Number)?.toFloat() ?: 0f
                    val y = (cmd["y"] as? Number)?.toFloat() ?: 0f
                    when (cType) {
                        "move" -> path.moveTo(x, y)
                        "line" -> path.lineTo(x, y)
                        "quad" -> {
                            val cx = (cmd["cx"] as? Number)?.toFloat() ?: 0f
                            val cy = (cmd["cy"] as? Number)?.toFloat() ?: 0f
                            path.quadraticTo(cx, cy, x, y)
                        }
                        "close" -> path.close()
                    }
                }
                val color = BloomNativeRichTextHelper.colorFromNumber(op["color"]) ?: Color.Black
                val fill = op["fill"] as? Boolean ?: false
                val strokeWidth = (op["strokeWidth"] as? Number)?.toFloat() ?: 2f
                if (fill) {
                    drawPath(path, color = color)
                } else {
                    drawPath(path, color = color, style = Stroke(strokeWidth))
                }
            }
            "text" -> {
                val text = op["text"] as? String ?: continue
                val x = (op["x"] as? Number)?.toFloat() ?: 0f
                val y = (op["y"] as? Number)?.toFloat() ?: 0f
                val sizePx = ((op["fontSize"] as? Number)?.toFloat() ?: 16f) * density
                val color = BloomNativeRichTextHelper.colorFromNumber(op["color"]) ?: Color.Black
                drawContext.canvas.nativeCanvas.drawText(
                    text,
                    x,
                    y,
                    Paint(Paint.ANTI_ALIAS_FLAG).apply {
                        this.color = color.toArgb()
                        this.textSize = sizePx
                    },
                )
            }
            "group" -> {
                val children = (op["operations"] as? List<*>)?.mapNotNull { it.asStringKeyMapOrNull() } ?: emptyList()
                val tx = (op["translateX"] as? Number)?.toFloat() ?: 0f
                val ty = (op["translateY"] as? Number)?.toFloat() ?: 0f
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
                        val cx = (clip["x"] as? Number)?.toFloat() ?: 0f
                        val cy = (clip["y"] as? Number)?.toFloat() ?: 0f
                        val cw = (clip["width"] as? Number)?.toFloat() ?: size.width
                        val ch = (clip["height"] as? Number)?.toFloat() ?: size.height
                        clipRect(cx, cy, cx + cw, cy + ch) {
                            executeCanvasOps(children)
                        }
                    } else {
                        executeCanvasOps(children)
                    }
                }
            }
        }
    }
}
