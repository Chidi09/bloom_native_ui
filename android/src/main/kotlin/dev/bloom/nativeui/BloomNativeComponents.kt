package dev.bloom.nativeui

import android.content.Intent
import android.net.Uri
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyHorizontalGrid
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ExitToApp
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.KeyboardArrowUp
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ButtonGroupDefaults
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Checkbox
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.ElevatedCard
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ExperimentalMaterial3ExpressiveApi
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearWavyProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedCard
import androidx.compose.material3.Slider
import androidx.compose.material3.Surface
import androidx.compose.material3.SwipeToDismissBox
import androidx.compose.material3.SwipeToDismissBoxValue
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.material3.rememberSwipeToDismissBoxState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.SubcomposeLayout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch

@Composable
internal fun bloomComponentView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier = Modifier,
): Unit? = when (node.type) {
    "label" -> BloomLabelComponent(node, store, modifier)
    "asyncImage" -> BloomAsyncImageComponent(node, store, modifier)
    "disclosureGroup" -> BloomDisclosureGroupComponent(node, store, modifier)
    "groupBox" -> BloomGroupBoxComponent(node, store, modifier)
    "outlineGroup" -> BloomOutlineGroupComponent(node, store, modifier)
    "grid" -> BloomGridComponent(node, store, modifier)
    "gridRow" -> {
        Row(modifier = modifier, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            for (cid in node.childIds) BloomTreeNodeById(id = cid, store = store, modifier = Modifier.weight(1f))
        }
    }
    "lazyGrid" -> BloomLazyGridComponent(node, store, modifier)
    "lazyVStack" -> {
        LazyColumn(
            modifier = modifier,
            verticalArrangement = Arrangement.spacedBy(node.double("spacing", 8.0).dp),
        ) {
            items(node.childIds, key = { it }, contentType = { store.contentShape(it) }) { cid -> BloomTreeNodeById(id = cid, store = store) }
        }
    }
    "lazyHStack" -> {
        LazyRow(
            modifier = modifier,
            horizontalArrangement = Arrangement.spacedBy(node.double("spacing", 8.0).dp),
        ) {
            items(node.childIds, key = { it }, contentType = { store.contentShape(it) }) { cid -> BloomTreeNodeById(id = cid, store = store) }
        }
    }
    "table" -> BloomTableComponent(node, store, modifier)
    "editableList" -> BloomEditableListComponent(node, store, modifier)
    "collectionRow" -> BloomTreeSlot(node, "content", store, modifier)
    "contentUnavailable" -> BloomContentUnavailableComponent(node, store, modifier)
    "colorPicker" -> BloomColorPickerComponent(node, store, modifier)
    "gauge" -> BloomGaugeComponent(node, store, modifier)
    "pageView" -> BloomPageViewComponent(node, store, modifier)
    "page" -> BloomTreeSlot(node, "content", store, modifier)
    "contextMenu" -> BloomContextMenuComponent(node, store, modifier)
    "swipeActions" -> BloomSwipeActionsComponent(node, store, modifier)
    "refreshable" -> BloomRefreshableComponent(node, store, modifier)
    "link" -> BloomLinkComponent(node, store, modifier)
    "labeledContent" -> BloomLabeledContentComponent(node, store, modifier)
    "controlGroup" -> BloomControlGroupComponent(node, store, modifier)
    "viewThatFits" -> BloomViewThatFitsComponent(node, store, modifier)
    "widgetButton" -> {
        FilledTonalButton(onClick = { store.emitTreeEvent(node.id, "press", null) }, modifier = modifier) {
            Text(node.string("title", node.string("label", "Action")))
        }
    }
    "widgetToggle" -> {
        val checked = node.bool("value")
        FilledTonalButton(onClick = { store.emitTreeEvent(node.id, "change", !checked) }, modifier = modifier) {
            Text(node.string("title", node.string("label", "Toggle")))
        }
    }
    else -> null
}

@Composable
private fun BloomLabelComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    val spacing = node.double("iconToTitleSpacing", 8.0).dp
    Row(
        modifier = modifier,
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(spacing),
    ) {
        if (node.slotIds.containsKey("icon")) {
            BloomTreeSlot(node, "icon", store)
        } else {
            val icon = bloomIcon(node.nullableString("systemImage"))
            if (icon != null) Icon(icon, contentDescription = null, modifier = Modifier.size(20.dp))
        }
        Text(node.string("title"), style = MaterialTheme.typography.bodyLarge)
    }
}

@Composable
private fun BloomAsyncImageComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    val urlStr = node.nullableString("url")
    val assetName = node.nullableString("assetName")
    val key = urlStr ?: assetName ?: ""
    val context = LocalContext.current
    val density = LocalDensity.current
    val reduceMotion = LocalBloomReduceMotion.current

    var sizedMod = modifier
    val w = (node.props["width"] as? Number)?.toDouble()
    val h = (node.props["height"] as? Number)?.toDouble()
    if (w != null && w >= 0) sizedMod = sizedMod.width(w.dp)
    if (h != null && h >= 0) sizedMod = sizedMod.height(h.dp)

    val reqWidthPx = with(density) { w?.dp?.roundToPx() }
    val reqHeightPx = with(density) { h?.dp?.roundToPx() }

    val cacheKey = BloomImageLoader.cacheKey(urlStr, assetName, reqWidthPx, reqHeightPx)
    val initialCached = remember(cacheKey) { cacheKey?.let { BloomImageLoader.cached(it) } }
    var bitmap by remember(cacheKey) { mutableStateOf(initialCached) }
    var fromNetwork by remember(cacheKey) { mutableStateOf(false) }
    var failed by remember(cacheKey) { mutableStateOf(false) }

    LaunchedEffect(cacheKey) {
        if (bitmap == null && key.isNotEmpty()) {
            val loaded = BloomImageLoader.load(context, urlStr, assetName, reqWidthPx, reqHeightPx)
            if (loaded != null) {
                fromNetwork = true
                bitmap = loaded
            } else {
                failed = true
            }
        }
    }

    val alpha by animateFloatAsState(
        targetValue = if (bitmap != null) 1f else 0f,
        animationSpec = if (!fromNetwork || reduceMotion) androidx.compose.animation.core.snap()
        else androidx.compose.animation.core.tween(180),
        label = "asyncImageAlpha",
    )

    Box(modifier = sizedMod, contentAlignment = Alignment.Center) {
        val resolved = bitmap
        when {
            resolved != null -> Image(
                bitmap = resolved,
                contentDescription = node.nullableString("accessibilityLabel"),
                contentScale = if (node.bool("resizable", true)) ContentScale.Crop else ContentScale.Inside,
                modifier = Modifier
                    .matchParentSize()
                    .graphicsLayer { this.alpha = alpha },
            )
            failed && node.slotIds.containsKey("error") -> BloomTreeSlot(node, "error", store)
            !failed && node.slotIds.containsKey("loading") -> BloomTreeSlot(node, "loading", store)
            failed -> Text("Image unavailable", style = MaterialTheme.typography.labelSmall)
            else -> Box(
                modifier = Modifier
                    .matchParentSize()
                    .clip(RoundedCornerShape(12.dp))
                    .background(MaterialTheme.colorScheme.surfaceContainerHighest),
            )
        }
    }
}

@Composable
private fun BloomDisclosureGroupComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    val expanded = node.bool("expanded")
    val enabled = node.bool("enabled", true)
    val reduceMotion = LocalBloomReduceMotion.current
    val view = LocalView.current
    val rotation by animateFloatAsState(
        targetValue = if (expanded) 180f else 0f,
        animationSpec = BloomMotion.spatial(reduceMotion),
        label = "chevron",
    )
    Column(modifier = modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(10.dp))
                .clickable(enabled = enabled) {
                    BloomHaptics.tap(view)
                    store.emitTreeEvent(node.id, "change", !expanded)
                }
                .padding(vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            Text(node.string("title"), style = MaterialTheme.typography.titleSmall)
            Icon(
                Icons.Rounded.KeyboardArrowDown,
                contentDescription = null,
                modifier = Modifier.graphicsLayer { rotationZ = rotation },
            )
        }
        AnimatedVisibility(
            visible = expanded,
            enter = if (reduceMotion) fadeIn(androidx.compose.animation.core.snap()) else expandVertically(BloomMotion.spatial(false)) + fadeIn(),
            exit = if (reduceMotion) fadeOut(androidx.compose.animation.core.snap()) else shrinkVertically(BloomMotion.spatial(false)) + fadeOut(),
        ) {
            Box(modifier = Modifier.padding(start = 12.dp, top = 4.dp, bottom = 8.dp)) {
                BloomTreeSlot(node, "content", store)
            }
        }
    }
}

@Composable
private fun BloomGroupBoxComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    ElevatedCard(
        modifier = modifier.fillMaxWidth(),
        shape = RoundedCornerShape(16.dp),
    ) {
        Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            val title = node.nullableString("title")
            if (!title.isNullOrEmpty()) {
                Text(title, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.SemiBold)
            }
            BloomTreeSlot(node, "content", store)
        }
    }
}

@Composable
private fun BloomOutlineGroupComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    val rows = node.mapList("rows")
    var expandedIds by remember { mutableStateOf(emptySet<String>()) }

    @Composable
    fun RenderRow(row: Map<String, Any?>, depth: Int) {
        val id = row["id"] as? String ?: return
        val title = row["title"] as? String ?: ""
        val children = (row["children"] as? List<*>)?.mapNotNull { it.asStringKeyMapOrNull() } ?: emptyList()
        val isExpanded = id in expandedIds
        val reduceMotion = LocalBloomReduceMotion.current
        val view = LocalView.current
        val chevronRotation by animateFloatAsState(
            targetValue = if (isExpanded) 180f else 0f,
            animationSpec = BloomMotion.spatial(reduceMotion),
            label = "outlineChevron",
        )
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clickable {
                    BloomHaptics.tap(view)
                    if (children.isNotEmpty()) {
                        expandedIds = if (isExpanded) expandedIds - id else expandedIds + id
                    }
                    store.emitTreeEvent(node.id, "select", id)
                }
                .padding(start = (depth * 16).dp, top = 8.dp, bottom = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            Text(title, style = MaterialTheme.typography.bodyMedium)
            if (children.isNotEmpty()) {
                Icon(
                    Icons.Rounded.KeyboardArrowDown,
                    contentDescription = null,
                    modifier = Modifier.graphicsLayer { rotationZ = chevronRotation },
                )
            }
        }
        AnimatedVisibility(
            visible = isExpanded,
            enter = if (reduceMotion) fadeIn(androidx.compose.animation.core.snap()) else expandVertically(BloomMotion.spatial(false)) + fadeIn(),
            exit = if (reduceMotion) fadeOut(androidx.compose.animation.core.snap()) else shrinkVertically(BloomMotion.spatial(false)) + fadeOut(),
        ) {
            Column {
                for (child in children) {
                    RenderRow(child, depth + 1)
                }
            }
        }
    }

    Column(modifier = modifier.fillMaxWidth()) {
        for (row in rows) RenderRow(row, 0)
    }
}

@Composable
private fun BloomGridComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    val vSpacing = node.double("verticalSpacing", 8.0).dp
    Column(modifier = modifier, verticalArrangement = Arrangement.spacedBy(vSpacing)) {
        for (cid in node.childIds) BloomTreeNodeById(id = cid, store = store)
    }
}

@Composable
private fun BloomLazyGridComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    val columns = node.int("columns", 2).coerceAtLeast(1)
    val spacing = node.double("spacing", 8.0).dp
    val isHorizontal = node.string("axis") == "horizontal"
    if (isHorizontal) {
        LazyHorizontalGrid(
            rows = GridCells.Fixed(columns),
            horizontalArrangement = Arrangement.spacedBy(spacing),
            verticalArrangement = Arrangement.spacedBy(spacing),
            modifier = modifier,
        ) {
            items(node.childIds, key = { it }, contentType = { store.contentShape(it) }) { cid -> BloomTreeNodeById(id = cid, store = store) }
        }
    } else {
        LazyVerticalGrid(
            columns = GridCells.Fixed(columns),
            horizontalArrangement = Arrangement.spacedBy(spacing),
            verticalArrangement = Arrangement.spacedBy(spacing),
            modifier = modifier,
        ) {
            items(node.childIds, key = { it }, contentType = { store.contentShape(it) }) { cid -> BloomTreeNodeById(id = cid, store = store) }
        }
    }
}

@Composable
private fun BloomTableComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    val columns = node.mapList("columns")
    val rows = node.mapList("rows")
    val selectedIds = node.stringList("selectedIds").toSet()
    val sortColumn = node.nullableString("sortColumn")
    val sortAscending = node.bool("sortAscending", true)

    Column(modifier = modifier.fillMaxWidth()) {
        if (columns.isNotEmpty()) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(MaterialTheme.colorScheme.surfaceContainerHighest)
                    .padding(horizontal = 12.dp, vertical = 10.dp),
            ) {
                for (col in columns) {
                    val colId = col["id"] as? String ?: ""
                    val title = col["title"] as? String ?: ""
                    Row(
                        modifier = Modifier
                            .weight(1f)
                            .clickable {
                                val nextAsc = if (sortColumn == colId) !sortAscending else true
                                store.emitTreeEvent(node.id, "sort", mapOf("columnId" to colId, "ascending" to nextAsc))
                            },
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(title, style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.SemiBold)
                        if (sortColumn == colId) {
                            Icon(
                                if (sortAscending) Icons.Rounded.KeyboardArrowUp else Icons.Rounded.KeyboardArrowDown,
                                contentDescription = null,
                                modifier = Modifier.size(14.dp),
                            )
                        }
                    }
                }
            }
        }
        for (row in rows) {
            val rowId = row["id"] as? String ?: ""
            val cells = (row["cells"] as? List<*>)?.filterIsInstance<String>() ?: emptyList()
            val isSelected = rowId in selectedIds
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(if (isSelected) MaterialTheme.colorScheme.secondaryContainer else Color.Transparent)
                    .clickable {
                        val next = if (isSelected) (selectedIds - rowId) else (selectedIds + rowId)
                        store.emitTreeEvent(node.id, "selection", next.toList())
                    }
                    .padding(horizontal = 12.dp, vertical = 10.dp),
            ) {
                for (cell in cells) {
                    Text(cell, style = MaterialTheme.typography.bodyMedium, modifier = Modifier.weight(1f))
                }
            }
            HorizontalDivider()
        }
    }
}

@Composable
private fun BloomEditableListComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    val selectedIds = node.stringList("selectedIds").toSet()
    val allowMove = node.bool("allowMove", true)
    val allowDelete = node.bool("allowDelete", true)

    Column(modifier = modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        node.childIds.forEachIndexed { index, cid ->
            val child = store.nodeOrNull(cid)
            val rowId = child?.string("value", cid) ?: cid
            val isSelected = rowId in selectedIds
            Surface(
                shape = RoundedCornerShape(14.dp),
                color = if (isSelected) MaterialTheme.colorScheme.secondaryContainer else MaterialTheme.colorScheme.surfaceContainerLow,
                modifier = Modifier.fillMaxWidth(),
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 6.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Checkbox(
                        checked = isSelected,
                        onCheckedChange = { checked ->
                            val next = if (checked) selectedIds + rowId else selectedIds - rowId
                            store.emitTreeEvent(node.id, "selection", next.toList())
                        },
                    )
                    Box(modifier = Modifier.weight(1f)) {
                        BloomTreeNodeById(id = cid, store = store)
                    }
                    if (allowMove) {
                        IconButton(
                            enabled = index > 0,
                            onClick = {
                                store.emitTreeEvent(node.id, "move", mapOf("from" to listOf(index), "to" to (index - 1)))
                            },
                        ) { Icon(Icons.Rounded.KeyboardArrowUp, contentDescription = "Move up") }
                    }
                    if (allowDelete) {
                        IconButton(
                            onClick = { store.emitTreeEvent(node.id, "delete", listOf(index)) },
                        ) { Icon(Icons.Rounded.Delete, contentDescription = "Delete") }
                    }
                }
            }
        }
    }
}

@Composable
private fun BloomContentUnavailableComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    Column(
        modifier = modifier.fillMaxWidth().padding(24.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        val icon = bloomIcon(node.nullableString("systemImage"))
        if (icon != null) {
            Icon(icon, contentDescription = null, modifier = Modifier.size(40.dp), tint = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        Text(node.string("title"), style = MaterialTheme.typography.titleMedium)
        val desc = node.nullableString("description")
        if (!desc.isNullOrEmpty()) {
            Text(desc, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        if (node.slotIds.containsKey("actions")) {
            BloomTreeSlot(node, "actions", store)
        }
    }
}

@Composable
private fun BloomColorPickerComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    val currentColor = node.color("value") ?: MaterialTheme.colorScheme.primary
    var showDialog by remember { mutableStateOf(false) }

    Row(
        modifier = modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween,
    ) {
        Text(node.string("label"), style = MaterialTheme.typography.bodyLarge)
        Box(
            modifier = Modifier
                .size(32.dp)
                .clip(CircleShape)
                .background(currentColor)
                .border(1.5.dp, MaterialTheme.colorScheme.outline, CircleShape)
                .clickable { showDialog = true },
        )
    }

    if (showDialog) {
        var r by remember { mutableFloatStateOf(currentColor.red) }
        var g by remember { mutableFloatStateOf(currentColor.green) }
        var b by remember { mutableFloatStateOf(currentColor.blue) }
        val preview = Color(r, g, b, 1f)
        AlertDialog(
            onDismissRequest = { showDialog = false },
            title = { Text(node.string("label", "Pick color")) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Box(modifier = Modifier.fillMaxWidth().height(40.dp).clip(RoundedCornerShape(10.dp)).background(preview))
                    Text("Red", style = MaterialTheme.typography.labelSmall)
                    Slider(value = r, onValueChange = { r = it })
                    Text("Green", style = MaterialTheme.typography.labelSmall)
                    Slider(value = g, onValueChange = { g = it })
                    Text("Blue", style = MaterialTheme.typography.labelSmall)
                    Slider(value = b, onValueChange = { b = it })
                }
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        store.emitTreeEvent(node.id, "change", preview.toArgb().toLong() and 0xFFFFFFFFL)
                        showDialog = false
                    },
                ) { Text("Select") }
            },
            dismissButton = {
                TextButton(onClick = { showDialog = false }) { Text("Cancel") }
            },
        )
    }
}

@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
private fun BloomGaugeComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    val min = node.double("min", 0.0).toFloat()
    val max = node.double("max", 1.0).toFloat().coerceAtLeast(min + 0.0001f)
    val value = node.double("value", min.toDouble()).toFloat().coerceIn(min, max)
    val targetFraction = ((value - min) / (max - min)).coerceIn(0f, 1f)
    val reduceMotion = LocalBloomReduceMotion.current
    val fraction by animateFloatAsState(
        targetValue = targetFraction,
        animationSpec = BloomMotion.effects(reduceMotion),
        label = "gaugeFraction",
    )
    val style = node.string("style", "automatic")
    val tint = node.color("tint") ?: MaterialTheme.colorScheme.primary
    val track = MaterialTheme.colorScheme.surfaceVariant

    if (style.contains("circular", ignoreCase = true)) {
        Box(modifier = modifier.size(72.dp), contentAlignment = Alignment.Center) {
            Canvas(modifier = Modifier.matchParentSize().padding(6.dp)) {
                drawArc(track, startAngle = 135f, sweepAngle = 270f, useCenter = false, style = Stroke(8.dp.toPx(), cap = StrokeCap.Round))
                drawArc(tint, startAngle = 135f, sweepAngle = 270f * fraction, useCenter = false, style = Stroke(8.dp.toPx(), cap = StrokeCap.Round))
            }
            Text(node.string("currentValueLabel", "${(fraction * 100).toInt()}%"), style = MaterialTheme.typography.labelMedium)
        }
    } else {
        Column(modifier = modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            val label = node.string("label")
            if (label.isNotEmpty()) Text(label, style = MaterialTheme.typography.labelMedium)
            LinearWavyProgressIndicator(progress = { fraction }, color = tint, modifier = Modifier.fillMaxWidth())
        }
    }
}

@Composable
private fun BloomPageViewComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    val pagerState = rememberPagerState(pageCount = { node.childIds.size })
    val selected = node.string("value")
    val reduceMotion = LocalBloomReduceMotion.current
    val view = LocalView.current
    var mounted by remember { mutableStateOf(false) }

    LaunchedEffect(selected, node.childIds) {
        val idx = node.childIds.indexOfFirst { cid -> store.nodeOrNull(cid)?.string("value") == selected }
        if (idx >= 0 && idx != pagerState.currentPage) pagerState.animateScrollToPage(idx)
    }
    LaunchedEffect(pagerState.currentPage) {
        val cid = node.childIds.getOrNull(pagerState.currentPage) ?: return@LaunchedEffect
        val pageId = store.nodeOrNull(cid)?.string("value") ?: cid
        if (!mounted) {
            mounted = true
            if (pageId == selected) return@LaunchedEffect
        } else {
            BloomHaptics.tick(view)
        }
        store.emitTreeEvent(node.id, "select", pageId)
    }
    Column(modifier = modifier, horizontalAlignment = Alignment.CenterHorizontally) {
        HorizontalPager(state = pagerState, modifier = Modifier.fillMaxWidth().weight(1f)) { pageIdx ->
            BloomTreeNodeById(id = node.childIds[pageIdx], store = store)
        }
        if (node.bool("showIndicator", true) && node.childIds.size > 1) {
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp), modifier = Modifier.padding(8.dp)) {
                repeat(node.childIds.size) { index ->
                    val isCurrent = index == pagerState.currentPage
                    val pillWidth by animateDpAsState(
                        targetValue = if (isCurrent) 18.dp else 6.dp,
                        animationSpec = BloomMotion.spatial(reduceMotion),
                        label = "dotWidth",
                    )
                    val dotColor by animateColorAsState(
                        targetValue = if (isCurrent) MaterialTheme.colorScheme.primary
                        else MaterialTheme.colorScheme.outlineVariant,
                        animationSpec = BloomMotion.effects(reduceMotion),
                        label = "dotColor",
                    )
                    Box(
                        modifier = Modifier
                            .height(6.dp)
                            .width(pillWidth)
                            .clip(CircleShape)
                            .background(dotColor),
                    )
                }
            }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun BloomContextMenuComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    var expanded by remember { mutableStateOf(false) }
    val view = LocalView.current
    Box(
        modifier = modifier.combinedClickable(
            onClick = {},
            onLongClick = {
                BloomHaptics.longPress(view)
                expanded = true
            },
        ),
    ) {
        BloomTreeSlot(node, "content", store)
        DropdownMenu(expanded = expanded, onDismissRequest = { expanded = false }) {
            BloomMenuChildren(node.childIds, store) { expanded = false }
        }
    }
}

@Composable
private fun BloomSwipeActionsComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    val state = rememberSwipeToDismissBoxState()
    val leading = node.mapList("leading")
    val trailing = node.mapList("trailing")
    val view = LocalView.current
    val scope = rememberCoroutineScope()
    LaunchedEffect(state.targetValue) {
        if (state.targetValue != SwipeToDismissBoxValue.Settled) {
            BloomHaptics.tick(view)
        }
    }
    SwipeToDismissBox(
        state = state,
        modifier = modifier,
        enableDismissFromStartToEnd = leading.isNotEmpty(),
        enableDismissFromEndToStart = trailing.isNotEmpty(),
        backgroundContent = {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(MaterialTheme.colorScheme.secondaryContainer)
                    .padding(horizontal = 16.dp, vertical = 8.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    for (action in leading) {
                        val id = action["id"] as? String ?: continue
                        TextButton(
                            onClick = {
                                store.emitTreeEvent(node.id, "action", id)
                                scope.launch { state.reset() }
                            },
                        ) {
                            Text(action["title"] as? String ?: id)
                        }
                    }
                }
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    for (action in trailing) {
                        val id = action["id"] as? String ?: continue
                        TextButton(
                            onClick = {
                                store.emitTreeEvent(node.id, "action", id)
                                scope.launch { state.reset() }
                            },
                        ) {
                            Text(action["title"] as? String ?: id)
                        }
                    }
                }
            }
        },
        content = { BloomTreeSlot(node, "content", store) },
    )
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun BloomRefreshableComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    PullToRefreshBox(
        isRefreshing = node.bool("isRefreshing"),
        onRefresh = { store.emitTreeEvent(node.id, "refresh", null) },
        modifier = modifier,
    ) {
        BloomTreeSlot(node, "content", store)
    }
}

@Composable
private fun BloomLinkComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    val context = LocalContext.current
    val url = node.string("url")
    val onClick = {
        runCatching {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(intent)
        }
        Unit
    }
    if (node.slotIds.containsKey("label")) {
        Box(modifier = modifier.clickable(onClick = onClick)) {
            BloomTreeSlot(node, "label", store)
        }
    } else {
        TextButton(onClick = onClick, modifier = modifier) {
            Text(node.string("title", url))
            Spacer(Modifier.width(4.dp))
            Icon(Icons.AutoMirrored.Rounded.ExitToApp, contentDescription = null, modifier = Modifier.size(16.dp))
        }
    }
}

@Composable
private fun BloomLabeledContentComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    Row(
        modifier = modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween,
    ) {
        if (node.slotIds.containsKey("label")) {
            BloomTreeSlot(node, "label", store)
        } else {
            Text(node.string("title"), style = MaterialTheme.typography.bodyLarge, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        BloomTreeSlot(node, "content", store)
    }
}

@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
private fun BloomControlGroupComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    Column(modifier = modifier, verticalArrangement = Arrangement.spacedBy(6.dp)) {
        if (node.slotIds.containsKey("label")) {
            BloomTreeSlot(node, "label", store)
        }
        Row(
            horizontalArrangement = Arrangement.spacedBy(ButtonGroupDefaults.ConnectedSpaceBetween),
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier.fillMaxWidth(),
        ) {
            for (cid in node.childIds) {
                BloomTreeNodeById(id = cid, store = store, modifier = Modifier.weight(1f))
            }
        }
    }
}

@Composable
private fun BloomViewThatFitsComponent(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    if (node.childIds.isEmpty()) return
    SubcomposeLayout(modifier = modifier) { constraints ->
        val loose = Constraints(maxWidth = Constraints.Infinity, maxHeight = Constraints.Infinity)
        val checkH = node.string("axes", "both") in setOf("horizontal", "both")
        val checkV = node.string("axes", "both") in setOf("vertical", "both")
        var chosenIndex = node.childIds.lastIndex
        for (index in node.childIds.indices) {
            val measurables = subcompose("probe_$index") { BloomTreeNodeById(id = node.childIds[index], store = store) }
            val placeable = measurables.firstOrNull()?.measure(loose)
            if (placeable != null) {
                val fitsW = !checkH || placeable.width <= constraints.maxWidth
                val fitsH = !checkV || placeable.height <= constraints.maxHeight
                if (fitsW && fitsH) {
                    chosenIndex = index
                    break
                }
            }
        }
        val finalPlaceables = subcompose("final_$chosenIndex") {
            BloomTreeNodeById(id = node.childIds[chosenIndex], store = store)
        }.map { it.measure(constraints) }
        val w = finalPlaceables.maxOfOrNull { it.width } ?: 0
        val h = finalPlaceables.maxOfOrNull { it.height } ?: 0
        layout(w, h) {
            for (p in finalPlaceables) p.placeRelative(0, 0)
        }
    }
}
