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
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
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
                    } else {
                        BloomTreeNodeById(id = childId, store = store)
                    }
                }
            }
        }
        "stack" -> {
            Box(modifier = modifier, contentAlignment = Alignment.Center) {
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
            Box(modifier = modifier.background(bg)) {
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
            val value = node.double("value", 1.0).toFloat().coerceIn(0f, 1f)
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
    val icon = BloomIconMapper.resolve(node.string("name")) ?: return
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
    val itemIds = if (contentNode != null && contentNode.type in setOf("column", "row", "lazyVStack", "lazyHStack")) {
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

    if (isHorizontal) {
        LazyRow(
            state = listState,
            flingBehavior = snapBehavior ?: androidx.compose.foundation.gestures.ScrollableDefaults.flingBehavior(),
            modifier = modifier,
        ) {
            items(itemIds, key = { it }) { cid ->
                BloomTreeNodeById(id = cid, store = store)
            }
        }
    } else {
        LazyColumn(
            state = listState,
            flingBehavior = snapBehavior ?: androidx.compose.foundation.gestures.ScrollableDefaults.flingBehavior(),
            modifier = modifier,
        ) {
            items(itemIds, key = { it }) { cid ->
                BloomTreeNodeById(id = cid, store = store)
            }
        }
    }
}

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
    LazyColumn(
        modifier = modifier.fillMaxWidth(),
        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(spacing),
    ) {
        items(node.childIds, key = { it }) { childId ->
            BloomTreeNodeById(id = childId, store = store)
        }
    }
}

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
        Card(
            shape = RoundedCornerShape(20.dp),
            colors = CardDefaults.cardColors(
                containerColor = MaterialTheme.colorScheme.surfaceContainerLow,
            ),
            modifier = Modifier.fillMaxWidth(),
        ) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp),
                verticalArrangement = Arrangement.spacedBy(2.dp),
            ) {
                node.childIds.forEachIndexed { index, childId ->
                    Surface(
                        color = MaterialTheme.colorScheme.surfaceContainerLowest,
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 6.dp, vertical = 2.dp),
                    ) {
                        Box(modifier = Modifier.padding(horizontal = 14.dp, vertical = 10.dp)) {
                            BloomTreeNodeById(id = childId, store = store)
                        }
                    }
                    if (index < node.childIds.lastIndex) {
                        Spacer(modifier = Modifier.height(1.dp))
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
