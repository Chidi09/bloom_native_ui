package dev.bloom.nativeui

import android.os.Build
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ElevatedCard
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.unit.dp

@Composable
internal fun bloomChartView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier = Modifier,
): Unit? = when (node.type) {
    "chart" -> BloomChart2D(node, store, modifier)
    "chart3d" -> BloomChart3DFallback(node, store, modifier)
    else -> null
}

@Composable
private fun BloomChart2D(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val data = node.mapList("data")
    val markType = node.nullableString("mark")
        ?: (data.firstOrNull()?.get("mark") as? String)
        ?: "bar"
    val primary = MaterialTheme.colorScheme.primary
    val guideColor = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.14f)
    val palette = listOf(
        primary,
        MaterialTheme.colorScheme.secondary,
        MaterialTheme.colorScheme.tertiary,
        MaterialTheme.colorScheme.primaryContainer,
    )

    val values = data.map { (it["y"] as? Number)?.toFloat() ?: (it["value"] as? Number)?.toFloat() ?: 0f }
    val labels = data.map {
        (it["x"] as? String) ?: (it["label"] as? String) ?: (it["x"] as? Number)?.toString() ?: ""
    }
    val maxVal = (values.maxOrNull() ?: 1f).coerceAtLeast(0.001f)

    Column(modifier = modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        val title = node.nullableString("title")
        if (!title.isNullOrEmpty()) {
            Text(title, style = MaterialTheme.typography.titleSmall)
        }
        Canvas(
            modifier = Modifier
                .fillMaxWidth()
                .height(180.dp)
                .pointerInput(data) {
                    detectTapGestures { offset ->
                        if (data.isNotEmpty()) {
                            val idx = ((offset.x / size.width) * data.size).toInt().coerceIn(0, data.lastIndex)
                            store.emitTreeEvent(node.id, "select", labels.getOrNull(idx))
                        }
                    }
                },
        ) {
            if (values.isEmpty()) return@Canvas
            if (markType != "sector" && markType != "donut") {
                for (step in 1..3) {
                    val gy = size.height * (step / 4f)
                    drawLine(
                        color = guideColor,
                        start = Offset(0f, gy),
                        end = Offset(size.width, gy),
                        strokeWidth = 1.5f,
                    )
                }
            }
            if (markType == "sector" || markType == "donut") {
                val total = values.sum().coerceAtLeast(0.001f)
                var startAngle = -90f
                val diameter = size.minDimension * 0.85f
                val topLeft = Offset((size.width - diameter) / 2f, (size.height - diameter) / 2f)
                values.forEachIndexed { idx, v ->
                    val sweep = (v / total) * 360f
                    drawArc(
                        color = palette[idx % palette.size],
                        startAngle = startAngle,
                        sweepAngle = sweep,
                        useCenter = markType == "sector",
                        topLeft = topLeft,
                        size = Size(diameter, diameter),
                        style = if (markType == "donut") Stroke(width = 36f) else androidx.compose.ui.graphics.drawscope.Fill,
                    )
                    startAngle += sweep
                }
            } else if (markType == "line" || markType == "area" || markType == "point") {
                val stepX = if (values.size > 1) size.width / (values.size - 1) else size.width
                val points = values.mapIndexed { idx, v ->
                    Offset(idx * stepX, size.height - (v / maxVal) * (size.height * 0.85f) - 12f)
                }
                if (markType == "area" && points.size >= 2) {
                    val areaPath = Path().apply {
                        moveTo(points.first().x, size.height)
                        for (p in points) lineTo(p.x, p.y)
                        lineTo(points.last().x, size.height)
                        close()
                    }
                    drawPath(areaPath, color = primary.copy(alpha = 0.2f))
                }
                if (markType != "point" && points.size >= 2) {
                    val linePath = Path().apply {
                        moveTo(points.first().x, points.first().y)
                        for (i in 1 until points.size) lineTo(points[i].x, points[i].y)
                    }
                    drawPath(linePath, color = primary, style = Stroke(width = 5f, cap = StrokeCap.Round))
                }
                for (p in points) {
                    drawCircle(color = primary, radius = 8f, center = p)
                }
            } else {
                val slotW = size.width / values.size
                val barW = slotW * 0.6f
                values.forEachIndexed { idx, v ->
                    val barH = (v / maxVal) * (size.height * 0.88f)
                    val left = idx * slotW + (slotW - barW) / 2f
                    drawRoundRect(
                        color = palette[idx % palette.size],
                        topLeft = Offset(left, size.height - barH),
                        size = Size(barW, barH),
                        cornerRadius = androidx.compose.ui.geometry.CornerRadius(10f, 10f),
                    )
                }
            }
        }
        if (node.bool("showsLegend", true) && labels.any { it.isNotEmpty() }) {
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                labels.take(5).forEachIndexed { idx, lbl ->
                    if (lbl.isNotEmpty()) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                            Box(modifier = Modifier.size(8.dp).clip(CircleShape).background(palette[idx % palette.size]))
                            Text(lbl, style = MaterialTheme.typography.labelSmall)
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun BloomChart3DFallback(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    LaunchedEffect(node.id) {
        if (node.bool("hasUnavailableHandler")) {
            store.emitTreeEvent(
                node.id,
                "unavailable",
                mapOf(
                    "feature" to "Chart3D",
                    "minimumOSVersion" to "iOS 26",
                    "currentOSVersion" to "Android ${Build.VERSION.RELEASE}",
                    "message" to "Swift Charts Chart3D is an iOS 26+ feature.",
                ),
            )
        }
    }
    ElevatedCard(
        shape = RoundedCornerShape(16.dp),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainerLow),
        modifier = modifier.fillMaxWidth(),
    ) {
        Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text("3D Chart (iOS 26+)", style = MaterialTheme.typography.titleSmall)
            Text(
                "Interactive 3D surface plots require Apple Chart3D.",
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
    }
}
