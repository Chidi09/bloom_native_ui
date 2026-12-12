package dev.bloom.nativeui

import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.layout.calculateEndPadding
import androidx.compose.foundation.layout.calculateStartPadding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp

/**
 * The space the enclosing navigation scaffold reserves for its bars (the
 * Scaffold's inner padding). `effect.safeArea(ignore: true)` grows its content
 * by this much on the requested edges, the Compose counterpart of SwiftUI's
 * `ignoresSafeArea(.container, edges:)`: a background then runs under a
 * transparent top app bar instead of stopping below it.
 */
internal val LocalBloomSafeAreaPadding = staticCompositionLocalOf { PaddingValues(0.dp) }

@Composable
internal fun BloomSafeAreaEffect(node: BloomTreeNode, store: BloomTreeStore, modifier: Modifier) {
    if (!node.bool("ignore", true)) {
        BloomTreeSlot(node, "content", store, modifier.windowInsetsPadding(WindowInsets.safeDrawing))
        return
    }
    val padding = LocalBloomSafeAreaPadding.current
    val direction = LocalLayoutDirection.current
    val edges = node.string("edges", "all")
    val top = edges in setOf("all", "top", "vertical")
    val bottom = edges in setOf("all", "bottom", "vertical")
    val start = edges in setOf("all", "leading", "horizontal")
    val end = edges in setOf("all", "trailing", "horizontal")
    val grow = Modifier.layout { measurable, constraints ->
        val t = if (top) padding.calculateTopPadding().roundToPx() else 0
        val b = if (bottom) padding.calculateBottomPadding().roundToPx() else 0
        val s = if (start) padding.calculateStartPadding(direction).roundToPx() else 0
        val e = if (end) padding.calculateEndPadding(direction).roundToPx() else 0
        val extraW = s + e
        val extraH = t + b
        fun widen(v: Int, extra: Int) = if (v == Constraints.Infinity) v else v + extra
        val placeable = measurable.measure(
            Constraints(
                minWidth = widen(constraints.minWidth, extraW),
                maxWidth = widen(constraints.maxWidth, extraW),
                minHeight = widen(constraints.minHeight, extraH),
                maxHeight = widen(constraints.maxHeight, extraH),
            ),
        )
        val w = (placeable.width - extraW).coerceAtLeast(0)
        val h = (placeable.height - extraH).coerceAtLeast(0)
        layout(w, h) {
            val x = if (direction == LayoutDirection.Ltr) -s else -e
            placeable.place(x, -t)
        }
    }
    BloomTreeSlot(node, "content", store, modifier.then(grow))
}
