package dev.bloom.nativeui

import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.draw.drawBehind
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.Badge
import androidx.compose.material3.BadgedBox
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp

/**
 * A flat capsule tab bar in the style of Samsung One UI: a solid rounded
 * container (no blur, no shadow), icon over label, and a soft pill behind the
 * selected tab, whose icon switches to its filled variant.
 */
internal val BloomCapsuleHeight = 64.dp
private val CapsuleShape = RoundedCornerShape(percent = 50)

@Composable
internal fun BloomCapsuleSurface(
    modifier: Modifier = Modifier,
    content: @Composable () -> Unit,
) {
    Surface(
        shape = CapsuleShape,
        color = MaterialTheme.colorScheme.surfaceContainerHigh,
        contentColor = MaterialTheme.colorScheme.onSurface,
        tonalElevation = 0.dp,
        shadowElevation = 0.dp,
        modifier = modifier,
        content = content,
    )
}

@Composable
internal fun BloomCapsuleTabBar(
    tabs: List<BloomTreeNode>,
    selectedValue: String?,
    onSelect: (String) -> Unit,
    modifier: Modifier = Modifier,
) {
    BloomCapsuleSurface(modifier = modifier.height(BloomCapsuleHeight)) {
        Row(
            modifier = Modifier.padding(4.dp).selectableGroup(),
            horizontalArrangement = Arrangement.spacedBy(2.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            for (tab in tabs) {
                val value = tab.string("value")
                BloomCapsuleTabItem(
                    tab = tab,
                    selected = value == selectedValue,
                    onClick = { onSelect(value) },
                )
            }
        }
    }
}

@Composable
private fun RowScope.BloomCapsuleTabItem(
    tab: BloomTreeNode,
    selected: Boolean,
    onClick: () -> Unit,
) {
    val reduceMotion = LocalBloomReduceMotion.current
    val scheme = MaterialTheme.colorScheme
    // Read in the draw phase: the 180 ms highlight animation then redraws the
    // item instead of recomposing every tab on each frame.
    val pill = animateColorAsState(
        targetValue = if (selected) scheme.onSurface.copy(alpha = 0.12f) else scheme.onSurface.copy(alpha = 0f),
        animationSpec = if (reduceMotion) snap() else tween(180),
        label = "capsulePill",
    )
    val tint = if (selected) scheme.onSurface else scheme.onSurfaceVariant
    val label = tab.string("label")
    val badge = tab.int("badge", 0)
    val icon = bloomIcon(tab.nullableString("icon"), filled = selected) ?: Icons.Rounded.Search
    val interaction = remember(tab.id) { MutableInteractionSource() }

    Column(
        modifier = Modifier
            .fillMaxHeight()
            .defaultMinSize(minWidth = 76.dp)
            .bloomPressScale(interactionSource = interaction)
            .drawBehind {
                drawRoundRect(color = pill.value, cornerRadius = CornerRadius(size.height / 2f))
            }
            .selectable(
                selected = selected,
                onClick = onClick,
                role = Role.Tab,
                interactionSource = interaction,
                indication = null,
            )
            .padding(horizontal = 14.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        if (badge > 0) {
            BadgedBox(badge = { Badge { Text("$badge") } }) {
                Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(22.dp))
            }
        } else {
            Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(22.dp))
        }
        Text(
            text = label,
            color = tint,
            style = MaterialTheme.typography.labelMedium,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

/** The round companion button beside the capsule (search, scan, compose). */
@Composable
internal fun BloomCapsuleCircleButton(
    tab: BloomTreeNode,
    selected: Boolean,
    onClick: () -> Unit,
) {
    val scheme = MaterialTheme.colorScheme
    val interaction = remember(tab.id) { MutableInteractionSource() }
    val icon = bloomIcon(tab.nullableString("icon"), filled = selected) ?: Icons.Rounded.Search
    Surface(
        shape = CircleShape,
        color = if (selected) scheme.surfaceContainerHighest else scheme.surfaceContainerHigh,
        contentColor = scheme.onSurface,
        modifier = Modifier
            .size(BloomCapsuleHeight)
            .bloomPressScale(interactionSource = interaction)
            .selectable(
                selected = selected,
                onClick = onClick,
                role = Role.Tab,
                interactionSource = interaction,
                indication = null,
            ),
    ) {
        Box(contentAlignment = Alignment.Center) {
            Icon(icon, contentDescription = tab.string("label", "Search"), modifier = Modifier.size(24.dp))
        }
    }
}
