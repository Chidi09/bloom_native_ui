package dev.bloom.nativeui

import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.snapping.rememberSnapFlingBehavior
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.runtime.snapshots.Snapshot
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.withContext
import kotlin.math.roundToInt
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3ExpressiveApi
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ListItemDefaults
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.semantics.testTag
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.flow.distinctUntilChanged

internal val LocalBloomDisabled = staticCompositionLocalOf { false }

@Composable
internal fun BloomNativeTreeView(state: BloomPropsState) {
    val store = state.treeStore
    BloomTreeNodeById(id = store.rootId, store = store)
}

@Composable
internal fun BloomTreeNodeById(
    id: String,
    store: BloomTreeStore,
    modifier: Modifier = Modifier,
) {
    val nodeState = store.nodeState(id) ?: return
    val node = nodeState.value
    key(node.id, node.type) {
        BloomTreeNodeView(node = node, store = store, modifier = modifier)
    }
}

@Composable
internal fun BloomTreeSlot(
    node: BloomTreeNode,
    slotName: String,
    store: BloomTreeStore,
    modifier: Modifier = Modifier,
) {
    val slotId = node.slotIds[slotName] ?: return
    BloomTreeNodeById(id = slotId, store = store, modifier = modifier)
}

@Composable
internal fun BloomTreeNodeView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier = Modifier,
) {
    bloomNavigationView(node, store, modifier)?.let { return }
    bloomComponentView(node, store, modifier)?.let { return }
    bloomControlView(node, store, modifier)?.let { return }
    bloomEffectView(node, store, modifier)?.let { return }
    bloomGlassView(node, store, modifier)?.let { return }
    bloomMotionView(node, store, modifier)?.let { return }
    bloomCanvasView(node, store, modifier)?.let { return }
    bloomGraphicsView(node, store, modifier)?.let { return }
    bloomRichTextEditorView(node, store, modifier)?.let { return }
    bloomChartView(node, store, modifier)?.let { return }
    bloomSystemView(node, store, modifier)?.let { return }
    bloomPlatformSheetView(node, store, modifier)?.let { return }

    when (node.type) {
        "text" -> BloomTextNode(node, modifier)
        "symbol" -> BloomSymbolNode(node, modifier)
        "column" -> {
            val hAlign = when (node.string("alignment")) {
                "center" -> Alignment.CenterHorizontally
                "trailing" -> Alignment.End
                else -> Alignment.Start
            }
            Column(
                modifier = modifier,
                horizontalAlignment = hAlign,
                verticalArrangement = Arrangement.spacedBy(node.double("spacing", 12.0).dp),
            ) {
                for (childId in node.childIds) {
                    BloomTreeNodeById(id = childId, store = store)
                }
            }
        }
        "row" -> {
            Row(
                modifier = modifier,
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(node.double("spacing", 12.0).dp),
            ) {
                for (childId in node.childIds) {
                    val child = store.nodeOrNull(childId)
                    if (child?.type == "spacer") {
                        Spacer(modifier = Modifier.weight(1f))
                    } else if (bloomExpandsWidth(childId, store)) {
                        // SwiftUI shares an HStack between children with
                        // maxWidth .infinity; fillMaxWidth alone in a Row
                        // would give the first one all the space.
                        BloomTreeNodeById(id = childId, store = store, modifier = Modifier.weight(1f))
                    } else {
                        BloomTreeNodeById(id = childId, store = store)
                    }
                }
            }
        }
        "stack" -> {
            val align = when (node.string("alignment", "center")) {
                "topLeading", "topStart" -> Alignment.TopStart
                "topCenter", "top" -> Alignment.TopCenter
                "topTrailing", "topEnd" -> Alignment.TopEnd
                "leading", "centerStart" -> Alignment.CenterStart
                "trailing", "centerEnd" -> Alignment.CenterEnd
                "bottomLeading", "bottomStart" -> Alignment.BottomStart
                "bottomCenter", "bottom" -> Alignment.BottomCenter
                "bottomTrailing", "bottomEnd" -> Alignment.BottomEnd
                else -> Alignment.Center
            }
            Box(modifier = modifier, contentAlignment = align) {
                for (childId in node.childIds) {
                    BloomTreeNodeById(id = childId, store = store)
                }
            }
        }
        "spacer" -> {
            val minLen = node.double("minLength", 0.0).coerceAtLeast(0.0).dp
            Spacer(modifier = modifier.size(minLen))
        }
        "divider" -> HorizontalDivider(modifier = modifier)
        "padding" -> {
            val all = node.double("all", 16.0).coerceAtLeast(0.0).dp
            Box(modifier = modifier.padding(all)) {
                BloomTreeSlot(node, "content", store)
            }
        }
        "frame" -> {
            var m = modifier
            val w = (node.props["width"] as? Number)?.toDouble()
            val h = (node.props["height"] as? Number)?.toDouble()
            if (w != null && w >= 0) m = m.width(w.dp)
            if (h != null && h >= 0) m = m.height(h.dp)
            if (node.bool("expandWidth")) m = m.fillMaxWidth()
            if (node.bool("expandHeight")) m = m.fillMaxHeight()
            val align = when (node.string("alignment")) {
                "leading" -> Alignment.CenterStart
                "trailing" -> Alignment.CenterEnd
                else -> Alignment.Center
            }
            Box(modifier = m, contentAlignment = align) {
                BloomTreeSlot(node, "content", store)
            }
        }
        "background" -> {
            val bg = node.color("color") ?: Color.Transparent
            val radius = node.double("cornerRadius", 0.0).coerceAtLeast(0.0).dp
            val m = if (radius > 0.dp) modifier.clip(RoundedCornerShape(radius)).background(bg) else modifier.background(bg)
            Box(modifier = m) {
                BloomTreeSlot(node, "content", store)
            }
        }
        "tint" -> {
            val tintColor = node.color("color") ?: MaterialTheme.colorScheme.primary
            val scheme = MaterialTheme.colorScheme.copy(primary = tintColor)
            MaterialTheme(colorScheme = scheme) {
                CompositionLocalProvider(LocalContentColor provides tintColor) {
                    BloomTreeSlot(node, "content", store, modifier)
                }
            }
        }
        "disabled" -> {
            val disabled = node.bool("value")
            CompositionLocalProvider(LocalBloomDisabled provides (LocalBloomDisabled.current || disabled)) {
                BloomTreeSlot(
                    node,
                    "content",
                    store,
                    modifier.graphicsLayer { alpha = if (disabled) 0.5f else 1f },
                )
            }
        }
        "opacity" -> {
            val value = bloomAnimatedOpacity(node)
            BloomTreeSlot(node, "content", store, modifier.graphicsLayer { alpha = value })
        }
        "navigationTitle" -> BloomTreeSlot(node, "content", store, modifier)
        "accessibility" -> BloomAccessibilityWrapper(node, store, modifier)
        "scroll" -> BloomTreeScroll(node, store, modifier)
        "scrollTarget" -> BloomTreeSlot(node, "content", store, modifier)
        "list", "form" -> BloomTreeList(node, store, modifier)
        "section" -> BloomTreeSection(node, store, modifier)
        "searchSuggestion" -> BloomTreeSlot(node, "content", store, modifier)
        "searchSuggestions" -> {
            Column(modifier = modifier) {
                for (childId in node.childIds) {
                    BloomTreeNodeById(id = childId, store = store)
                }
            }
        }
        else -> {
            val custom = BloomNativeViewRegistry.builderFor(node.type)
            if (custom != null) {
                val childrenComposables = node.childIds.map<String, @Composable () -> Unit> { cid ->
                    { BloomTreeNodeById(id = cid, store = store) }
                }
                val slotsComposables = node.slotIds.mapValues<String, String, @Composable () -> Unit> { (_, sid) ->
                    { BloomTreeNodeById(id = sid, store = store) }
                }
                custom(
                    BloomNativeViewContext(
                        props = node.props,
                        children = childrenComposables,
                        slots = slotsComposables,
                        emit = { name, value -> store.emitTreeEvent(node.id, name, value) },
                    ),
                )
            } else {
                LaunchedEffect(node.id, node.type) {
                    store.emitCallback("error", "Unknown native view type: ${node.type}")
                }
            }
        }
    }
}

@Composable
private fun BloomTextNode(node: BloomTreeNode, modifier: Modifier) {
    val style = bloomTextStyle(node.string("style", "body"))
    val color = node.color("color")
        ?: if (node.bool("secondary")) MaterialTheme.colorScheme.onSurfaceVariant
        else LocalContentColor.current
    val maxLines = (node.props["maxLines"] as? Number)?.toInt()?.coerceAtLeast(1) ?: Int.MAX_VALUE
    val rich = BloomNativeRichTextHelper.buildAnnotatedString(
        props = node.props,
        defaultStyle = node.string("style", "body"),
        linkColor = MaterialTheme.colorScheme.primary,
    )
    if (rich != null) {
        Text(
            text = rich,
            style = style,
            color = color,
            maxLines = maxLines,
            modifier = modifier,
        )
    } else {
        Text(
            text = node.string("text"),
            style = style,
            fontWeight = if (node.bool("bold")) FontWeight.Bold else null,
            color = color,
            maxLines = maxLines,
            modifier = modifier,
        )
    }
}

@Composable
private fun BloomSymbolNode(node: BloomTreeNode, modifier: Modifier) {
    val icon = bloomIcon(node.string("name")) ?: return
    val size = node.double("size", 24.0).coerceAtLeast(1.0).dp
    val tint = node.color("color") ?: LocalContentColor.current
    val a11y = node.nullableString("accessibilityLabel")
    Icon(
        imageVector = icon,
        contentDescription = a11y,
        tint = tint,
        modifier = modifier.size(size),
    )
}

@Composable
private fun BloomAccessibilityWrapper(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val merge = node.string("children") == "combine"
    val hidden = node.bool("hidden")
    val label = node.nullableString("label")
    val value = node.nullableString("value")
    val hint = node.nullableString("hint")
    val identifier = node.nullableString("identifier")
    val traits = node.stringList("traits").toSet()
    val actions = node.mapList("actions")

    val semMod = modifier.semantics(mergeDescendants = merge) {
        if (hidden) hideFromAccessibility()
        if (label != null) contentDescription = label
        if (value != null || hint != null) {
            stateDescription = listOfNotNull(value, hint).joinToString(", ")
        }
        if (identifier != null) testTag = identifier
        if ("header" in traits) heading()
        if ("selected" in traits) selected = true
        when {
            "button" in traits -> role = Role.Button
            "image" in traits -> role = Role.Image
        }
        if (actions.isNotEmpty()) {
            customActions = actions.mapNotNull { action ->
                val aid = action["id"] as? String ?: return@mapNotNull null
                val title = action["label"] as? String ?: return@mapNotNull null
                CustomAccessibilityAction(title) {
                    store.emitTreeEvent(node.id, "action", aid)
                    true
                }
            }
        }
    }
    BloomTreeSlot(node, "content", store, semMod)
}

@Composable
private fun BloomTreeScroll(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val isHorizontal = node.string("axis") == "horizontal"
    val listState = rememberLazyListState()
    val snapBehavior = when (node.string("targetBehavior")) {
        "paging", "viewAligned" -> rememberSnapFlingBehavior(listState)
        else -> null
    }
    val contentNodeId = node.slotIds["content"]
    val contentNode = contentNodeId?.let { store.nodeOrNull(it) }
    val flattened = contentNode != null && contentNode.type in setOf("column", "row", "lazyVStack", "lazyHStack")
    val itemIds = if (flattened) {
        contentNode.childIds
    } else {
        listOfNotNull(contentNodeId)
    }

    val requestedTarget = node.nullableString("targetId")
    var lastEmittedTarget by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(requestedTarget, itemIds) {
        if (requestedTarget != null) {
            val idx = itemIds.indexOfFirst { cid ->
                val c = store.nodeOrNull(cid)
                c?.type == "scrollTarget" && c.string("targetId") == requestedTarget
            }
            if (idx >= 0) listState.animateScrollToItem(idx)
        }
    }

    LaunchedEffect(listState, itemIds) {
        var previousVisible = emptySet<String>()
        snapshotFlow {
            val visible = listState.layoutInfo.visibleItemsInfo
            val visibleTargetIds = visible.mapNotNull { info ->
                val cid = itemIds.getOrNull(info.index) ?: return@mapNotNull null
                val c = store.nodeOrNull(cid)
                if (c?.type == "scrollTarget") c.string("targetId") else null
            }
            visibleTargetIds
        }.distinctUntilChanged().collect { visibleTargets ->
            val first = visibleTargets.firstOrNull()
            if (first != lastEmittedTarget) {
                lastEmittedTarget = first
                store.emitTreeEvent(node.id, "target", first)
            }
            val currentSet = visibleTargets.toSet()
            for (cid in itemIds) {
                val c = store.nodeOrNull(cid) ?: continue
                if (c.type == "scrollTarget") {
                    val tid = c.string("targetId")
                    val wasVisible = tid in previousVisible
                    val isVisible = tid in currentSet
                    if (wasVisible != isVisible) {
                        store.emitTreeEvent(c.id, "visibility", isVisible)
                    }
                }
            }
            previousVisible = currentSet
        }
    }

    val context = LocalContext.current
    LaunchedEffect(listState, itemIds) {
        snapshotFlow { listState.layoutInfo.visibleItemsInfo.lastOrNull()?.index ?: 0 }
            .distinctUntilChanged()
            .collect { lastIndex ->
                prefetchUpcomingImages(context, store, itemIds, lastIndex)
            }
    }

    // Keep the flattened stack's spacing, and let the last item scroll clear
    // of a floating tab bar.
    val itemSpacing = if (flattened && contentNode != null) {
        contentNode.double("spacing", if (contentNode.type.startsWith("lazy")) 0.0 else 12.0).dp
    } else 0.dp
    val bottomInset = LocalBloomBottomBarInset.current

    if (isHorizontal) {
        LazyRow(
            state = listState,
            flingBehavior = snapBehavior ?: androidx.compose.foundation.gestures.ScrollableDefaults.flingBehavior(),
            horizontalArrangement = Arrangement.spacedBy(itemSpacing),
            modifier = modifier,
        ) {
            items(itemIds, key = { it }, contentType = { store.contentShape(it) }) { cid ->
                BloomTreeNodeById(id = cid, store = store)
            }
        }
    } else {
        LazyColumn(
            state = listState,
            flingBehavior = snapBehavior ?: androidx.compose.foundation.gestures.ScrollableDefaults.flingBehavior(),
            verticalArrangement = Arrangement.spacedBy(itemSpacing),
            contentPadding = androidx.compose.foundation.layout.PaddingValues(bottom = bottomInset),
            modifier = modifier,
        ) {
            items(itemIds, key = { it }, contentType = { store.contentShape(it) }) { cid ->
                BloomTreeNodeById(id = cid, store = store)
            }
        }
    }
}

@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
private fun BloomTreeList(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val spacing = when (node.string("sectionSpacing")) {
        "compact" -> 8.dp
        "custom" -> node.double("sectionSpacingPoints", 12.0).dp
        else -> 12.dp
    }
    val bottomInset = LocalBloomBottomBarInset.current
    val listState = rememberLazyListState()
    val context = LocalContext.current

    LaunchedEffect(listState, node.childIds) {
        snapshotFlow { listState.layoutInfo.visibleItemsInfo.lastOrNull()?.index ?: 0 }
            .distinctUntilChanged()
            .collect { lastIndex ->
                prefetchUpcomingImages(context, store, node.childIds, lastIndex)
            }
    }

    LazyColumn(
        state = listState,
        modifier = modifier.fillMaxWidth(),
        contentPadding = PaddingValues(start = 16.dp, top = 12.dp, end = 16.dp, bottom = 12.dp + bottomInset),
        verticalArrangement = Arrangement.spacedBy(spacing),
    ) {
        for (childId in node.childIds) {
            val childNode = store.nodeOrNull(childId)
            if (childNode != null && childNode.type == "section") {
                val title = childNode.nullableString("title")
                val footer = childNode.nullableString("footer")
                if (!title.isNullOrEmpty()) {
                    item(key = "${childNode.id}:title", contentType = "sectionHeader") {
                        Text(
                            text = title,
                            style = MaterialTheme.typography.labelLarge,
                            color = MaterialTheme.colorScheme.primary,
                            modifier = Modifier.padding(horizontal = 8.dp, vertical = 2.dp),
                        )
                    }
                }
                val sectionChildren = childNode.childIds
                itemsIndexed(
                    items = sectionChildren,
                    key = { _, cid -> cid },
                    contentType = { _, cid -> store.contentShape(cid) },
                ) { index, cid ->
                    val shape = ListItemDefaults.segmentedShapes(
                        index = index,
                        count = sectionChildren.size,
                    ).shape
                    Surface(
                        color = MaterialTheme.colorScheme.surfaceContainerLow,
                        shape = shape,
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Box(modifier = Modifier.padding(horizontal = 16.dp, vertical = 12.dp)) {
                            BloomTreeNodeById(id = cid, store = store)
                        }
                    }
                }
                if (!footer.isNullOrEmpty()) {
                    item(key = "${childNode.id}:footer", contentType = "sectionFooter") {
                        Text(
                            text = footer,
                            style = MaterialTheme.typography.bodySmall,
                            color = MaterialTheme.colorScheme.onSurfaceVariant,
                            modifier = Modifier.padding(horizontal = 8.dp),
                        )
                    }
                }
            } else {
                item(key = childId, contentType = store.contentShape(childId)) {
                    BloomTreeNodeById(id = childId, store = store)
                }
            }
        }
    }
}

private data class PrefetchRequest(val url: String, val widthPx: Int?, val heightPx: Int?)

private suspend fun prefetchUpcomingImages(
    context: android.content.Context,
    store: BloomTreeStore,
    itemIds: List<String>,
    lastVisibleIndex: Int,
) {
    if (itemIds.isEmpty()) return
    val urls = ArrayList<PrefetchRequest>(4)
    val start = (lastVisibleIndex + 1).coerceAtLeast(0)
    val end = (lastVisibleIndex + 5).coerceAtMost(itemIds.lastIndex)
    if (start > end) return

    // Request the size the asyncImage itself will request (its width/height
    // in pixels, or none), so the prefetched decode is a cache hit.
    val density = context.resources.displayMetrics.density
    fun px(node: BloomTreeNode, key: String): Int? =
        (node.props[key] as? Number)?.toDouble()?.takeIf { it >= 0 }?.let { (it * density).roundToInt() }

    fun collectUrls(id: String, depth: Int) {
        if (depth > 3 || urls.size >= 4) return
        val n = store.nodeOrNull(id) ?: return
        if (n.type == "asyncImage") {
            val u = n.string("url")
            if (u.startsWith("http")) urls.add(PrefetchRequest(u, px(n, "width"), px(n, "height")))
        }
        for (cid in n.childIds) collectUrls(cid, depth + 1)
        for (sid in n.slotIds.values) collectUrls(sid, depth + 1)
    }

    Snapshot.withoutReadObservation { for (i in start..end) collectUrls(itemIds[i], 0) }
    if (urls.isNotEmpty()) {
        withContext(Dispatchers.IO) {
            urls.map { r -> async { BloomImageLoader.load(context, r.url, null, r.widthPx, r.heightPx) } }.awaitAll()
        }
    }
}

@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
private fun BloomTreeSection(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val title = node.nullableString("title")
    val footer = node.nullableString("footer")
    Column(
        modifier = modifier.fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        if (!title.isNullOrEmpty()) {
            Text(
                text = title,
                style = MaterialTheme.typography.labelLarge,
                color = MaterialTheme.colorScheme.primary,
                modifier = Modifier.padding(horizontal = 8.dp, vertical = 2.dp),
            )
        }
        Column(
            modifier = Modifier.fillMaxWidth(),
            verticalArrangement = Arrangement.spacedBy(ListItemDefaults.SegmentedGap),
        ) {
            node.childIds.forEachIndexed { index, childId ->
                val shape = ListItemDefaults.segmentedShapes(
                    index = index,
                    count = node.childIds.size,
                ).shape
                Surface(
                    color = MaterialTheme.colorScheme.surfaceContainerLow,
                    shape = shape,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Box(modifier = Modifier.padding(horizontal = 16.dp, vertical = 12.dp)) {
                        BloomTreeNodeById(id = childId, store = store)
                    }
                }
            }
        }
        if (!footer.isNullOrEmpty()) {
            Text(
                text = footer,
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.padding(horizontal = 8.dp),
            )
        }
    }
}

@Composable
internal fun bloomTextStyle(style: String): TextStyle = when (style) {
    "largeTitle" -> MaterialTheme.typography.displaySmall
    "title" -> MaterialTheme.typography.headlineMedium
    "title2" -> MaterialTheme.typography.headlineSmall
    "title3" -> MaterialTheme.typography.titleLarge
    "headline" -> MaterialTheme.typography.titleMedium
    "subheadline" -> MaterialTheme.typography.titleSmall
    "callout" -> MaterialTheme.typography.bodyMedium
    "footnote" -> MaterialTheme.typography.labelMedium
    "caption" -> MaterialTheme.typography.bodySmall
    "caption2" -> MaterialTheme.typography.labelSmall
    else -> MaterialTheme.typography.bodyLarge
}

/**
 * Whether the node (looking through single-content wrappers such as padding,
 * glass or effects) is a frame that expands to the available width.
 */
internal fun bloomExpandsWidth(id: String, store: BloomTreeStore, depth: Int = 0): Boolean {
    if (depth > 16) return false
    val node = store.nodeOrNull(id) ?: return false
    if (node.type == "frame") return node.bool("expandWidth")
    val content = node.slotIds["content"] ?: return false
    if (node.childIds.isNotEmpty() || node.slotIds.size != 1) return false
    return bloomExpandsWidth(content, store, depth + 1)
}

/**
 * A lazy item's content type: its node type plus the types of its children
 * and grandchildren, for example `column[image,text,row[symbol,text]]`.
 * Lazy lists reuse item compositions only between items of the same content
 * type, so cards with different layouts must not share one, while items of
 * the same layout should.
 */
internal fun BloomTreeStore.contentShape(id: String): String? =
    // Lazy lists query content types during measure. Reading node state there
    // would make an edit inside any row re-measure the list, so the shape is
    // read without observation and cached until the item's own node changes.
    // A type change deeper in the row can leave the cached shape stale; that
    // only costs composition reuse, never correctness.
    Snapshot.withoutReadObservation {
        val node = nodeOrNull(id) ?: return@withoutReadObservation null
        val cached = shapeCache[id]
        if (cached != null && cached.first === node) {
            cached.second
        } else {
            val shape = buildString { appendShape(this@contentShape, node, depth = 0) }
            shapeCache[id] = node to shape
            shape
        }
    }

private fun StringBuilder.appendShape(store: BloomTreeStore, node: BloomTreeNode, depth: Int) {
    append(node.type)
    if (depth == 2) return
    val ids = node.childIds.take(12)
    if (ids.isNotEmpty()) {
        append('[')
        ids.forEachIndexed { index, childId ->
            if (index > 0) append(',')
            val child = store.nodeOrNull(childId)
            if (child == null) append('?') else appendShape(store, child, depth + 1)
        }
        if (node.childIds.size > ids.size) append(",+")
        append(']')
    }
    if (node.slotIds.isNotEmpty()) {
        append('{')
        node.slotIds.entries.forEachIndexed { index, (slot, slotId) ->
            if (index > 0) append(',')
            append(slot).append(':')
            val child = store.nodeOrNull(slotId)
            if (child == null) append('?') else appendShape(store, child, depth + 1)
        }
        append('}')
    }
}

