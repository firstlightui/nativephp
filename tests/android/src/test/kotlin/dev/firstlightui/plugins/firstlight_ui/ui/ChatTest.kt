package dev.firstlightui.plugins.firstlight_ui.ui

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.ComposeUiTest
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.click
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.runComposeUiTest
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.dp
import app.cash.paparazzi.DeviceConfig
import app.cash.paparazzi.Paparazzi
import com.nativephp.mobile.ui.nativerender.GenericProps
import com.nativephp.mobile.ui.nativerender.NativeUINode
import com.nativephp.mobile.ui.nativerender.NativeUITree
import com.nativephp.plugins.native_ui.NativeUITheme
import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

// 2026-11-27 23:59 in Sydney (+11:00); 12:59 UTC, so Sydney and UTC disagree about the day.
private const val LATE_EVENING = 1_795_784_340_000L
private const val MINUTE = 60_000L

internal fun chatMessage(
    id: String,
    author: String,
    sentAt: Long,
    body: String = "Message $id",
    status: String = "",
    statusLine: String = "",
    authorName: String = "",
    attachments: List<JSONObject> = emptyList(),
    tick: String = "",
): JSONObject = JSONObject()
    .put("id", id)
    .put("author", author)
    .put("author_name", authorName)
    .put("body", body)
    .put("sent_at", sentAt)
    .put("status", status)
    .put("status_line", statusLine)
    .put("tick", tick)
    .put("tick_label", tick.replaceFirstChar { it.uppercase() })
    .put("read_by", JSONArray())
    .put("actions", JSONArray())
    .put("photos_text", "")
    .put("attachments", JSONArray(attachments))

internal fun chatNode(
    messages: List<JSONObject>,
    timezone: String = "Australia/Sydney",
    extra: Map<String, Any> = emptyMap(),
): NativeUINode = NativeUINode(
    id = 21,
    type = "firstlight.chat",
    props = GenericProps(
        mapOf<String, Any>(
            "label" to "Chat with Sam",
            "me" to "u1",
            "messages_json" to JSONArray(messages).toString(),
            "actions_json" to "[]",
            "typing_text" to "",
            "has_older" to false,
            "windowed" to false,
            "count" to messages.size,
            "window_from" to 0,
            "window_to" to messages.size - 1,
            "locale" to "en-AU",
            "timezone" to timezone,
            "on_read" to 31,
            "on_retry" to 32,
            "on_load_older" to 33,
            "on_window_change" to 34,
        ) + extra,
    ),
)

class ChatLayoutTest {
    @Test
    fun `day separators and groups follow the chat's timezone`() {
        val messages = listOf(
            chatMessage("m1", "u2", LATE_EVENING),
            chatMessage("m2", "u2", LATE_EVENING + 2 * MINUTE),
            chatMessage("m3", "u2", LATE_EVENING + 3 * MINUTE),
        )

        val sydney = ChatLayout.rows(ChatRendererConfiguration(chatNode(messages)))
        assertEquals(listOf("d:2026-11-27", "m:m1", "d:2026-11-28", "m:m2", "m:m3"), sydney.map { it.key })
        // Two minutes apart, but midnight splits them; m2 and m3 then group.
        val rows = sydney.filterIsInstance<ChatRow.Message>()
        assertEquals(listOf(true, true, false), rows.map { it.startsGroup })
        assertEquals(listOf(true, false, true), rows.map { it.endsGroup })

        val utc = ChatLayout.rows(ChatRendererConfiguration(chatNode(messages, timezone = "UTC")))
        assertEquals(listOf("d:2026-11-27", "m:m1", "m:m2", "m:m3"), utc.map { it.key })
    }

    @Test
    fun `a gap over five minutes or another author starts a group`() {
        val rows = ChatLayout.rows(
            ChatRendererConfiguration(
                chatNode(
                    listOf(
                        chatMessage("m1", "u1", LATE_EVENING + 10 * MINUTE),
                        chatMessage("m2", "u1", LATE_EVENING + 15 * MINUTE),
                        chatMessage("m3", "u1", LATE_EVENING + 21 * MINUTE),
                        chatMessage("m4", "u2", LATE_EVENING + 21 * MINUTE),
                    ),
                ),
            ),
        ).filterIsInstance<ChatRow.Message>()

        assertEquals(listOf(true, false, true, true), rows.map { it.startsGroup })
        assertEquals(listOf(true, true, true, false), rows.map { it.outgoing })
    }

    @Test
    fun `author names show only in conversations with more than one other author`() {
        val oneToOne = listOf(chatMessage("m1", "u2", LATE_EVENING + 10 * MINUTE, authorName = "Sam"))
        assertFalse(ChatLayout.rows(ChatRendererConfiguration(chatNode(oneToOne))).filterIsInstance<ChatRow.Message>().single().showsAuthorName)

        val group = oneToOne + chatMessage("m2", "u3", LATE_EVENING + 11 * MINUTE, authorName = "Alex") +
            chatMessage("m3", "u3", LATE_EVENING + 12 * MINUTE, authorName = "Alex")
        val names = ChatLayout.rows(ChatRendererConfiguration(chatNode(group))).filterIsInstance<ChatRow.Message>()
        assertEquals(listOf(true, true, false), names.map { it.showsAuthorName })
    }

    @Test
    fun `a window draws placeholders around its messages at their absolute indices`() {
        val window = listOf(
            chatMessage("m50", "u2", LATE_EVENING + 10 * MINUTE),
            chatMessage("m51", "u2", LATE_EVENING + 11 * MINUTE),
        )
        val configuration = ChatRendererConfiguration(
            chatNode(window, extra = mapOf("windowed" to true, "count" to 54, "window_from" to 50, "window_to" to 51, "has_older" to true)),
        )
        val rows = ChatLayout.rows(configuration)

        // Older history only shows at the very top, which this window doesn't reach.
        assertFalse(rows.contains(ChatRow.Older))
        assertEquals(50, rows.takeWhile { it is ChatRow.Placeholder }.size)
        assertEquals(listOf(50, 51), rows.filterIsInstance<ChatRow.Message>().map { it.index })
        assertEquals(listOf(52, 53), rows.filterIsInstance<ChatRow.Placeholder>().drop(50).map { it.index })
    }

    @Test
    fun `a new window is asked for near an unpublished edge, sized to the old one`() {
        val window = (100..199).map { chatMessage("m$it", "u2", LATE_EVENING + it * MINUTE) }
        val configuration = ChatRendererConfiguration(
            chatNode(window, extra = mapOf("windowed" to true, "count" to 1000, "window_from" to 100, "window_to" to 199)),
        )

        assertNull(ChatLayout.windowFor(configuration, 140, 160))
        // Reading near index 105 recentres a 100-message window there.
        assertEquals(55 to 154, ChatLayout.windowFor(configuration, 100, 110))
        assertEquals(900 to 999, ChatLayout.windowFor(configuration.copy(windowFrom = 890, windowTo = 989), 985, 995))
    }
}

class ChatRendererStateTest {
    private val incoming = listOf(
        chatMessage("m1", "u2", LATE_EVENING + 10 * MINUTE),
        chatMessage("m2", "u1", LATE_EVENING + 11 * MINUTE),
        chatMessage("m3", "u2", LATE_EVENING + 12 * MINUTE),
    )

    @Test
    fun `read reports the newest fully visible incoming message once`() {
        val state = ChatRendererState(chatNode(incoming))

        assertNull("not in the foreground", state.read(setOf("m1", "m3"), foreground = false))
        // m2 is outgoing, so the newest incoming one on screen is m1.
        assertEquals(ChatRendererEvent.Text(31, 21, "m1"), state.read(setOf("m1", "m2"), foreground = true))
        assertNull("already reported", state.read(setOf("m1"), foreground = true))
        assertEquals(ChatRendererEvent.Text(31, 21, "m3"), state.read(setOf("m2", "m3"), foreground = true))
        assertNull("older than the last report", state.read(setOf("m1"), foreground = true))
    }

    @Test
    fun `load older fires once per publication`() {
        val node = chatNode(incoming, extra = mapOf("has_older" to true))
        val state = ChatRendererState(node)

        assertEquals(ChatRendererEvent.Press(33, 21), state.reachedOldest())
        assertNull(state.reachedOldest())
        state.serverPublished(NativeUITree(node))
        assertEquals(ChatRendererEvent.Press(33, 21), state.reachedOldest())
    }

    @Test
    fun `a publication reports only messages after the previous newest`() {
        val state = ChatRendererState(chatNode(incoming))
        val older = chatMessage("m0", "u2", LATE_EVENING)
        val arrivals = state.serverPublished(
            NativeUITree(
                chatNode(
                    listOf(older) + incoming + chatMessage("m4", "u2", LATE_EVENING + 13 * MINUTE) +
                        chatMessage("m5", "u1", LATE_EVENING + 14 * MINUTE),
                ),
            ),
        )

        assertEquals(ChatArrivals(incoming = 1, outgoing = 1), arrivals)
    }

    @Test
    fun `a reply during the scroll to your own send is followed, not counted as unseen`() {
        val state = ChatRendererState(chatNode(incoming))

        assertTrue(state.scrollsToLatest(ChatArrivals(incoming = 0, outgoing = 1), atBottom = false))
        assertTrue(state.scrollsToLatest(ChatArrivals(incoming = 1, outgoing = 0), atBottom = false))
        assertEquals(0, state.unseenCount)

        // Dragging away before that scroll lands leaves the followed reply unseen.
        state.readerScrolled()
        assertEquals(1, state.unseenCount)
        assertFalse(state.scrollsToLatest(ChatArrivals(incoming = 2, outgoing = 0), atBottom = false))
        assertEquals(3, state.unseenCount)

        // Reaching the bottom keeps following, so a reply landing as layout settles just short of it is followed.
        assertTrue(state.scrollsToLatest(ChatArrivals(incoming = 0, outgoing = 1), atBottom = false))
        state.cameToBottom()
        assertTrue(state.scrollsToLatest(ChatArrivals(incoming = 1, outgoing = 0), atBottom = false))
        assertEquals(0, state.unseenCount)
    }

    @Test
    fun `only failed messages can be retried`() {
        val failed = chatMessage("m9", "u1", LATE_EVENING + 20 * MINUTE, status = "failed")
        val state = ChatRendererState(chatNode(incoming + failed))
        val messages = state.configuration.messages

        assertNull(state.retry(messages[1]))
        assertEquals(ChatRendererEvent.Text(32, 21, "m9"), state.retry(messages[3]))
    }

    @Test
    fun `a file without a local copy is requested, then opened once published`() {
        val missing = JSONObject().put("id", "a1").put("kind", "file").put("path", "").put("name", "Invoice.pdf").put("on_open", 41)
        val message = chatMessage("m9", "u2", LATE_EVENING + 20 * MINUTE, attachments = listOf(missing))
        val state = ChatRendererState(chatNode(incoming + message))
        val published = state.configuration.messages.last()

        assertEquals(ChatRendererEvent.Text(41, 21, "a1"), state.requestFile(published, published.attachments.single()))
        assertNull(state.takeArrivedFile())

        val arrived = JSONObject(missing.toString()).put("path", "/cache/Invoice.pdf").put("on_open", 0)
        state.serverPublished(NativeUITree(chatNode(incoming + chatMessage("m9", "u2", LATE_EVENING + 20 * MINUTE, attachments = listOf(arrived)))))
        assertEquals("/cache/Invoice.pdf", state.takeArrivedFile()?.path)
        assertNull(state.takeArrivedFile())
    }

    @Test
    fun `placeholders keep measured heights when older history shifts the indices`() {
        val window = listOf(chatMessage("m50", "u2", LATE_EVENING), chatMessage("m51", "u2", LATE_EVENING + MINUTE))
        val extra = mapOf<String, Any>("windowed" to true, "count" to 52, "window_from" to 50, "window_to" to 51)
        val state = ChatRendererState(chatNode(window, extra = extra))
        state.measured("m50", 180)

        // Ten older messages arrive, so m50 is now index 60, and the window moves to the end.
        val newest = listOf(chatMessage("m51", "u2", LATE_EVENING + MINUTE))
        state.serverPublished(NativeUITree(chatNode(newest, extra = mapOf("windowed" to true, "count" to 62, "window_from" to 61, "window_to" to 61))))
        state.serverPublished(NativeUITree(chatNode(window.takeLast(1), extra = mapOf("windowed" to true, "count" to 62, "window_from" to 61, "window_to" to 61))))

        assertEquals(180, state.placeholderHeight(60))
        assertNull(state.placeholderHeight(50))
    }
}

class ChatScreenshotTest {
    @get:Rule
    val paparazzi = Paparazzi(deviceConfig = DeviceConfig.PIXEL_5)

    @Test
    fun `Material light and dark evidence is controller gated`() {
        assumeTrue(System.getenv("FIRSTLIGHT_VERIFY_CHAT_SNAPSHOTS") == "1")

        paparazzi.snapshot("light") { chatScreenshotContent(dark = false) }
        paparazzi.snapshot("dark") { chatScreenshotContent(dark = true) }
    }
}

internal fun chatScreenshotNode(): NativeUINode {
    val file = JSONObject().put("id", "a1").put("kind", "file").put("path", "/cache/Invoice.pdf")
        .put("name", "Invoice.pdf").put("mime", "application/pdf").put("size", 245760).put("progress", -1)
    val messages = listOf(
        chatMessage("m1", "u2", LATE_EVENING - 30 * MINUTE, body = "Are we still on for dinner?", authorName = "Sam"),
        chatMessage("m2", "u2", LATE_EVENING - 29 * MINUTE, body = "I booked the place on George St", authorName = "Sam"),
        chatMessage("m3", "u1", LATE_EVENING - 20 * MINUTE, body = "Yes! See you at 7", status = "read", tick = "read"),
        chatMessage("m4", "u1", LATE_EVENING + 3 * MINUTE, body = "Here's the invoice from last time", status = "delivered", attachments = listOf(file), tick = "delivered"),
        chatMessage("m5", "u2", LATE_EVENING + 5 * MINUTE, body = "Thanks, got it", authorName = "Sam"),
        chatMessage("m6", "u1", LATE_EVENING + 6 * MINUTE, body = "On my way", status = "sent", statusLine = "Sent", tick = "sent"),
        chatMessage("m7", "u1", LATE_EVENING + 7 * MINUTE, body = "Running 5 minutes late", status = "failed"),
    )
    return chatNode(messages, extra = mapOf("typing_text" to "Sam is typing", "not_sent_label" to "Not sent", "retry_label" to "Try again"))
}

@Composable
private fun chatScreenshotContent(dark: Boolean) {
    FirstlightTestAppearance(dark = dark) {
        Surface(modifier = Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.surface) {
            Column {
                ChatRenderer.Render(node = chatScreenshotNode(), modifier = Modifier.weight(1f), events = ChatRendererEvents { })
                // The picker launchers need an activity, which Paparazzi doesn't host.
                FirstlightChatComposerControl(
                    state = ChatComposerRendererState(composerNode(value = "See you")),
                    tokens = if (dark) NativeUITheme.dark else NativeUITheme.light,
                    chooserOpen = false,
                    onValueChange = {},
                    onSend = {},
                    onAttach = {},
                    onChooseSource = {},
                    onDismissChooser = {},
                    onRemove = {},
                )
            }
        }
    }
}

@OptIn(ExperimentalTestApi::class)
@RunWith(RobolectricTestRunner::class)
@Config(qualifiers = "w412dp-h892dp")
class ChatInteractionTest {
    private val file = JSONObject().put("id", "a1").put("kind", "file").put("path", "/cache/Invoice.pdf")
        .put("name", "Invoice.pdf").put("mime", "application/pdf").put("size", 245760).put("progress", -1)

    private fun render(scope: ComposeUiTest, opened: MutableList<String>, chosen: MutableList<String>, ticks: Boolean = false) {
        // A file-only incoming message, so its bubble and file card sit at the leading edge.
        val fileOnly = chatMessage("m1", "u2", LATE_EVENING, body = "", attachments = listOf(file)).put("actions", JSONArray().put("delete"))
        val delivered = chatMessage("m2", "u1", LATE_EVENING + MINUTE, body = "On my way", status = "delivered", tick = if (ticks) "delivered" else "")
        val node = chatNode(
            listOf(fileOnly, delivered),
            extra = mapOf("actions_json" to """[{"key":"delete","label":"Delete","destructive":true,"icon":"","on_select":51}]"""),
        )
        scope.setContent {
            MaterialTheme {
                FirstlightChatControl(
                    state = ChatRendererState(node),
                    listState = rememberLazyListState(),
                    tokens = NativeUITheme.light,
                    onJumpToLatest = {},
                    onRetry = {},
                    onAction = { action, message -> chosen.add("${action.key}:${message.id}") },
                    onOpenFile = { message, attachment -> opened.add("${message.id}:${attachment.id}") },
                )
            }
        }
    }

    // The message row merges its content into one spoken node; the file card is its first 56dp.
    private fun ComposeUiTest.fileCard() = onNodeWithContentDescription("Invoice.pdf", substring = true)

    @Test
    fun `long pressing a file card opens the message menu, and a tap still opens the file`() = runComposeUiTest {
        val opened = mutableListOf<String>()
        val chosen = mutableListOf<String>()
        render(this, opened, chosen)

        fileCard().performTouchInput { longClick(Offset(48.dp.toPx(), 28.dp.toPx())) }
        assertEquals(emptyList<String>(), opened)
        onNodeWithText("Delete").assertIsDisplayed().performClick()
        assertEquals(listOf("delete:m1"), chosen)
        // No body, so no Copy.
        onNodeWithText("Copy").assertDoesNotExist()

        fileCard().performTouchInput { click(Offset(48.dp.toPx(), 28.dp.toPx())) }
        assertEquals(listOf("m1:a1"), opened)
        onNodeWithText("Delete").assertDoesNotExist()
    }

    @Test
    fun `talkback reads a message's tick after its time`() = runComposeUiTest {
        render(this, mutableListOf(), mutableListOf(), ticks = true)

        onNodeWithContentDescription("On my way", substring = true)
            .assert(SemanticsMatcher("ends with Delivered") { it.config[SemanticsProperties.ContentDescription].single().endsWith("am, Delivered") })
    }
}
