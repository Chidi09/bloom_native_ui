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
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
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

private data class BloomChartRow(
    val mark: String,
    val x: Float?,
    val y: Float?,
    val xStart: Float?,
    val xEnd: Float?,
    val yStart: Float?,
    val yEnd: Float?,
    val series: String,
    val label: String?,
    val ruleAxis: String,
)

private fun Any?.chartFloat(): Float? = (this as? Number)?.toFloat()?.takeIf { it.isFinite() }

@Composable
private fun BloomChart2D(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val fallbackMark = node.nullableString("mark") ?: "bar"
    val rows = node.mapList("data").map {
        BloomChartRow(
            mark = (it["mark"] as? String) ?: fallbackMark,
            x = it["x"].chartFloat(),
            y = (it["y"] ?: it["value"]).chartFloat(),
            xStart = it["xStart"].chartFloat(),
            xEnd = it["xEnd"].chartFloat(),
            yStart = it["yStart"].chartFloat(),
            yEnd = it["yEnd"].chartFloat(),
            series = (it["series"] as? String) ?: "",
            label = it["label"] as? String,
            ruleAxis = (it["ruleAxis"] as? String) ?: "horizontal",
        )
    }
    val scheme = MaterialTheme.colorScheme
    val palette = listOf(scheme.primary, scheme.secondary, scheme.tertiary, scheme.primaryContainer)
    val guideColor = scheme.onSurfaceVariant.copy(alpha = 0.14f)
    // Series in order of first appearance, colored like Swift Charts'
    // chartForegroundStyleScale when the caller supplies seriesColors.
    val seriesNames = rows.map { it.series }.distinct()
    val explicit = node.mapList("seriesColors").mapNotNull { entry ->
        val name = entry["series"] as? String ?: return@mapNotNull null
        val argb = (entry["argb"] as? Number)?.toLong() ?: return@mapNotNull null
        name to Color(argb.toInt())
    }.toMap()
    val colorOf: (String) -> Color = { s -> explicit[s] ?: palette[seriesNames.indexOf(s).coerceAtLeast(0) % palette.size] }

    val sectors = rows.filter { it.mark == "sector" }
    val cartesian = rows.filter { it.mark != "sector" }
    val xs = cartesian.flatMap { listOfNotNull(it.x, it.xStart, it.xEnd) }
    val ys = cartesian.flatMap { listOfNotNull(it.y, it.yStart, it.yEnd) }
    val xMin = xs.minOrNull() ?: 0f
    val xMax = xs.maxOrNull() ?: 1f
    val yMin = minOf(0f, ys.minOrNull() ?: 0f)
    val yMax = (ys.maxOrNull() ?: 1f).let { if (it <= yMin) yMin + 1f else it }
    val barXs = cartesian.filter { it.mark == "bar" }.mapNotNull { it.x }.distinct().sorted()
    val barSeries = cartesian.filter { it.mark == "bar" }.map { it.series }.distinct()

    Column(modifier = modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        val title = node.nullableString("title")
        if (!title.isNullOrEmpty()) {
            Text(title, style = MaterialTheme.typography.titleSmall)
        }
        Canvas(
            modifier = Modifier
                .fillMaxWidth()
                .height(180.dp)
                .semantics {
                    contentDescription = node.string("accessibilityLabel")
                    node.nullableString("accessibilityHint")?.let { stateDescription = it }
                }
                .pointerInput(rows) {
                    detectTapGestures { offset ->
                        val candidates = cartesian.mapNotNull { it.x }.distinct()
                        if (candidates.isEmpty()) return@detectTapGestures
                        val span = (xMax - xMin).takeIf { it > 0f } ?: 1f
                        val tapped = xMin + (offset.x / size.width) * span
                        val nearest = candidates.minByOrNull { kotlin.math.abs(it - tapped) }
                        store.emitTreeEvent(node.id, "select", nearest?.toDouble())
                    }
                },
        ) {
            if (sectors.isNotEmpty() && cartesian.isEmpty()) {
                val total = sectors.sumOf { (it.y ?: 0f).toDouble() }.toFloat().coerceAtLeast(0.001f)
                val inner = node.double("sectorInnerRadius", 0.0).toFloat().coerceIn(0f, 0.95f)
                val diameter = size.minDimension * 0.85f
                val topLeft = Offset((size.width - diameter) / 2f, (size.height - diameter) / 2f)
                var startAngle = -90f
                sectors.forEachIndexed { idx, row ->
                    val sweep = ((row.y ?: 0f) / total) * 360f
                    val color = explicit[row.series] ?: palette[idx % palette.size]
                    if (inner > 0f) {
                        val stroke = diameter / 2f * (1f - inner)
                        val d = diameter - stroke
                        drawArc(
                            color = color, startAngle = startAngle, sweepAngle = sweep, useCenter = false,
                            topLeft = Offset(topLeft.x + stroke / 2f, topLeft.y + stroke / 2f),
                            size = Size(d, d), style = Stroke(width = stroke),
                        )
                    } else {
                        drawArc(color = color, startAngle = startAngle, sweepAngle = sweep, useCenter = true, topLeft = topLeft, size = Size(diameter, diameter))
                    }
                    startAngle += sweep
                }
                return@Canvas
            }
            if (cartesian.isEmpty()) return@Canvas
            val inset = 8f
            val plotW = size.width - inset * 2
            val plotH = size.height - inset * 2
            fun px(x: Float) = inset + if (xMax > xMin) (x - xMin) / (xMax - xMin) * plotW else plotW / 2f
            fun py(y: Float) = inset + plotH - (y - yMin) / (yMax - yMin) * plotH

            if (node.bool("showsYAxis", true)) {
                for (step in 1..3) {
                    val gy = size.height * (step / 4f)
                    drawLine(color = guideColor, start = Offset(0f, gy), end = Offset(size.width, gy), strokeWidth = 1.5f)
                }
            }
            // Paint order: areas, rectangles, bars, rules, lines, points.
            for (series in seriesNames) {
                val color = colorOf(series)
                val area = cartesian.filter { it.series == series && it.mark == "area" && it.x != null && it.y != null }.sortedBy { it.x }
                if (area.size >= 2) {
                    val path = Path().apply {
                        moveTo(px(area.first().x!!), py(maxOf(yMin, 0f)))
                        for (r in area) lineTo(px(r.x!!), py(r.y!!))
                        lineTo(px(area.last().x!!), py(maxOf(yMin, 0f)))
                        close()
                    }
                    drawPath(path, color = if (explicit.containsKey(series)) color else color.copy(alpha = 0.25f))
                }
            }
            for (r in cartesian.filter { it.mark == "rectangle" }) {
                val x0 = r.xStart ?: continue; val x1 = r.xEnd ?: continue
                val y0 = r.yStart ?: continue; val y1 = r.yEnd ?: continue
                drawRect(colorOf(r.series), topLeft = Offset(px(x0), py(y1)), size = Size(px(x1) - px(x0), py(y0) - py(y1)))
            }
            if (barXs.isNotEmpty()) {
                val slot = plotW / barXs.size
                val groupW = slot * 0.7f
                val barW = groupW / barSeries.size.coerceAtLeast(1)
                for (r in cartesian.filter { it.mark == "bar" && it.x != null && it.y != null }) {
                    val slotIdx = barXs.indexOf(r.x)
                    val left = inset + slotIdx * slot + (slot - groupW) / 2f + barSeries.indexOf(r.series) * barW
                    val top = py(maxOf(r.y!!, 0f)); val bottom = py(minOf(r.y, 0f))
                    drawRoundRect(
                        color = colorOf(r.series),
                        topLeft = Offset(left + 2f, top),
                        size = Size((barW - 4f).coerceAtLeast(1f), (bottom - top).coerceAtLeast(1f)),
                        cornerRadius = androidx.compose.ui.geometry.CornerRadius(10f, 10f),
                    )
                }
            }
            for (r in cartesian.filter { it.mark == "rule" }) {
                val color = colorOf(r.series)
                if (r.ruleAxis == "vertical" && r.x != null) {
                    drawLine(color, Offset(px(r.x), inset), Offset(px(r.x), inset + plotH), strokeWidth = 3f)
                } else if (r.y != null) {
                    drawLine(color, Offset(inset, py(r.y)), Offset(inset + plotW, py(r.y)), strokeWidth = 3f)
                }
            }
            for (series in seriesNames) {
                val color = colorOf(series)
                val line = cartesian.filter { it.series == series && it.mark == "line" && it.x != null && it.y != null }.sortedBy { it.x }
                if (line.size >= 2) {
                    val path = Path().apply {
                        moveTo(px(line.first().x!!), py(line.first().y!!))
                        for (r in line.drop(1)) lineTo(px(r.x!!), py(r.y!!))
                    }
                    drawPath(path, color = color, style = Stroke(width = 6f, cap = StrokeCap.Round, join = androidx.compose.ui.graphics.StrokeJoin.Round))
                }
                for (r in cartesian.filter { it.series == series && it.mark == "point" && it.x != null && it.y != null }) {
                    drawCircle(color = color, radius = 8f, center = Offset(px(r.x!!), py(r.y!!)))
                }
            }
        }
        val legendNames = seriesNames.filter { it.isNotEmpty() }
        if (node.bool("showsLegend", true) && legendNames.size > 1) {
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                for (name in legendNames.take(6)) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                        Box(modifier = Modifier.size(8.dp).clip(CircleShape).background(colorOf(name)))
                        Text(name, style = MaterialTheme.typography.labelSmall)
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
