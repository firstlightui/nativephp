package dev.firstlightui.plugins.firstlight_ui.ui

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import androidx.compose.foundation.interaction.DragInteraction
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.core.content.FileProvider
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.nativephp.mobile.ui.nativerender.NativeUIBridge
import com.nativephp.mobile.ui.nativerender.NativeUINode
import com.nativephp.mobile.ui.nativerender.NativeUITree
import com.nativephp.plugins.native_ui.NativeUITheme
import java.io.File
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.util.Locale
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.conflate
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.filterIsInstance
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject

data class ChatAttachment(
    val id: String,
    val kind: String,
    val path: String,
    val url: String,
    val name: String,
    val mime: String,
    val size: Long,
    val width: Int,
    val height: Int,
    /** 0 to 1 while sending, or below 0 when there's nothing to show. */
    val progress: Float,
    val accessibilityLabel: String,
    val onOpen: Int,
) {
    val isImage: Boolean get() = kind == "image"

    /** What an image loads from: a local file, or its https URL. */
    val imageModel: Any? get() = when {
        path.isNotEmpty() -> File(path)
        url.isNotEmpty() -> url
        else -> null
    }

    val aspectRatio: Float? get() = if (width > 0 && height > 0) width.toFloat() / height else null
}

data class ChatMessage(
    val id: String,
    val author: String,
    val authorName: String,
    val body: String,
    val sentAt: Long,
    val status: String,
    val statusLine: String,
    /** "sent", "delivered" or "read" when the chat draws ticks, else empty. */
    val tick: String,
    val tickLabel: String,
    val readBy: List<String>,
    val actions: List<String>,
    val photosText: String,
    val attachments: List<ChatAttachment>,
) {
    val failed: Boolean get() = status == "failed"
}

data class ChatAction(
    val key: String,
    val label: String,
    val destructive: Boolean,
    val icon: String,
    val onSelect: Int,
)

data class ChatRendererConfiguration(
    val nodeId: Int,
    val label: String,
    val me: String,
    val messages: List<ChatMessage>,
    val actions: List<ChatAction>,
    val typingText: String,
    val hasOlder: Boolean,
    val scrollTo: String,
    val windowed: Boolean,
    val count: Int,
    val windowFrom: Int,
    val windowTo: Int,
    val locale: Locale,
    val zone: ZoneId,
    val copyLabel: String,
    val retryLabel: String,
    val notSentLabel: String,
    val youLabel: String,
    val newMessagesLabel: String,
    val fileLabel: String,
    val openAttachmentLabel: String,
    val closeLabel: String,
    val onLoadOlder: Int,
    val onRead: Int,
    val onRetry: Int,
    val onWindowChange: Int,
) {
    constructor(node: NativeUINode) : this(
        nodeId = node.id,
        label = node.props.getString("label"),
        me = node.props.getString("me"),
        messages = parseChatMessages(node.props.getString("messages_json", "[]")),
        actions = parseChatActions(node.props.getString("actions_json", "[]")),
        typingText = node.props.getString("typing_text"),
        hasOlder = node.props.getBool("has_older"),
        scrollTo = node.props.getString("scroll_to"),
        windowed = node.props.getBool("windowed"),
        count = node.props.getInt("count"),
        windowFrom = node.props.getInt("window_from"),
        windowTo = node.props.getInt("window_to", -1),
        locale = node.props.getString("locale").takeIf { it.isNotEmpty() }?.let(Locale::forLanguageTag) ?: Locale.getDefault(),
        zone = node.props.getString("timezone").takeIf { it.isNotEmpty() }
            ?.let(::chatZone) ?: ZoneId.systemDefault(),
        copyLabel = node.props.getString("copy_label", "Copy"),
        retryLabel = node.props.getString("retry_label", "Try again"),
        notSentLabel = node.props.getString("not_sent_label", "Not sent"),
        youLabel = node.props.getString("you_label", "You"),
        newMessagesLabel = node.props.getString("new_messages_label", "New messages"),
        fileLabel = node.props.getString("file_label", "File, :name, :size"),
        openAttachmentLabel = node.props.getString("open_attachment_label", "Open :name"),
        closeLabel = node.props.getString("close_label", "Close"),
        onLoadOlder = node.props.getCallbackId("on_load_older"),
        onRead = node.props.getCallbackId("on_read"),
        onRetry = node.props.getCallbackId("on_retry"),
        onWindowChange = node.props.getCallbackId("on_window_change"),
    )

    fun isOutgoing(message: ChatMessage): Boolean = message.author == me

    fun action(key: String): ChatAction? = actions.firstOrNull { it.key == key }
}

private fun chatZone(id: String): ZoneId? = try {
    ZoneId.of(id)
} catch (_: Exception) {
    null
}

internal fun parseChatMessages(json: String): List<ChatMessage> {
    val array = runCatching { JSONArray(json) }.getOrNull() ?: return emptyList()
    return (0 until array.length()).mapNotNull { index ->
        val item = array.optJSONObject(index) ?: return@mapNotNull null
        ChatMessage(
            id = item.optString("id"),
            author = item.optString("author"),
            authorName = item.optString("author_name"),
            body = item.optString("body"),
            sentAt = item.optLong("sent_at"),
            status = item.optString("status"),
            statusLine = item.optString("status_line"),
            tick = item.optString("tick"),
            tickLabel = item.optString("tick_label"),
            readBy = item.optJSONArray("read_by").strings(),
            actions = item.optJSONArray("actions").strings(),
            photosText = item.optString("photos_text"),
            attachments = item.optJSONArray("attachments").objects().map { attachment ->
                ChatAttachment(
                    id = attachment.optString("id"),
                    kind = attachment.optString("kind"),
                    path = attachment.optString("path"),
                    url = attachment.optString("url"),
                    name = attachment.optString("name"),
                    mime = attachment.optString("mime"),
                    size = attachment.optLong("size"),
                    width = attachment.optInt("width"),
                    height = attachment.optInt("height"),
                    progress = attachment.optDouble("progress", -1.0).toFloat(),
                    accessibilityLabel = attachment.optString("a11y_label"),
                    onOpen = attachment.optInt("on_open"),
                )
            },
        )
    }
}

internal fun parseChatActions(json: String): List<ChatAction> =
    (runCatching { JSONArray(json) }.getOrNull()).objects().map {
        ChatAction(
            key = it.optString("key"),
            label = it.optString("label"),
            destructive = it.optBoolean("destructive"),
            icon = it.optString("icon"),
            onSelect = it.optInt("on_select"),
        )
    }

private fun JSONArray?.strings(): List<String> =
    if (this == null) emptyList() else (0 until length()).map { optString(it) }

private fun JSONArray?.objects(): List<JSONObject> =
    if (this == null) emptyList() else (0 until length()).mapNotNull { optJSONObject(it) }

/** One drawn entry of the transcript, oldest first. */
sealed interface ChatRow {
    val key: String

    data class Message(
        val message: ChatMessage,
        /** The message's absolute index in the chat. */
        val index: Int,
        val outgoing: Boolean,
        /** The oldest message of a run from one author. */
        val startsGroup: Boolean,
        /** The newest message of that run, which draws the tail. */
        val endsGroup: Boolean,
        val showsAuthorName: Boolean,
    ) : ChatRow {
        override val key = "m:${message.id}"
    }

    data class Day(val day: LocalDate) : ChatRow {
        override val key = "d:$day"
    }

    /** A message outside the published window, drawn at its last known height. */
    data class Placeholder(val index: Int) : ChatRow {
        override val key = "p:$index"
    }

    data object Older : ChatRow {
        override val key = "older"
    }

    data object Typing : ChatRow {
        override val key = "typing"
    }
}

object ChatLayout {
    /** Consecutive messages from one author within this gap form a group. */
    const val GROUP_GAP_MILLIS = 5 * 60 * 1000L

    /** How close the visible rows may come to an unpublished edge before a new window is asked for. */
    const val WINDOW_MARGIN = 10

    fun rows(configuration: ChatRendererConfiguration): List<ChatRow> {
        val messages = configuration.messages
        val zone = configuration.zone
        val otherAuthors = messages.map { it.author }.filter { it != configuration.me }.toSet()
        val first = if (configuration.windowed) configuration.windowFrom else 0
        val rows = mutableListOf<ChatRow>()

        if (configuration.hasOlder && first == 0) rows += ChatRow.Older
        if (configuration.windowed) (0 until first).forEach { rows += ChatRow.Placeholder(it) }

        var previousDay: LocalDate? = null
        messages.forEachIndexed { position, message ->
            val day = Instant.ofEpochMilli(message.sentAt).atZone(zone).toLocalDate()
            if (day != previousDay) rows += ChatRow.Day(day)
            val previous = messages.getOrNull(position - 1)
            val next = messages.getOrNull(position + 1)
            val startsGroup = previousDay != day || !sameGroup(previous, message, zone)
            val endsGroup = !sameGroup(message, next, zone)
            rows += ChatRow.Message(
                message = message,
                index = first + position,
                outgoing = message.author == configuration.me,
                startsGroup = startsGroup,
                endsGroup = endsGroup,
                showsAuthorName = startsGroup && message.author != configuration.me &&
                    otherAuthors.size > 1 && message.authorName.isNotEmpty(),
            )
            previousDay = day
        }

        if (configuration.windowed) {
            val last = first + messages.size
            (last until configuration.count).forEach { rows += ChatRow.Placeholder(it) }
        }
        if (configuration.typingText.isNotEmpty()) rows += ChatRow.Typing

        return rows
    }

    private fun sameGroup(earlier: ChatMessage?, later: ChatMessage?, zone: ZoneId): Boolean {
        if (earlier == null || later == null || earlier.author != later.author) return false
        if (later.sentAt - earlier.sentAt > GROUP_GAP_MILLIS) return false
        val earlierDay = Instant.ofEpochMilli(earlier.sentAt).atZone(zone).toLocalDate()
        val laterDay = Instant.ofEpochMilli(later.sentAt).atZone(zone).toLocalDate()
        return earlierDay == laterDay
    }

    /**
     * The window to ask for when the visible messages run from [low] to [high] (absolute
     * indices), or null when the published window still covers them with room to spare.
     */
    fun windowFor(configuration: ChatRendererConfiguration, low: Int, high: Int): Pair<Int, Int>? {
        if (!configuration.windowed || configuration.count == 0) return null
        val from = configuration.windowFrom
        val to = configuration.windowTo
        val nearStart = from > 0 && low < from + WINDOW_MARGIN
        val nearEnd = to < configuration.count - 1 && high > to - WINDOW_MARGIN
        if (!nearStart && !nearEnd) return null

        val size = (to - from + 1).coerceAtLeast(high - low + 1 + 2 * WINDOW_MARGIN)
            .coerceAtMost(configuration.count)
        val start = ((low + high) / 2 - size / 2).coerceIn(0, configuration.count - size)
        return start to start + size - 1
    }
}

sealed interface ChatRendererEvent {
    val callbackId: Int
    val nodeId: Int

    data class Press(override val callbackId: Int, override val nodeId: Int) : ChatRendererEvent

    /** Carries an ID, or "from,to" for a window change, as the event text. */
    data class Text(override val callbackId: Int, override val nodeId: Int, val text: String) : ChatRendererEvent
}

class ChatRendererEvents(private val send: (ChatRendererEvent) -> Unit) {
    fun dispatch(event: ChatRendererEvent) = send(event)

    companion object {
        val native = ChatRendererEvents { event ->
            when (event) {
                is ChatRendererEvent.Press -> NativeUIBridge.sendPressEvent(event.callbackId, event.nodeId)
                is ChatRendererEvent.Text -> NativeUIBridge.sendTextChangeEvent(event.callbackId, event.nodeId, event.text)
            }
        }
    }
}

/** What a publication changed at the newest end of the transcript. */
data class ChatArrivals(val incoming: Int, val outgoing: Int)

class ChatRendererState(node: NativeUINode) {
    var configuration by mutableStateOf(ChatRendererConfiguration(node))
        private set

    var rows by mutableStateOf(ChatLayout.rows(configuration))
        private set

    /** Incoming messages that arrived while the reader was scrolled up. */
    var unseenCount by mutableIntStateOf(0)
        private set

    /**
     * True from a scroll to the newest message until the reader drags away, so a reply that lands
     * while that scroll animates, or while layout settles just short of the bottom, is still followed.
     */
    private var followingLatest = false

    /** Incoming messages followed since that scroll began, counted as unseen if the reader drags away first. */
    private var followedIncoming = 0

    /** Last measured height in pixels, by message ID. */
    private val heights = mutableMapOf<String, Int>()

    /** Message IDs by absolute index, kept across windows so placeholders reuse measured heights. */
    private val idsByIndex = mutableMapOf<Int, String>()

    private var lastReadId: String? = null
    private var loadOlderSent = false
    private var windowRequested = false
    private var pendingOpen: Pair<String, String>? = null

    init {
        trackIndices(configuration)
    }

    fun serverPublished(tree: NativeUITree): ChatArrivals? {
        val node = tree.root.findChatNode(configuration.nodeId) ?: return null
        val previous = configuration
        val next = ChatRendererConfiguration(node)
        configuration = next
        rows = ChatLayout.rows(next)
        loadOlderSent = false
        windowRequested = false
        if (lastReadId != null && next.messages.none { it.id == lastReadId }) lastReadId = null

        val previousNewest = previous.messages.lastOrNull()?.id
        val previousNewestIndex = next.messages.indexOfFirst { it.id == previousNewest }
        val newestPublished = !next.windowed || next.windowTo == next.count - 1
        trackIndices(next)

        if (previousNewest == null || previousNewestIndex < 0 || !newestPublished) return null
        val arrived = next.messages.drop(previousNewestIndex + 1)
        return ChatArrivals(
            incoming = arrived.count { !next.isOutgoing(it) },
            outgoing = arrived.count { next.isOutgoing(it) },
        )
    }

    /** Index shifts (older history arriving in windowed mode) move every known index by the same amount. */
    private fun trackIndices(configuration: ChatRendererConfiguration) {
        if (!configuration.windowed) {
            idsByIndex.clear()
            return
        }
        val first = configuration.messages.firstOrNull()
        val shift = first?.let { message ->
            idsByIndex.entries.firstOrNull { it.value == message.id }?.let { configuration.windowFrom - it.key }
        } ?: 0
        if (shift != 0) {
            val moved = idsByIndex.mapKeys { it.key + shift }
            idsByIndex.clear()
            idsByIndex.putAll(moved)
        }
        configuration.messages.forEachIndexed { position, message ->
            idsByIndex[configuration.windowFrom + position] = message.id
        }
    }

    fun measured(id: String, height: Int) {
        heights[id] = height
    }

    fun placeholderHeight(index: Int): Int? = idsByIndex[index]?.let(heights::get)

    fun cameToBottom() {
        unseenCount = 0
        followedIncoming = 0
    }

    fun readerScrolled() {
        if (followingLatest) unseenCount += followedIncoming
        followingLatest = false
        followedIncoming = 0
    }

    fun followLatest() {
        followingLatest = true
    }

    /** Whether [arrivals] should scroll to the newest message; otherwise new incoming messages count as unseen. */
    fun scrollsToLatest(arrivals: ChatArrivals, atBottom: Boolean): Boolean {
        if (arrivals.outgoing > 0 || ((atBottom || followingLatest) && arrivals.incoming > 0)) {
            followingLatest = true
            followedIncoming += arrivals.incoming
            return true
        }
        unseenCount += arrivals.incoming
        return false
    }

    /**
     * The @read event for the newest incoming message among [fullyVisibleIds], when it is
     * newer than the last one reported.
     */
    fun read(fullyVisibleIds: Collection<String>, foreground: Boolean): ChatRendererEvent? {
        val callback = configuration.onRead.takeIf { it != 0 } ?: return null
        if (!foreground) return null
        val messages = configuration.messages
        val newest = messages.indexOfLast { it.id in fullyVisibleIds && !configuration.isOutgoing(it) }
        if (newest < 0) return null
        val reported = messages.indexOfFirst { it.id == lastReadId }
        if (newest <= reported) return null
        lastReadId = messages[newest].id
        return ChatRendererEvent.Text(callback, configuration.nodeId, messages[newest].id)
    }

    fun reachedOldest(): ChatRendererEvent? {
        val callback = configuration.onLoadOlder.takeIf { it != 0 } ?: return null
        if (!configuration.hasOlder || loadOlderSent) return null
        loadOlderSent = true
        return ChatRendererEvent.Press(callback, configuration.nodeId)
    }

    fun visible(low: Int, high: Int): ChatRendererEvent? {
        val callback = configuration.onWindowChange.takeIf { it != 0 } ?: return null
        if (windowRequested) return null
        val (from, to) = ChatLayout.windowFor(configuration, low, high) ?: return null
        windowRequested = true
        return ChatRendererEvent.Text(callback, configuration.nodeId, "$from,$to")
    }

    fun retry(message: ChatMessage): ChatRendererEvent? {
        val callback = configuration.onRetry.takeIf { it != 0 } ?: return null
        if (!message.failed) return null
        return ChatRendererEvent.Text(callback, configuration.nodeId, message.id)
    }

    fun action(action: ChatAction, message: ChatMessage): ChatRendererEvent? =
        action.onSelect.takeIf { it != 0 }?.let { ChatRendererEvent.Text(it, configuration.nodeId, message.id) }

    /** Opening a file with no local copy asks PHP for it, and opens it once it is published. */
    fun requestFile(message: ChatMessage, attachment: ChatAttachment): ChatRendererEvent? {
        if (attachment.path.isNotEmpty() || attachment.onOpen == 0) return null
        pendingOpen = message.id to attachment.id
        return ChatRendererEvent.Text(attachment.onOpen, configuration.nodeId, attachment.id)
    }

    fun takeArrivedFile(): ChatAttachment? {
        val (messageId, attachmentId) = pendingOpen ?: return null
        val attachment = configuration.messages.firstOrNull { it.id == messageId }
            ?.attachments?.firstOrNull { it.id == attachmentId }
            ?.takeIf { it.path.isNotEmpty() } ?: return null
        pendingOpen = null
        return attachment
    }
}

/** What TalkBack says for a message that arrives while the reader is at the bottom. */
internal fun chatSpokenArrival(message: ChatMessage): String =
    listOf(message.authorName.ifEmpty { message.author }, message.body, message.photosText)
        .filter(String::isNotBlank)
        .joinToString(", ")

object ChatRenderer {
    @Composable
    fun Render(
        node: NativeUINode,
        modifier: Modifier,
        events: ChatRendererEvents = ChatRendererEvents.native,
    ) {
        val context = LocalContext.current
        val view = LocalView.current
        val state = remember(node.id) { ChatRendererState(node) }
        // Newest first, so the newest message sits at the bottom of a reversed list.
        val listState = rememberLazyListState()
        val scope = rememberCoroutineScope()
        val lifecycle = LocalLifecycleOwner.current.lifecycle
        val publishedTree = NativeUIBridge.currentTree.value

        LaunchedEffect(publishedTree) {
            val tree = publishedTree ?: return@LaunchedEffect
            val atBottom = !listState.canScrollBackward
            val arrivals = state.serverPublished(tree)
            // A requested file opens even when the publication added no messages at the end.
            state.takeArrivedFile()?.let { openChatFile(context, it) }
            if (arrivals != null && state.scrollsToLatest(arrivals, atBottom)) {
                if (arrivals.outgoing == 0) {
                    state.configuration.messages.lastOrNull()?.let { view.announceForAccessibility(chatSpokenArrival(it)) }
                }
                // Outside this effect, so the next publication does not cancel the scroll halfway.
                scope.launch { listState.animateScrollToItem(0) }
            } else if (atBottom) {
                // A lazy list keeps its first visible item when a row such as typing is inserted
                // below it, which would leave the reader just above the bottom.
                listState.requestScrollToItem(0)
            }
        }

        LaunchedEffect(state.configuration.scrollTo) {
            val target = state.configuration.scrollTo.takeIf { it.isNotEmpty() } ?: return@LaunchedEffect
            val index = state.rows.asReversed().indexOfFirst { it.key == "m:$target" }
            if (index >= 0) {
                state.readerScrolled()
                listState.animateScrollToItem(index)
            }
        }

        LaunchedEffect(listState) {
            snapshotFlow { !listState.canScrollBackward }
                .distinctUntilChanged()
                .collect { atBottom -> if (atBottom) state.cameToBottom() }
        }

        LaunchedEffect(listState) {
            listState.interactionSource.interactions
                .filterIsInstance<DragInteraction.Start>()
                .collect { state.readerScrolled() }
        }

        LaunchedEffect(listState) {
            snapshotFlow { listState.visibleChatRows(state.rows) }
                .distinctUntilChanged()
                .conflate()
                .collect { visible ->
                    val foreground = lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)
                    if (visible.reachedOldest) state.reachedOldest()?.let(events::dispatch)
                    if (visible.low >= 0) state.visible(visible.low, visible.high)?.let(events::dispatch)
                    state.read(visible.fullyVisibleIds, foreground)?.let { event ->
                        events.dispatch(event)
                        // At most one read a second; the latest visible range wins afterwards.
                        delay(1000)
                    }
                }
        }

        FirstlightChatControl(
            state = state,
            listState = listState,
            tokens = if (isSystemInDarkTheme()) NativeUITheme.dark else NativeUITheme.light,
            onJumpToLatest = {
                state.followLatest()
                scope.launch { listState.animateScrollToItem(0) }
            },
            onRetry = { message -> state.retry(message)?.let(events::dispatch) },
            onAction = { action, message -> state.action(action, message)?.let(events::dispatch) },
            onOpenFile = { message, attachment ->
                if (attachment.path.isNotEmpty()) {
                    openChatFile(context, attachment)
                } else {
                    state.requestFile(message, attachment)?.let(events::dispatch)
                }
            },
            modifier = modifier,
        )
    }
}

/** What is on screen, in absolute message indices. */
internal data class ChatVisibleRows(
    val low: Int,
    val high: Int,
    val fullyVisibleIds: Set<String>,
    val reachedOldest: Boolean,
)

internal fun LazyListState.visibleChatRows(rows: List<ChatRow>): ChatVisibleRows {
    val info = layoutInfo
    val reversed = rows.asReversed()
    var low = Int.MAX_VALUE
    var high = -1
    val fully = mutableSetOf<String>()
    var reachedOldest = false

    info.visibleItemsInfo.forEach { item ->
        when (val row = reversed.getOrNull(item.index)) {
            is ChatRow.Message -> {
                low = minOf(low, row.index)
                high = maxOf(high, row.index)
                if (item.offset >= info.viewportStartOffset && item.offset + item.size <= info.viewportEndOffset) {
                    fully += row.message.id
                }
            }
            is ChatRow.Placeholder -> {
                low = minOf(low, row.index)
                high = maxOf(high, row.index)
            }
            ChatRow.Older -> reachedOldest = true
            else -> Unit
        }
    }

    return ChatVisibleRows(if (high < 0) -1 else low, high, fully, reachedOldest)
}

/** Opens a file in the system viewer. NativePHP's FileProvider covers only the cache directory. */
internal fun openChatFile(context: Context, attachment: ChatAttachment) {
    val source = File(attachment.path)
    if (!source.isFile) return
    val shared = if (source.canonicalPath.startsWith(context.cacheDir.canonicalPath)) {
        source
    } else {
        File(context.cacheDir, "firstlight-chat-${attachment.id.hashCode()}-${source.name}")
            .also { if (!it.exists()) source.copyTo(it, overwrite = true) }
    }
    val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", shared)
    val intent = Intent(Intent.ACTION_VIEW)
        .setDataAndType(uri, attachment.mime.ifEmpty { "*/*" })
        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
    try {
        context.startActivity(intent)
    } catch (_: ActivityNotFoundException) {
    }
}

private fun NativeUINode.findChatNode(id: Int): NativeUINode? {
    if (this.id == id) return this
    children.forEach { child -> child.findChatNode(id)?.let { return it } }
    return null
}
