package dev.firstlightui.plugins.firstlight_ui.ui

import androidx.compose.ui.text.input.TextFieldValue
import com.nativephp.mobile.ui.nativerender.GenericProps
import com.nativephp.mobile.ui.nativerender.NativeUINode
import com.nativephp.mobile.ui.nativerender.NativeUITree
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

internal fun composerNode(value: String = "", attachments: String = "[]", extra: Map<String, Any> = emptyMap()) = NativeUINode(
    id = 22,
    type = "firstlight.chat-composer",
    props = GenericProps(
        mapOf<String, Any>(
            "value" to value,
            "label" to "Message to Sam",
            "placeholder" to "Message",
            "disabled" to false,
            "max_lines" to 6,
            "sync_mode" to "debounce",
            "debounce_ms" to 300,
            "attach_sources" to listOf("photos", "camera", "files"),
            "attachments_json" to attachments,
            "on_change" to 51,
            "on_send" to 52,
            "on_attach" to 53,
            "on_typing" to 54,
        ) + extra,
    ),
)

class ChatComposerRendererStateTest {
    @Test
    fun `send follows the native draft and flushes it before pressing`() {
        val state = ChatComposerRendererState(composerNode())
        assertFalse(state.canSend)

        state.userChanged(TextFieldValue("   "))
        assertFalse("whitespace only", state.canSend)

        state.userChanged(TextFieldValue("On my way"))
        assertTrue("before the debounced value reaches PHP", state.canSend)
        assertEquals(
            listOf(ChatComposerRendererEvent.Text(51, 22, "On my way"), ChatComposerRendererEvent.Press(52, 22)),
            state.send(),
        )
    }

    @Test
    fun `typing fires at most every three seconds`() {
        var now = 10_000L
        val state = ChatComposerRendererState(composerNode()) { now }

        assertEquals(listOf(ChatComposerRendererEvent.Press(54, 22)), state.userChanged(TextFieldValue("O")))
        now += 2_999
        assertTrue(state.userChanged(TextFieldValue("On")).isEmpty())
        now += 1
        assertEquals(listOf(ChatComposerRendererEvent.Press(54, 22)), state.userChanged(TextFieldValue("On ")))
    }

    @Test
    fun `a sent draft clears while focused, but new typing survives the publication`() {
        val state = ChatComposerRendererState(composerNode())
        state.focusChanged(true)
        state.userChanged(TextFieldValue("Hi"))
        state.send()

        state.serverPublished(NativeUITree(composerNode(value = "")))
        assertEquals("", state.draft.text)

        state.userChanged(TextFieldValue("Next"))
        state.serverPublished(NativeUITree(composerNode(value = "")))
        assertEquals("Next", state.draft.text)
    }

    @Test
    fun `an attachment alone can be sent, and removing it hides it until PHP publishes`() {
        val tray = JSONArray(listOf(JSONObject().put("path", "/data/p.jpg").put("name", "p.jpg").put("kind", "image").put("on_remove", 61))).toString()
        val state = ChatComposerRendererState(composerNode(attachments = tray))
        assertTrue(state.canSend)

        assertEquals(ChatComposerRendererEvent.Press(61, 22), state.remove(state.visibleAttachments.single()))
        assertTrue(state.visibleAttachments.isEmpty())
        assertFalse(state.canSend)

        state.serverPublished(NativeUITree(composerNode(attachments = tray)))
        assertEquals(1, state.visibleAttachments.size)
    }
}
