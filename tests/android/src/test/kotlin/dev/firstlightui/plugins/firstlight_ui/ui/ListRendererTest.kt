package dev.firstlightui.plugins.firstlight_ui.ui

import com.nativephp.mobile.ui.nativerender.GenericProps
import com.nativephp.mobile.ui.nativerender.NativeUINode
import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Test

class ListRendererTest {
    private fun list(props: Map<String, Any> = emptyMap()) = NativeUINode(
        id = 7,
        type = "firstlight.list",
        props = GenericProps(props),
        children = listOf(
            NativeUINode(id = 8, type = "firstlight.list-item", props = GenericProps()),
            NativeUINode(id = 9, type = "firstlight.list-item", props = GenericProps()),
        ),
    )

    private fun endSpace(node: NativeUINode): Float? = node.children.last()
        .takeIf { it.type == "list_placeholder" }
        ?.props?.getFloat("estimated_height")

    @Test
    fun `a list asking for no space and no toolbar is handed over unchanged`() {
        val node = list()

        assertSame(node, firstlightListWithEndInset(node, toolbarShown = false))
    }

    @Test
    fun `the inset becomes a trailing spacer after the rows`() {
        val drawn = firstlightListWithEndInset(list(mapOf("content_inset_bottom" to 64.0)), toolbarShown = false)

        assertEquals(listOf(8, 9, -8), drawn.children.map { it.id })
        assertEquals(64f, endSpace(drawn))
    }

    @Test
    fun `a shown toolbar keeps the end clear of it, unless the inset asks for more`() {
        assertEquals(80f, endSpace(firstlightListWithEndInset(list(), toolbarShown = true)))
        assertEquals(80f, endSpace(firstlightListWithEndInset(list(mapOf("content_inset_bottom" to 40)), toolbarShown = true)))
        assertEquals(120f, endSpace(firstlightListWithEndInset(list(mapOf("content_inset_bottom" to 120)), toolbarShown = true)))
    }
}
