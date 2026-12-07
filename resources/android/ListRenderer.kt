package dev.firstlightui.plugins.firstlight_ui.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import com.nativephp.mobile.ui.nativerender.GenericProps
import com.nativephp.mobile.ui.nativerender.NativeUINode

/** The floating toolbar's 64dp container and the 16dp it floats above the screen's bottom edge. */
internal const val FIRSTLIGHT_TOOLBAR_CLEARANCE_DP = 80f

/**
 * Android renderer for `firstlight.list`. Mobile UI's List draws it; this adds
 * the space after the last row. Its LazyColumn takes no content padding, so the
 * space is a trailing placeholder row, which Mobile UI draws as a bare spacer.
 * Space outside the list would stop the viewport above the toolbar, slicing
 * whichever row sat at that edge, so it has to scroll with the rows.
 */
object FirstlightListRenderer {
    @Composable
    fun Render(node: NativeUINode, modifier: Modifier) {
        val toolbarShown = FirstlightToolbarRegistry.current != null
        // Nodes compare by identity, so copy only when the inputs change.
        val drawn = remember(node, toolbarShown) { firstlightListWithEndInset(node, toolbarShown) }
        CompositionLocalProvider(LocalFirstlightListRow provides true) {
            com.nativephp.plugins.native_ui.ui.ListRenderer.Render(drawn, modifier)
        }
    }
}

/**
 * The list with a trailing placeholder as tall as `content_inset_bottom`, or as
 * the floating toolbar's clearance when a toolbar is on screen, whichever is
 * taller. Unchanged when neither asks for space, so a list with separators
 * draws no divider under its last row.
 */
internal fun firstlightListWithEndInset(node: NativeUINode, toolbarShown: Boolean): NativeUINode {
    val inset = maxOf(
        node.props.getFloat("content_inset_bottom", 0f),
        if (toolbarShown) FIRSTLIGHT_TOOLBAR_CLEARANCE_DP else 0f,
    )
    if (inset <= 0f || node.props.getBool("horizontal")) return node

    // A copy of the list node, so it builds against every Mobile release; the
    // placeholder path reads only its id and estimated height. Node ids are
    // positive, so the negated id cannot clash with a row's key.
    val spacer = node.copy(
        id = -node.id - 1,
        type = "list_placeholder",
        props = GenericProps(mapOf("estimated_height" to inset)),
        children = emptyList(),
    )

    return node.copy(children = node.children + spacer)
}
