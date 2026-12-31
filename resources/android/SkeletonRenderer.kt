package dev.firstlightui.plugins.firstlight_ui.ui

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.nativephp.mobile.ui.nativerender.NativeUINode
import com.nativephp.plugins.native_ui.NativeUITheme

object SkeletonRenderer {
    @Composable
    fun Render(node: NativeUINode, modifier: Modifier) {
        val tokens = if (isSystemInDarkTheme()) NativeUITheme.dark else NativeUITheme.light
        SkeletonControl(
            lines = node.props.getInt("lines", 3).coerceIn(1, 6),
            animated = node.props.getBool("animated", true),
            label = node.props.getString("a11y_label"),
            color = tokens.onSurface,
            modifier = modifier,
        )
    }
}
