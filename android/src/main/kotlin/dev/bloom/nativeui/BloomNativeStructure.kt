package dev.bloom.nativeui

import androidx.activity.compose.PredictiveBackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.animation.core.AnimationVector1D
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.State
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.layout.Layout
import androidx.compose.runtime.saveable.SaveableStateHolder
import androidx.compose.runtime.key
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Badge
import androidx.compose.material3.BadgedBox
import androidx.compose.material3.DockedSearchBar
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ExperimentalMaterial3ExpressiveApi
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FloatingToolbarDefaults
import androidx.compose.material3.HorizontalFloatingToolbar
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LargeTopAppBar
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.NavigationRail
import androidx.compose.material3.NavigationRailItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SearchBarDefaults
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.ToggleButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.adaptive.currentWindowAdaptiveInfo
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.window.core.layout.WindowSizeClass
import kotlin.coroutines.cancellation.CancellationException

@Composable
internal fun bloomNavigationView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier = Modifier,
): Unit? = when (node.type) {
    "navigation" -> BloomNavigationScaffold(node, store, modifier)
    "navigationStack" -> BloomNavigationStackView(node, store, modifier)
    "navigationLink" -> BloomNavigationLinkView(node, store, modifier)
    "tabs" -> BloomAdaptiveTabsView(node, store, modifier)
    "tab" -> BloomTreeSlot(node, "content", store, modifier)
    "tabSection", "toolbarGroup", "toolbarSpacer", "titleMenuItems" -> Unit
    "navigationSplitView" -> BloomNavigationSplitView(node, store, modifier)
    "presentation" -> BloomPresentationHost(node, store, modifier)
    "alert" -> BloomAlertHost(node, store, modifier)
    else -> null
}

@OptIn(ExperimentalMaterial3Api::class, ExperimentalMaterial3ExpressiveApi::class)
@Composable
private fun BloomNavigationScaffold(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val title = node.string("title")
    val subtitle = node.nullableString("subtitle")
    val largeTitle = node.bool("largeTitle", true)
    val toolbarHidden = node.string("toolbarVisibility") == "hidden"
    val hasSearch = node.props.containsKey("searchText")
    val barBackgroundHidden = node.string("toolbarBackgroundVisibility") == "hidden"
    val barColors = TopAppBarDefaults.topAppBarColors(
        containerColor = Color.Transparent,
        scrolledContainerColor = if (barBackgroundHidden) Color.Transparent else MaterialTheme.colorScheme.surfaceContainer,
    )
    val scrollBehavior = if (largeTitle) TopAppBarDefaults.exitUntilCollapsedScrollBehavior() else TopAppBarDefaults.pinnedScrollBehavior()
    var titleMenuExpanded by remember { mutableStateOf(false) }

    val titleBlock: @Composable () -> Unit = {
        Box {
            Column(
                modifier = if (node.slotIds.containsKey("titleMenu")) {
                    Modifier.clickable { titleMenuExpanded = true }
                } else Modifier,
            ) {
                Text(title)
                if (!subtitle.isNullOrEmpty()) {
                    Text(subtitle, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
            val titleMenuId = node.slotIds["titleMenu"]
            val titleMenuNode = titleMenuId?.let { store.nodeOrNull(it) }
            if (titleMenuNode != null) {
                DropdownMenu(expanded = titleMenuExpanded, onDismissRequest = { titleMenuExpanded = false }) {
                    BloomMenuChildren(titleMenuNode.childIds, store) { titleMenuExpanded = false }
                }
            }
        }
    }

    val actionsBlock: @Composable androidx.compose.foundation.layout.RowScope.() -> Unit = {
        if (node.slotIds.containsKey("trailing")) {
            BloomTreeSlot(node, "trailing", store)
        }
        for (cid in node.childIds) {
            val child = store.nodeOrNull(cid)
            if (child?.type == "toolbarGroup") {
                for (gcid in child.childIds) {
                    val gChild = store.nodeOrNull(gcid)
                    if (gChild?.type != "toolbarSpacer") BloomTreeNodeById(id = gcid, store = store)
                }
            }
        }
    }

    Scaffold(
        modifier = modifier.nestedScroll(scrollBehavior.nestedScrollConnection),
        containerColor = Color.Transparent,
        topBar = {
            if (!toolbarHidden) {
                Column {
                    if (largeTitle) {
                        LargeTopAppBar(
                            title = titleBlock,
                            navigationIcon = {
                                if (node.slotIds.containsKey("leading")) BloomTreeSlot(node, "leading", store)
                            },
                            actions = actionsBlock,
                            colors = barColors,
                            scrollBehavior = scrollBehavior,
                        )
                    } else {
                        TopAppBar(
                            title = titleBlock,
                            navigationIcon = {
                                if (node.slotIds.containsKey("leading")) BloomTreeSlot(node, "leading", store)
                            },
                            actions = actionsBlock,
                            colors = barColors,
                            scrollBehavior = scrollBehavior,
                        )
                    }
                    if (hasSearch) {
                        BloomIntegratedSearchBar(node, store)
                    }
                }
            }
        },
        bottomBar = {
            if (node.slotIds.containsKey("bottomBar")) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp, vertical = 10.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    HorizontalFloatingToolbar(
                        expanded = true,
                        colors = FloatingToolbarDefaults.standardFloatingToolbarColors(),
                    ) {
                        BloomTreeSlot(node, "bottomBar", store)
                    }
                }
            }
        },
    ) { innerPadding ->
        Box(modifier = Modifier.fillMaxSize().padding(innerPadding)) {
            CompositionLocalProvider(LocalBloomSafeAreaPadding provides innerPadding) {
                BloomTreeSlot(node, "content", store)
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun BloomIntegratedSearchBar(node: BloomTreeNode, store: BloomTreeStore) {
    val propQuery = node.string("searchText")
    var query by remember { mutableStateOf(propQuery) }
    var active by remember { mutableStateOf(node.bool("searchPresented")) }
    val scopes = node.mapList("searchScopes")
    var selectedScope by remember { mutableStateOf(node.nullableString("searchScope") ?: scopes.firstOrNull()?.get("id") as? String) }

    // Adopt Dart's text only once Dart has seen our latest edit, so a stale
    // echo cannot overwrite characters typed in the meantime.
    var queryRevision by remember { mutableIntStateOf(0) }
    val queryAck = store.acknowledged(node.id)
    LaunchedEffect(propQuery, queryAck) {
        if (queryAck >= queryRevision) query = propQuery
    }

    Column(modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 4.dp)) {
        DockedSearchBar(
            inputField = {
                SearchBarDefaults.InputField(
                    query = query,
                    onQueryChange = {
                        query = it
                        queryRevision = store.emitTreeEvent(node.id, "search", it)
                    },
                    onSearch = {
                        store.emitTreeEvent(node.id, "searchSubmit", query)
                        active = false
                    },
                    expanded = active,
                    onExpandedChange = {
                        active = it
                        store.emitTreeEvent(node.id, "searchPresented", it)
                        if (!it) store.emitTreeEvent(node.id, "searchCancelled", null)
                    },
                    placeholder = { Text(node.string("searchPrompt", "Search")) },
                    leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = null) },
                    trailingIcon = {
                        if (query.isNotEmpty() || active) {
                            IconButton(
                                onClick = {
                                    query = ""
                                    active = false
                                    queryRevision = store.emitTreeEvent(node.id, "search", "")
                                    store.emitTreeEvent(node.id, "searchCancelled", null)
                                },
                            ) { Icon(Icons.Rounded.Close, contentDescription = "Clear") }
                        }
                    },
                )
            },
            expanded = active && (node.slotIds.containsKey("searchSuggestions") || scopes.isNotEmpty()),
            onExpandedChange = { active = it },
            modifier = Modifier.fillMaxWidth(),
        ) {
            if (scopes.isNotEmpty()) {
                Row(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    modifier = Modifier.padding(horizontal = 12.dp, vertical = 6.dp),
                ) {
                    for (scope in scopes) {
                        val sid = scope["id"] as? String ?: continue
                        val label = scope["label"] as? String ?: sid
                        FilterChip(
                            selected = selectedScope == sid,
                            onClick = {
                                selectedScope = sid
                                store.emitTreeEvent(node.id, "searchScope", sid)
                            },
                            label = { Text(label) },
                        )
                    }
                }
            }
            if (node.slotIds.containsKey("searchSuggestions")) {
                BloomTreeSlot(node, "searchSuggestions", store)
            }
        }
    }
}

@Composable
private fun BloomNavigationStackView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val path = node.stringList("path")
    val reduceMotion = LocalBloomReduceMotion.current
    val view = LocalView.current
    var backProgress by remember { mutableFloatStateOf(0f) }
    var backFromLeft by remember { mutableStateOf(true) }
    var previousDepth by remember { mutableIntStateOf(path.size) }
    val isPushing = path.size >= previousDepth
    LaunchedEffect(path.size) { previousDepth = path.size }

    PredictiveBackHandler(enabled = path.isNotEmpty() && LocalBloomTabActive.current.value) { events ->
        try {
            events.collect { backEvent ->
                backProgress = backEvent.progress
                backFromLeft = backEvent.swipeEdge == 0
            }
            backProgress = 0f
            BloomHaptics.tick(view)
            store.emitTreeEvent(node.id, "path", path.dropLast(1))
        } catch (e: CancellationException) {
            backProgress = 0f
            throw e
        }
    }

    AnimatedContent(
        targetState = path.lastOrNull(),
        transitionSpec = {
            if (reduceMotion) {
                fadeIn(snap()) togetherWith fadeOut(snap())
            } else if (isPushing) {
                (slideInHorizontally(BloomMotion.spatial(false)) { it } + fadeIn(tween(180))) togetherWith
                    (slideOutHorizontally(BloomMotion.spatial(false)) { -(it * 0.22f).toInt() } + fadeOut(tween(180)))
            } else {
                (slideInHorizontally(BloomMotion.spatial(false)) { -(it * 0.22f).toInt() } + fadeIn(tween(180))) togetherWith
                    (slideOutHorizontally(BloomMotion.spatial(false)) { it } + fadeOut(tween(180)))
            }
        },
        modifier = modifier
            .fillMaxSize()
            .graphicsLayer {
                if (backProgress > 0f && !reduceMotion) {
                    val scale = 1f - (backProgress * 0.08f)
                    scaleX = scale
                    scaleY = scale
                    val shift = (if (backFromLeft) 1f else -1f) * backProgress * 24f * density
                    translationX = shift
                    shape = RoundedCornerShape((backProgress * 28f).dp)
                    clip = true
                }
            },
        label = "navStack",
    ) { currentRoute ->
        // Pages are opaque, like iOS's system background, so the outgoing
        // page never shows through a transparent scaffold during a push.
        val pageBackground = Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background)
        if (currentRoute == null) {
            Box(modifier = pageBackground) { BloomTreeSlot(node, "root", store) }
        } else {
            Column(modifier = pageBackground) {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 4.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    IconButton(onClick = { store.emitTreeEvent(node.id, "path", path.dropLast(1)) }) {
                        Icon(Icons.AutoMirrored.Rounded.ArrowBack, contentDescription = "Back")
                    }
                    Text(currentRoute, style = MaterialTheme.typography.titleMedium)
                }
                Box(modifier = Modifier.weight(1f).fillMaxWidth()) {
                    BloomTreeSlot(node, "route:$currentRoute", store)
                }
            }
        }
    }
}

@Composable
private fun BloomNavigationLinkView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    var pushed by remember { mutableStateOf(false) }
    val reduceMotion = LocalBloomReduceMotion.current
    val view = LocalView.current
    var backProgress by remember { mutableFloatStateOf(0f) }

    PredictiveBackHandler(enabled = pushed && LocalBloomTabActive.current.value) { events ->
        try {
            events.collect { backProgress = it.progress }
            backProgress = 0f
            BloomHaptics.tick(view)
            pushed = false
        } catch (e: CancellationException) {
            backProgress = 0f
            throw e
        }
    }

    if (pushed) {
        Column(
            modifier = modifier
                .fillMaxSize()
                .graphicsLayer {
                    if (backProgress > 0f && !reduceMotion) {
                        val scale = 1f - (backProgress * 0.08f)
                        scaleX = scale
                        scaleY = scale
                        shape = RoundedCornerShape((backProgress * 28f).dp)
                        clip = true
                    }
                },
        ) {
            IconButton(onClick = { pushed = false }) {
                Icon(Icons.AutoMirrored.Rounded.ArrowBack, contentDescription = "Back")
            }
            Box(modifier = Modifier.weight(1f)) {
                BloomTreeSlot(node, "destination", store)
            }
        }
    } else {
        Box(modifier = modifier.clickable { pushed = true }) {
            BloomTreeSlot(node, "label", store)
        }
    }
}

@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
private fun BloomAdaptiveTabsView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val flatTabs = ArrayList<BloomTreeNode>()
    for (cid in node.childIds) {
        val child = store.nodeState(cid)?.value ?: continue
        if (child.type == "tab") {
            flatTabs.add(child)
        } else if (child.type == "tabSection") {
            for (tcid in child.childIds) {
                val tab = store.nodeState(tcid)?.value
                if (tab?.type == "tab") flatTabs.add(tab)
            }
        }
    }
    val propSelected = node.string("value")
    var localSelected by remember { mutableStateOf(propSelected) }
    var revision by remember { mutableIntStateOf(0) }
    val ack = store.acknowledged(node.id)
    LaunchedEffect(propSelected, ack) {
        if (ack >= revision) localSelected = propSelected
    }
    val view = LocalView.current
    val reduceMotion = LocalBloomReduceMotion.current

    val activeTab = flatTabs.firstOrNull { it.string("value") == localSelected } ?: flatTabs.firstOrNull()
    val hideBar = node.string("tabBarVisibility") == "hidden"
    val windowInfo = currentWindowAdaptiveInfo()
    val isExpanded = windowInfo.windowSizeClass.isWidthAtLeastBreakpoint(
        WindowSizeClass.WIDTH_DP_MEDIUM_LOWER_BOUND,
    )

    // Each tab's saveable state (scroll positions, lazy list state, text kept
    // with rememberSaveable) survives switching away and back. Tabs that leave
    // the tree drop their saved state. Declared before the hidden-bar branch so
    // hiding the bar keeps it.
    val tabStates = rememberSaveableStateHolder()
    val liveTabIds = flatTabs.map { it.id }
    val seenTabIds = remember { mutableSetOf<String>() }
    LaunchedEffect(liveTabIds) {
        val gone = seenTabIds - liveTabIds.toSet()
        gone.forEach(tabStates::removeState)
        seenTabIds.clear()
        seenTabIds.addAll(liveTabIds)
    }

    if (hideBar) {
        Box(modifier = modifier.fillMaxSize()) {
            if (activeTab != null) {
                tabStates.SaveableStateProvider(activeTab.id) {
                    BloomTreeSlot(activeTab, "content", store)
                }
            }
        }
        return
    }

    val selectTab: (String) -> Unit = { tabId ->
        if (localSelected != tabId) {
            BloomHaptics.tick(view)
            localSelected = tabId
            revision = store.emitTreeEvent(node.id, "select", tabId)
        }
    }

    if (isExpanded) {
        Row(modifier = modifier.fillMaxSize()) {
            NavigationRail {
                Spacer(Modifier.weight(1f))
                for (tab in flatTabs) {
                    val tabId = tab.string("value")
                    val badge = tab.int("badge", 0)
                    val icon = bloomIcon(tab.nullableString("icon")) ?: Icons.Rounded.Search
                    NavigationRailItem(
                        selected = tabId == activeTab?.string("value"),
                        onClick = { selectTab(tabId) },
                        icon = {
                            if (badge > 0) {
                                BadgedBox(badge = { Badge { Text("$badge") } }) {
                                    Icon(icon, contentDescription = tab.string("label"))
                                }
                            } else {
                                Icon(icon, contentDescription = tab.string("label"))
                            }
                        },
                        label = { Text(tab.string("label")) },
                    )
                }
                Spacer(Modifier.weight(1f))
            }
            Box(modifier = Modifier.weight(1f).fillMaxHeight()) {
                if (activeTab != null) {
                    BloomRetainedTabBodies(
                        activeTabId = activeTab.id,
                        liveTabIds = liveTabIds,
                        tabStates = tabStates,
                        reduceMotion = reduceMotion,
                        store = store,
                    )
                }
                if (node.slotIds.containsKey("bottomAccessory")) {
                    HorizontalFloatingToolbar(
                        expanded = true,
                        colors = FloatingToolbarDefaults.standardFloatingToolbarColors(),
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .navigationBarsPadding()
                            .padding(bottom = FloatingToolbarDefaults.ScreenOffset),
                    ) {
                        BloomTreeSlot(node, "bottomAccessory", store)
                    }
                }
            }
        }
        return
    }

    val searchTab = flatTabs.firstOrNull { it.string("role") == "search" }
    val mainTabs = if (searchTab != null) flatTabs.filter { it.id != searchTab.id } else flatTabs

    Box(modifier = modifier.fillMaxSize()) {
        CompositionLocalProvider(
            LocalBloomBottomBarInset provides if (node.slotIds.containsKey("bottomAccessory")) 172.dp else 104.dp,
        ) {
            if (activeTab != null) {
                BloomRetainedTabBodies(
                    activeTabId = activeTab.id,
                    liveTabIds = liveTabIds,
                    tabStates = tabStates,
                    reduceMotion = reduceMotion,
                    store = store,
                )
            }
        }

        Column(
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .navigationBarsPadding()
                .padding(horizontal = 16.dp, vertical = 14.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
          if (node.string("androidTabBarStyle", "capsule") != "floatingToolbar") {
            if (node.slotIds.containsKey("bottomAccessory")) {
                BloomCapsuleSurface {
                    Box(modifier = Modifier.padding(horizontal = 20.dp, vertical = 6.dp)) {
                        BloomTreeSlot(node, "bottomAccessory", store)
                    }
                }
            }
            Row(
                horizontalArrangement = Arrangement.spacedBy(10.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                if (mainTabs.isNotEmpty()) {
                    BloomCapsuleTabBar(
                        tabs = mainTabs,
                        selectedValue = activeTab?.string("value"),
                        onSelect = selectTab,
                    )
                }
                if (searchTab != null) {
                    val searchId = searchTab.string("value")
                    BloomCapsuleCircleButton(
                        tab = searchTab,
                        selected = activeTab?.string("value") == searchId,
                        onClick = { selectTab(searchId) },
                    )
                }
            }
          } else {
            if (node.slotIds.containsKey("bottomAccessory")) {
                HorizontalFloatingToolbar(
                    expanded = true,
                    colors = FloatingToolbarDefaults.standardFloatingToolbarColors(),
                ) {
                    BloomTreeSlot(node, "bottomAccessory", store)
                }
            }

            val toolbarContent: @Composable androidx.compose.foundation.layout.RowScope.() -> Unit = {
                for (tab in mainTabs) {
                    val tabId = tab.string("value")
                    val selected = tabId == activeTab?.string("value")
                    val badge = tab.int("badge", 0)
                    val icon = bloomIcon(tab.nullableString("icon")) ?: Icons.Rounded.Search
                    val interactionSource = remember(tab.id) { MutableInteractionSource() }
                    ToggleButton(
                        checked = selected,
                        onCheckedChange = { selectTab(tabId) },
                        interactionSource = interactionSource,
                        modifier = Modifier.bloomPressScale(interactionSource = interactionSource),
                    ) {
                        if (badge > 0) {
                            BadgedBox(badge = { Badge { Text("$badge") } }) {
                                Icon(icon, contentDescription = null, modifier = Modifier.size(18.dp))
                            }
                        } else {
                            Icon(icon, contentDescription = null, modifier = Modifier.size(18.dp))
                        }
                        Spacer(Modifier.width(6.dp))
                        Text(
                            text = tab.string("label"),
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                }
            }

            if (searchTab != null) {
                val searchId = searchTab.string("value")
                HorizontalFloatingToolbar(
                    expanded = true,
                    colors = FloatingToolbarDefaults.standardFloatingToolbarColors(),
                    floatingActionButton = {
                        FloatingToolbarDefaults.StandardFloatingActionButton(
                            onClick = { selectTab(searchId) },
                        ) {
                            Icon(
                                bloomIcon(searchTab.nullableString("icon")) ?: Icons.Rounded.Search,
                                contentDescription = searchTab.string("label", "Search"),
                            )
                        }
                    },
                    content = toolbarContent,
                )
            } else if (mainTabs.isNotEmpty()) {
                HorizontalFloatingToolbar(
                    expanded = true,
                    colors = FloatingToolbarDefaults.standardFloatingToolbarColors(),
                    content = toolbarContent,
                )
            }
          }
        }
    }
}

@Composable
private fun BloomNavigationSplitView(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    val windowInfo = currentWindowAdaptiveInfo()
    val isExpanded = windowInfo.windowSizeClass.isWidthAtLeastBreakpoint(
        WindowSizeClass.WIDTH_DP_MEDIUM_LOWER_BOUND,
    )
    val showInspector = node.bool("inspectorPresented") && node.slotIds.containsKey("inspector")

    if (isExpanded) {
        Row(modifier = modifier.fillMaxSize()) {
            Surface(
                color = MaterialTheme.colorScheme.surfaceContainerLow,
                modifier = Modifier.width(node.double("sidebarWidth", 260.0).dp).fillMaxHeight(),
            ) {
                BloomTreeSlot(node, "sidebar", store)
            }
            if (node.slotIds.containsKey("content")) {
                Box(modifier = Modifier.weight(0.45f).fillMaxHeight()) {
                    BloomTreeSlot(node, "content", store)
                }
            }
            Box(modifier = Modifier.weight(1f).fillMaxHeight()) {
                BloomTreeSlot(node, "detail", store)
            }
            if (showInspector) {
                Surface(
                    color = MaterialTheme.colorScheme.surfaceContainer,
                    modifier = Modifier.width(node.double("inspectorWidth", 280.0).dp).fillMaxHeight(),
                ) {
                    BloomTreeSlot(node, "inspector", store)
                }
            }
        }
    } else {
        Box(modifier = modifier.fillMaxSize()) {
            BloomTreeSlot(node, "detail", store)
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun BloomPresentationHost(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    Box(modifier = modifier) {
        BloomTreeSlot(node, "content", store)
    }
    if (!node.bool("presented")) return

    val style = node.string("style", "sheet")
    val dismissible = node.bool("dismissible", true)
    if (style == "fullScreen") {
        Dialog(
            onDismissRequest = { if (dismissible) store.emitTreeEvent(node.id, "dismiss", null) },
            properties = DialogProperties(usePlatformDefaultWidth = false),
        ) {
            Surface(modifier = Modifier.fillMaxSize()) {
                BloomTreeSlot(node, "presented", store)
            }
        }
    } else {
        val sheetState = rememberModalBottomSheetState(
            skipPartiallyExpanded = !node.bool("mediumDetent", true),
        )
        ModalBottomSheet(
            onDismissRequest = { if (dismissible) store.emitTreeEvent(node.id, "dismiss", null) },
            sheetState = sheetState,
            dragHandle = if (node.bool("showDragIndicator", true)) {
                { androidx.compose.material3.BottomSheetDefaults.DragHandle() }
            } else null,
            shape = RoundedCornerShape(
                topStart = node.double("cornerRadius", 28.0).dp,
                topEnd = node.double("cornerRadius", 28.0).dp,
            ),
            containerColor = node.color("backgroundColor") ?: MaterialTheme.colorScheme.surfaceContainerLow,
        ) {
            Box(modifier = Modifier.fillMaxWidth().padding(bottom = 24.dp)) {
                BloomTreeSlot(node, "presented", store)
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun BloomAlertHost(
    node: BloomTreeNode,
    store: BloomTreeStore,
    modifier: Modifier,
) {
    Box(modifier = modifier) {
        BloomTreeSlot(node, "content", store)
    }
    if (!node.bool("presented")) return

    val title = node.string("title")
    val message = node.nullableString("message")
    if (node.bool("confirmationDialog")) {
        ModalBottomSheet(onDismissRequest = { store.emitTreeEvent(node.id, "dismiss", null) }) {
            Column(modifier = Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(title, style = MaterialTheme.typography.titleMedium)
                if (!message.isNullOrEmpty()) Text(message, style = MaterialTheme.typography.bodyMedium)
                for (cid in node.childIds) {
                    val action = store.nodeOrNull(cid) ?: continue
                    val role = action.string("role", "normal")
                    TextButton(
                        onClick = {
                            store.emitTreeEvent(action.id, "press", null)
                            store.emitTreeEvent(node.id, "dismiss", null)
                        },
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Text(
                            action.string("label"),
                            color = if (role == "destructive") MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.primary,
                        )
                    }
                }
            }
        }
    } else {
        AlertDialog(
            onDismissRequest = { store.emitTreeEvent(node.id, "dismiss", null) },
            title = { Text(title) },
            text = if (!message.isNullOrEmpty()) {
                { Text(message) }
            } else null,
            confirmButton = {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    for (cid in node.childIds) {
                        val action = store.nodeOrNull(cid) ?: continue
                        val role = action.string("role", "normal")
                        TextButton(
                            onClick = {
                                store.emitTreeEvent(action.id, "press", null)
                                store.emitTreeEvent(node.id, "dismiss", null)
                            },
                        ) {
                            Text(
                                action.string("label"),
                                color = if (role == "destructive") MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.primary,
                            )
                        }
                    }
                }
            },
        )
    }
}

/**
 * Whether the enclosing tab body is showing. Hidden tabs stay composed, so
 * back handlers and media read it to stand down. A state object rather than a
 * plain value, so a tab switch recomposes only the code that reads it.
 */
internal val LocalBloomTabActive = staticCompositionLocalOf<State<Boolean>> { BloomAlwaysActive }
private val BloomAlwaysActive: State<Boolean> = mutableStateOf(true)

/**
 * Tab bodies that stay composed once visited, like UIKit's tab controller:
 * returning to a tab reuses its composition instead of rebuilding it. Only
 * the active tab is measured and placed, so hidden tabs neither draw nor take
 * input, and their semantics are cleared so TalkBack skips them. Tabs that
 * leave the tree are disposed.
 */
@Composable
private fun BloomRetainedTabBodies(
    activeTabId: String,
    liveTabIds: List<String>,
    tabStates: SaveableStateHolder,
    reduceMotion: Boolean,
    store: BloomTreeStore,
) {
    // Plain set, read only by this composition: the active id is added before
    // the list below is built from it.
    val visited = remember { LinkedHashSet<String>() }
    visited.retainAll(liveTabIds.toSet())
    visited.add(activeTabId)
    val ids = visited.toList()

    // Read through state, in layout and draw, so switching tabs relayouts and
    // redraws without recomposing the tab bodies.
    val activeId = rememberUpdatedState(activeTabId)
    val reduceMotionState = rememberUpdatedState(reduceMotion)

    // The fade starts in an effect, which runs after the switch may already
    // have drawn a frame. Until the effect has taken the new tab, its layer
    // reads 0 so that frame is blank rather than a flash at full opacity.
    val fade = remember { Animatable(1f) }
    val shownTabId = remember { mutableStateOf(activeTabId) }
    LaunchedEffect(activeTabId) {
        if (shownTabId.value == activeTabId) return@LaunchedEffect
        if (reduceMotion) {
            fade.snapTo(1f)
            shownTabId.value = activeTabId
        } else {
            fade.snapTo(0f)
            shownTabId.value = activeTabId
            fade.animateTo(1f, tween(140))
        }
    }

    Layout(
        content = {
            for (id in ids) {
                key(id) {
                    val active = remember(id) { derivedStateOf { activeId.value == id } }
                    BloomRetainedTab(
                        id = id,
                        active = active,
                        shownTabId = shownTabId,
                        reduceMotion = reduceMotionState,
                        fade = fade,
                        tabStates = tabStates,
                        store = store,
                    )
                }
            }
        },
    ) { measurables, constraints ->
        val placeable = measurables.getOrNull(ids.indexOf(activeId.value))?.measure(constraints)
        layout(placeable?.width ?: 0, placeable?.height ?: 0) {
            placeable?.place(0, 0)
        }
    }
}

@Composable
private fun BloomRetainedTab(
    id: String,
    active: State<Boolean>,
    shownTabId: State<String>,
    reduceMotion: State<Boolean>,
    fade: Animatable<Float, AnimationVector1D>,
    tabStates: SaveableStateHolder,
    store: BloomTreeStore,
) {
    Box(
        modifier = Modifier
            .graphicsLayer {
                alpha = when {
                    !active.value -> 0f
                    reduceMotion.value -> 1f
                    shownTabId.value != id -> 0f
                    else -> fade.value
                }
            }
            .then(if (active.value) Modifier else Modifier.clearAndSetSemantics { }),
    ) {
        val tabNode = store.nodeState(id)?.value
        if (tabNode != null) {
            CompositionLocalProvider(LocalBloomTabActive provides active) {
                tabStates.SaveableStateProvider(id) {
                    BloomTreeSlot(tabNode, "content", store)
                }
            }
        }
    }
}
