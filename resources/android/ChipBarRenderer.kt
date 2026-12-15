package dev.firstlightui.plugins.firstlight_ui.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier
import com.nativephp.mobile.ui.nativerender.NativeUINode
import com.nativephp.mobile.ui.nativerender.RenderNode

/**
 * `firstlight.chip-bar`: its Select and Date Picker children, which PHP has
 * already made chips, in one row that scrolls and peeks.
 */
object ChipBarRenderer {
    @Composable
    fun Render(node: NativeUINode, modifier: Modifier) {
        FirstlightChipBar(
            accessibilityLabel = node.props.getString("a11y_label"),
            peekToken = node.props.getString("peek"),
            modifier = modifier,
        ) {
            node.children.forEach { child -> key(child.id) { RenderNode(child) } }
        }
    }
}
