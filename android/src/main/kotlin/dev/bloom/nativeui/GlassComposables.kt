package dev.bloom.nativeui

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.spring
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

private const val PANEL = "dev.bloom.native_ui/glass_panel"
private const val BUTTON = "dev.bloom.native_ui/glass_button"
private const val TOGGLE = "dev.bloom.native_ui/glass_toggle"
private const val SEGMENTED = "dev.bloom.native_ui/glass_segmented"
private const val TAB_BAR = "dev.bloom.native_ui/glass_tab_bar"
private const val NATIVE_TREE = "dev.bloom.native_ui/native_tree"

private val panelContent: @Composable (BloomPropsState) -> Unit = { GlassPanel(it) }
private val buttonContent: @Composable (BloomPropsState) -> Unit = { GlassButton(it) }
private val toggleContent: @Composable (BloomPropsState) -> Unit = { GlassToggle(it) }
private val segmentedContent: @Composable (BloomPropsState) -> Unit = { GlassSegmented(it) }
private val tabBarContent: @Composable (BloomPropsState) -> Unit = { GlassTabBar(it) }
private val nativeTreeContent: @Composable (BloomPropsState) -> Unit = { BloomNativeTreeView(it) }

internal fun bloomContentFor(
    viewType: String,
): (@Composable (BloomPropsState) -> Unit)? = when (viewType) {
    PANEL -> panelContent
    BUTTON -> buttonContent
    TOGGLE -> toggleContent
    SEGMENTED -> segmentedContent
    TAB_BAR -> tabBarContent
    NATIVE_TREE -> nativeTreeContent
    else -> null
}

/**
 * Draws a hardware-accelerated translucent rounded surface inside the native
 * view's own bounds with an expressive specular rim.
 */
@Composable
internal fun Modifier.bloomGlass(cornerRadius: Dp, tint: Color?): Modifier =
    bloomGlass(RoundedCornerShape(cornerRadius), tint, "regular")

/**
 * Android's stand-in for Liquid Glass. `regular` is a mostly opaque frosted
 * surface; `clear` is a thin, see-through pane (a light wash, a top sheen and
 * a hairline rim) so color behind it stays visible, as Apple describes clear
 * glass. A tint is mixed by its own alpha.
 */
@Composable
internal fun Modifier.bloomGlass(shape: Shape, tint: Color?, material: String): Modifier {
    val clear = material == "clear"
    val base = MaterialTheme.colorScheme.surface.copy(alpha = if (clear) 0.16f else 0.78f)
    val fill = if (tint == null) base else {
        androidx.compose.ui.graphics.lerp(base, tint.copy(alpha = base.alpha), (tint.alpha * if (clear) 1f else 0.25f).coerceIn(0f, 1f))
    }
    val rim = if (clear) Color.White.copy(alpha = 0.28f) else MaterialTheme.colorScheme.outline.copy(alpha = 0.35f)
    return clip(shape)
        .background(fill)
        .background(
            Brush.verticalGradient(
                colors = listOf(Color.White.copy(alpha = if (clear) 0.14f else 0.22f), Color.Transparent),
            ),
        )
        .border(BorderStroke(1.dp, rim), shape)
}

@Composable
private fun GlassPanel(state: BloomPropsState) {
    val props = BloomProps(state.props)
    val title = props.string("title")
    val subtitle = props.string("subtitle")
    val icon = bloomIcon(props.string("icon"))
    val radius = props.double("cornerRadius", 24.0).toFloat().dp
    Row(
        modifier = Modifier.fillMaxSize().bloomGlass(radius, props.color("tint"))
            .padding(16.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        if (icon != null) {
            Icon(icon, contentDescription = null)
        }
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            if (title != null) {
                Text(title, style = MaterialTheme.typography.titleMedium)
            }
            if (subtitle != null) {
                Text(
                    subtitle,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    style = MaterialTheme.typography.bodyMedium,
                )
            }
        }
    }
}

@Composable
private fun GlassButton(state: BloomPropsState) {
    val props = BloomProps(state.props)
    val label = props.string("label") ?: ""
    val icon = bloomIcon(props.string("icon"))
    val enabled = props.bool("enabled", true)
    val onClick = { state.emit("press", null) }
    val content: @Composable () -> Unit = {
        Row(
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            if (icon != null) Icon(icon, contentDescription = null)
            Text(label)
        }
    }
    when (props.string("style") ?: "glass") {
        "prominent" -> Button(
            onClick = onClick,
            enabled = enabled,
            modifier = Modifier.fillMaxSize(),
            content = { content() },
        )
        "plain" -> TextButton(
            onClick = onClick,
            enabled = enabled,
            modifier = Modifier.fillMaxSize(),
            content = { content() },
        )
        else -> FilledTonalButton(
            onClick = onClick,
            enabled = enabled,
            modifier = Modifier.fillMaxSize(),
            content = { content() },
        )
    }
}

@Composable
private fun GlassToggle(state: BloomPropsState) {
    val props = BloomProps(state.props)
    val label = props.string("label") ?: ""
    val value = props.bool("value", false)
    var localValue by remember { mutableStateOf(value) }
    LaunchedEffect(value) { localValue = value }
    Row(
        modifier = Modifier.fillMaxSize().bloomGlass(16.dp, null)
            .padding(horizontal = 16.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(label, modifier = Modifier.weight(1f))
        Switch(
            checked = localValue,
            enabled = props.bool("enabled", true),
            onCheckedChange = {
                localValue = it
                state.emit("change", it)
            },
        )
    }
}

@Composable
private fun GlassSegmented(state: BloomPropsState) {
    val props = BloomProps(state.props)
    val segments = props.stringList("segments")
    val selectedIndex = props.int("selectedIndex", 0)
        .takeIf { segments.isNotEmpty() }
        ?.coerceIn(0, segments.lastIndex)
    var localSelection by remember { mutableIntStateOf(selectedIndex ?: -1) }
    LaunchedEffect(selectedIndex) { localSelection = selectedIndex ?: -1 }
    SingleChoiceSegmentedButtonRow(
        modifier = Modifier.fillMaxSize().bloomGlass(16.dp, null)
            .padding(horizontal = 8.dp, vertical = 4.dp),
    ) {
        segments.forEachIndexed { index, segment ->
            SegmentedButton(
                selected = localSelection == index,
                onClick = {
                    localSelection = index
                    state.emit("select", index)
                },
                enabled = props.bool("enabled", true),
                shape = SegmentedButtonDefaults.itemShape(index, segments.size),
            ) {
                Text(segment)
            }
        }
    }
}

@Composable
private fun GlassTabBar(state: BloomPropsState) {
    val props = BloomProps(state.props)
    val items = props.mapList("items")
    val selectedId = props.string("selectedId")
        ?.takeIf { id -> items.any { it["id"] == id } }
        ?: items.firstOrNull()?.get("id") as? String
    var localId by remember { mutableStateOf(selectedId) }
    LaunchedEffect(selectedId, items) { localId = selectedId }
    Row(
        modifier = Modifier.fillMaxSize().bloomGlass(32.dp, null)
            .padding(horizontal = 8.dp, vertical = 4.dp),
        horizontalArrangement = Arrangement.SpaceEvenly,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        items.forEach { item ->
            val id = item["id"] as? String ?: return@forEach
            val label = item["label"] as? String ?: ""
            val icon = bloomIcon(item["icon"] as? String)
            val selected = localId == id
            val bgColor by animateColorAsState(
                targetValue = if (selected) {
                    MaterialTheme.colorScheme.secondaryContainer
                } else {
                    Color.Transparent
                },
                animationSpec = spring(
                    dampingRatio = Spring.DampingRatioNoBouncy,
                    stiffness = Spring.StiffnessMediumLow,
                ),
                label = "tabBg",
            )
            Column(
                modifier = Modifier.weight(1f).clip(RoundedCornerShape(20.dp))
                    .background(bgColor)
                    .clickable {
                        localId = id
                        state.emit("select", id)
                    }
                    .padding(vertical = 4.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center,
            ) {
                if (icon != null) {
                    Icon(icon, contentDescription = null, modifier = Modifier.size(20.dp))
                    Spacer(Modifier.height(2.dp))
                }
                Text(label, style = MaterialTheme.typography.labelSmall)
            }
        }
    }
}
