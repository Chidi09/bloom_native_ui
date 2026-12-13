package dev.bloom.nativeui

import androidx.activity.setViewTreeOnBackPressedDispatcherOwner
import androidx.activity.OnBackPressedDispatcherOwner
import androidx.activity.OnBackPressedDispatcher
import android.content.ContextWrapper
import android.app.Activity
import android.content.Context
import android.content.res.Configuration
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.View
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.ExperimentalMaterial3ExpressiveApi
import androidx.compose.material3.MaterialExpressiveTheme
import androidx.compose.material3.MotionScheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.dynamicDarkColorScheme
import androidx.compose.material3.dynamicLightColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.MutableIntState
import androidx.compose.runtime.MutableState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshots.Snapshot
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.ComposeView
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.ViewCompositionStrategy
import androidx.compose.ui.platform.createLifecycleAwareWindowRecomposer
import androidx.compose.ui.unit.LayoutDirection
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.LifecycleRegistry
import androidx.lifecycle.ViewModelStore
import androidx.lifecycle.ViewModelStoreOwner
import androidx.lifecycle.setViewTreeLifecycleOwner
import androidx.lifecycle.setViewTreeViewModelStoreOwner
import androidx.savedstate.SavedStateRegistry
import androidx.savedstate.SavedStateRegistryController
import androidx.savedstate.SavedStateRegistryOwner
import androidx.savedstate.setViewTreeSavedStateRegistryOwner
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.util.Locale

@Immutable
internal data class BloomTreeNode(
    val id: String,
    val type: String,
    val props: Map<String, Any?>,
    val childIds: List<String>,
    val slotIds: Map<String, String>,
) {
    fun string(key: String, fallback: String = ""): String =
        props[key] as? String ?: fallback

    fun nullableString(key: String): String? = props[key] as? String

    fun bool(key: String, fallback: Boolean = false): Boolean =
        props[key] as? Boolean ?: fallback

    fun double(key: String, fallback: Double = 0.0): Double {
        val raw = when (val v = props[key]) {
            is Int -> v.toDouble()
            is Long -> v.toDouble()
            is Float -> v.toDouble()
            is Double -> v
            else -> fallback
        }
        return if (raw.isFinite()) raw else fallback
    }

    fun int(key: String, fallback: Int = 0): Int = when (val v = props[key]) {
        is Int -> v
        is Long -> v.toInt()
        is Double -> v.toInt()
        else -> fallback
    }

    fun color(key: String): Color? {
        val argb = when (val v = props[key]) {
            is Int -> v.toLong() and 0xFFFFFFFFL
            is Long -> v and 0xFFFFFFFFL
            else -> return null
        }
        return Color(argb.toInt())
    }

    fun stringList(key: String): List<String> =
        (props[key] as? List<*>)?.filterIsInstance<String>() ?: emptyList()

    fun mapList(key: String): List<Map<String, Any?>> =
        (props[key] as? List<*>)?.mapNotNull { it.asStringKeyMapOrNull() } ?: emptyList()

    fun map(key: String): Map<String, Any?>? = props[key].asStringKeyMapOrNull()
}

/**
 * Fine-grained reactive store for native_tree nodes.
 * Mutations occur inside [Snapshot.withMutableSnapshot] and only update nodes
 * whose structural equality changed, yielding O(changed nodes) Compose recomposition.
 *
 * The id tables are plain maps, not snapshot state maps: reading one key of a
 * snapshot map subscribes the reader to writes of every key, so adding a row
 * would invalidate every other row. Each entry is its own snapshot state
 * instead, and a node appears or disappears through its parent's childIds or
 * slotIds, which are state. All reads and writes happen on the main thread.
 */
internal class BloomTreeStore(initialProps: Map<String, Any?> = emptyMap()) {
    private val nodeStates = HashMap<String, MutableState<BloomTreeNode>>()
    private val ackStates = HashMap<String, MutableIntState>()

    /** Lazy item content shapes, keyed by id with the node they were built from. */
    internal val shapeCache = HashMap<String, Pair<BloomTreeNode, String>>()
    private val localSequences = HashMap<String, Int>()

    var rootId by mutableStateOf("root")
    var layoutDirectionProp by mutableStateOf(initialProps["layoutDirection"] as? String)
    var localeProp by mutableStateOf(initialProps["locale"] as? String)

    var emitCallback: (String, Any?) -> Unit = { _, _ -> }

    init {
        if (initialProps.isNotEmpty()) {
            applyFullTree(initialProps)
        }
    }

    fun nodeState(id: String): MutableState<BloomTreeNode>? = nodeStates[id]

    fun nodeOrNull(id: String): BloomTreeNode? = nodeStates[id]?.value

    /**
     * The latest revision Dart acknowledged for [id]. The state is created on
     * first read, so a reader recomposes when the first acknowledgement
     * (0 to 1) arrives.
     */
    fun acknowledged(id: String): Int =
        ackStates.getOrPut(id) { mutableIntStateOf(0) }.intValue

    fun emitTreeEvent(id: String, name: String, value: Any? = null): Int {
        val revision = (localSequences[id] ?: 0) + 1
        localSequences[id] = revision
        emitCallback(
            "event",
            mapOf(
                "id" to id,
                "name" to name,
                "value" to value,
                "revision" to revision,
            ),
        )
        return revision
    }

    fun emitSystemUi(
        id: String,
        active: Boolean,
        visible: Boolean? = null,
        homeIndicatorAutoHidden: Boolean? = null,
    ) {
        val payload = HashMap<String, Any?>(4)
        payload["id"] = id
        payload["active"] = active
        if (visible != null) payload["visible"] = visible
        if (homeIndicatorAutoHidden != null) {
            payload["homeIndicatorAutoHidden"] = homeIndicatorAutoHidden
        }
        emitCallback("systemUi", payload)
    }

    fun applyFullTree(props: Map<String, Any?>) {
        Snapshot.withMutableSnapshot {
            layoutDirectionProp = props["layoutDirection"] as? String
            localeProp = props["locale"] as? String
            val ackRaw = props["acknowledged"] as? Map<*, *>
            val visited = HashSet<String>()

            fun visit(raw: Map<String, Any?>) {
                val id = raw["id"] as? String ?: "root"
                val type = raw["type"] as? String ?: "empty"
                val nodeProps = raw["props"].asStringKeyMap()
                val rawChildren = raw["children"] as? List<*> ?: emptyList<Any?>()
                val childIds = ArrayList<String>(rawChildren.size)
                for (childAny in rawChildren) {
                    val childMap = childAny.asStringKeyMapOrNull() ?: continue
                    val childId = childMap["id"] as? String ?: continue
                    childIds.add(childId)
                    visit(childMap)
                }
                val rawSlots = raw["slots"] as? Map<*, *> ?: emptyMap<Any?, Any?>()
                val slotIds = LinkedHashMap<String, String>(rawSlots.size)
                for ((slotKey, slotVal) in rawSlots) {
                    val keyStr = slotKey as? String ?: continue
                    val slotMap = slotVal.asStringKeyMapOrNull() ?: continue
                    val slotId = slotMap["id"] as? String ?: continue
                    slotIds[keyStr] = slotId
                    visit(slotMap)
                }

                visited.add(id)
                val nextNode = BloomTreeNode(
                    id = id,
                    type = type,
                    props = nodeProps,
                    childIds = childIds,
                    slotIds = slotIds,
                )
                val existing = nodeStates[id]
                if (existing == null) {
                    nodeStates[id] = mutableStateOf(nextNode)
                } else if (existing.value != nextNode) {
                    existing.value = nextNode
                }

                val ackVal = (ackRaw?.get(id) as? Number)?.toInt() ?: 0
                val existingAck = ackStates[id]
                if (existingAck == null) {
                    if (ackVal != 0) ackStates[id] = mutableIntStateOf(ackVal)
                } else if (existingAck.intValue != ackVal) {
                    existingAck.intValue = ackVal
                }
            }

            val rootMap = props["root"].asStringKeyMapOrNull()
            if (rootMap != null) {
                rootId = rootMap["id"] as? String ?: "root"
                visit(rootMap)
            }

            val staleIds = nodeStates.keys.filter { !visited.contains(it) }
            for (stale in staleIds) {
                nodeStates.remove(stale)
                ackStates.remove(stale)
                shapeCache.remove(stale)
            }
        }
    }

    fun applyPatch(patch: Map<String, Any?>) {
        Snapshot.withMutableSnapshot {
            (patch["rootId"] as? String)?.let { rootId = it }
            if (patch.containsKey("layoutDirection")) {
                layoutDirectionProp = patch["layoutDirection"] as? String
            }
            if (patch.containsKey("locale")) {
                val nextLoc = patch["locale"] as? String
                localeProp = if (nextLoc.isNullOrEmpty()) null else nextLoc
            }

            val ackDelta = patch["acknowledged"] as? Map<*, *>
            if (ackDelta != null) {
                for ((k, v) in ackDelta) {
                    val id = k as? String ?: continue
                    val rev = (v as? Number)?.toInt() ?: continue
                    val existingAck = ackStates[id]
                    if (existingAck == null) {
                        ackStates[id] = mutableIntStateOf(rev)
                    } else if (existingAck.intValue != rev) {
                        existingAck.intValue = rev
                    }
                }
            }

            val removed = patch["removed"] as? List<*>
            if (removed != null) {
                for (idAny in removed) {
                    val id = idAny as? String ?: continue
                    nodeStates.remove(id)
                    ackStates.remove(id)
                    shapeCache.remove(id)
                }
            }

            val updated = patch["updated"] as? Map<*, *>
            if (updated != null) {
                for ((idAny, flatAny) in updated) {
                    val id = idAny as? String ?: continue
                    val flat = flatAny.asStringKeyMapOrNull() ?: continue
                    val type = flat["type"] as? String ?: "empty"
                    val props = flat["props"].asStringKeyMap()
                    val childIds = (flat["childIds"] as? List<*>)?.filterIsInstance<String>() ?: emptyList()
                    val rawSlotIds = flat["slotIds"] as? Map<*, *> ?: emptyMap<Any?, Any?>()
                    val slotIds = LinkedHashMap<String, String>(rawSlotIds.size)
                    for ((sk, sv) in rawSlotIds) {
                        if (sk is String && sv is String) slotIds[sk] = sv
                    }
                    val nextNode = BloomTreeNode(
                        id = id,
                        type = type,
                        props = props,
                        childIds = childIds,
                        slotIds = slotIds,
                    )
                    val existing = nodeStates[id]
                    if (existing == null) {
                        nodeStates[id] = mutableStateOf(nextNode)
                    } else if (existing.value != nextNode) {
                        existing.value = nextNode
                    }
                }
            }
        }
    }
}

internal class BloomPropsState(
    initialProps: Map<String, Any?>,
    val isTreeHost: Boolean,
    val emit: (String, Any?) -> Unit,
) {
    var props by mutableStateOf(initialProps)
    val treeStore = BloomTreeStore(if (isTreeHost) initialProps else emptyMap()).apply {
        emitCallback = emit
    }

    fun updateFull(newProps: Map<String, Any?>) {
        if (isTreeHost) {
            treeStore.applyFullTree(newProps)
        } else {
            props = newProps
        }
    }

    fun applyPatch(patch: Map<String, Any?>) {
        if (isTreeHost) {
            treeStore.applyPatch(patch)
        }
    }
}

internal val LocalBloomHostContext = staticCompositionLocalOf<Context?> { null }

internal class BloomViewFactory(
    private val messenger: BinaryMessenger,
    private val viewType: String,
    private val content: @Composable (BloomPropsState) -> Unit,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val initialProps = args.asStringKeyMap()
        return ComposeHostedView(
            context = context,
            messenger = messenger,
            viewType = viewType,
            viewId = viewId,
            initialProps = initialProps,
            content = content,
        )
    }
}

internal class ComposeHostedView(
    context: Context,
    messenger: BinaryMessenger,
    viewType: String,
    viewId: Int,
    initialProps: Map<String, Any?>,
    content: @Composable (BloomPropsState) -> Unit,
) : PlatformView {
    private val channel = MethodChannel(
        messenger,
        "dev.bloom.views/${viewType}_$viewId",
    )
    private val owner = HostedOwner()
    private val mainHandler = Handler(Looper.getMainLooper())
    private val state = BloomPropsState(
        initialProps = initialProps,
        isTreeHost = viewType == "dev.bloom.native_ui/native_tree",
    ) { name, payload ->
        if (Looper.myLooper() == Looper.getMainLooper()) {
            channel.invokeMethod(name, payload)
        } else {
            mainHandler.post { channel.invokeMethod(name, payload) }
        }
    }
    private val composeView = ComposeView(context)
    private val recomposer = composeView.createLifecycleAwareWindowRecomposer(
        lifecycle = owner.lifecycle,
    )

    /**
     * The host activity's lifecycle (FlutterActivity and ComponentActivity are
     * both LifecycleOwners). Mirroring it pauses the recomposer's frame clock
     * while the app is in the background, so animations stop ticking.
     */
    private val hostLifecycle = (context.findActivity() as? LifecycleOwner)?.lifecycle
    private val hostObserver = LifecycleEventObserver { _, event ->
        if (event != Lifecycle.Event.ON_DESTROY) owner.follow(event.targetState)
    }

    init {
        if (hostLifecycle != null) {
            owner.follow(hostLifecycle.currentState)
            hostLifecycle.addObserver(hostObserver)
        } else {
            owner.start()
        }
        // A ComponentActivity host (FlutterFragmentActivity) already owns the
        // real dispatcher: use it. Only a plain FlutterActivity needs ours.
        val activity = context.findActivity()
        if (activity is OnBackPressedDispatcherOwner) {
            composeView.setViewTreeOnBackPressedDispatcherOwner(activity)
        } else {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && activity != null) {
                owner.onBackPressedDispatcher.setOnBackInvokedDispatcher(activity.onBackInvokedDispatcher)
            }
            composeView.setViewTreeOnBackPressedDispatcherOwner(owner)
        }
        composeView.setViewTreeLifecycleOwner(owner)
        composeView.setViewTreeSavedStateRegistryOwner(owner)
        composeView.setViewTreeViewModelStoreOwner(owner)
        composeView.setParentCompositionContext(recomposer)
        composeView.setBackgroundColor(android.graphics.Color.TRANSPARENT)
        composeView.setViewCompositionStrategy(
            ViewCompositionStrategy.DisposeOnDetachedFromWindowOrReleasedFromPool,
        )
        composeView.setContent {
            BloomHostedTheme(context = context, state = state) {
                content(state)
            }
        }
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "updateProps" -> {
                    state.updateFull(call.arguments.asStringKeyMap())
                    result.success(null)
                }
                "patchTree" -> {
                    state.applyPatch(call.arguments.asStringKeyMap())
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun getView(): View = composeView

    override fun dispose() {
        hostLifecycle?.removeObserver(hostObserver)
        channel.setMethodCallHandler(null)
        recomposer.cancel()
        owner.destroy()
    }
}

@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
private fun BloomHostedTheme(
    context: Context,
    state: BloomPropsState,
    content: @Composable () -> Unit,
) {
    val darkTheme = isSystemInDarkTheme()
    val baseConfig = LocalConfiguration.current
    // Keyed on the configuration too: a wallpaper color change arrives as a
    // configuration change and must refresh the dynamic scheme.
    val colorScheme = remember(darkTheme, context, baseConfig) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (darkTheme) dynamicDarkColorScheme(context) else dynamicLightColorScheme(context)
        } else if (darkTheme) {
            darkColorScheme()
        } else {
            lightColorScheme()
        }
    }

    val dirString = if (state.isTreeHost) {
        state.treeStore.layoutDirectionProp
    } else {
        state.props["layoutDirection"] as? String
    }
    val layoutDirection = when (dirString) {
        "rtl" -> LayoutDirection.Rtl
        "ltr" -> LayoutDirection.Ltr
        else -> LocalLayoutDirection.current
    }

    val localeTag = if (state.isTreeHost) {
        state.treeStore.localeProp
    } else {
        state.props["locale"] as? String
    }
    val effectiveConfig = remember(baseConfig, localeTag) {
        if (!localeTag.isNullOrEmpty()) {
            Configuration(baseConfig).apply {
                setLocale(Locale.forLanguageTag(localeTag))
            }
        } else {
            baseConfig
        }
    }

    val reduceMotion = remember(context) { isReduceMotionEnabled(context) }

    CompositionLocalProvider(
        LocalLayoutDirection provides layoutDirection,
        LocalConfiguration provides effectiveConfig,
        LocalBloomHostContext provides context,
        LocalBloomReduceMotion provides reduceMotion,
    ) {
        MaterialExpressiveTheme(
            colorScheme = colorScheme,
            motionScheme = MotionScheme.expressive(),
            content = content,
        )
    }
}

internal fun Any?.asStringKeyMap(): Map<String, Any?> {
    val map = this as? Map<*, *> ?: return emptyMap()
    return map.entries.mapNotNull { (key, value) ->
        (key as? String)?.let { it to value }
    }.toMap()
}

internal fun Any?.asStringKeyMapOrNull(): Map<String, Any?>? {
    val map = this as? Map<*, *> ?: return null
    return map.entries.mapNotNull { (key, value) ->
        (key as? String)?.let { it to value }
    }.toMap()
}

private class HostedOwner : LifecycleOwner, SavedStateRegistryOwner,
    ViewModelStoreOwner, OnBackPressedDispatcherOwner {
    /**
     * FlutterActivity is not a ComponentActivity, so nothing above this view
     * provides a dispatcher and Compose's BackHandler would throw. With no
     * enabled callback the dispatcher stays unregistered and Flutter handles
     * back as usual.
     */
    override val onBackPressedDispatcher = OnBackPressedDispatcher(null)
    private val lifecycleRegistry = LifecycleRegistry(this)
    private val savedStateController = SavedStateRegistryController.create(this)
    override val viewModelStore = ViewModelStore()

    override val lifecycle: Lifecycle
        get() = lifecycleRegistry

    override val savedStateRegistry: SavedStateRegistry
        get() = savedStateController.savedStateRegistry

    init {
        savedStateController.performAttach()
        savedStateController.performRestore(null)
    }

    fun start() {
        lifecycleRegistry.handleLifecycleEvent(Lifecycle.Event.ON_CREATE)
        lifecycleRegistry.handleLifecycleEvent(Lifecycle.Event.ON_START)
        lifecycleRegistry.handleLifecycleEvent(Lifecycle.Event.ON_RESUME)
    }

    /** Moves to the host's state, never below CREATED and never after destroy. */
    fun follow(hostState: Lifecycle.State) {
        if (lifecycleRegistry.currentState == Lifecycle.State.DESTROYED) return
        lifecycleRegistry.currentState = maxOf(hostState, Lifecycle.State.CREATED)
    }

    fun destroy() {
        // The registry dispatches the pause and stop events still owed, from
        // whatever state the host left it in.
        if (lifecycleRegistry.currentState == Lifecycle.State.INITIALIZED) {
            lifecycleRegistry.currentState = Lifecycle.State.CREATED
        }
        lifecycleRegistry.currentState = Lifecycle.State.DESTROYED
        viewModelStore.clear()
    }
}

private tailrec fun Context.findActivity(): Activity? = when (this) {
    is Activity -> this
    is ContextWrapper -> baseContext.findActivity()
    else -> null
}
