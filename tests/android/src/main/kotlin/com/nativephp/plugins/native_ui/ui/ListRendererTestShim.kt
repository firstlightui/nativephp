package com.nativephp.plugins.native_ui.ui

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.nativephp.mobile.ui.nativerender.NativeUINode

// Stands in for Mobile UI's ListRenderer, which Firstlight's List renderer
// hands the list to. Package tests check the node it is handed.
object ListRenderer {
    @Composable
    fun Render(node: NativeUINode, modifier: Modifier) = Unit
}
