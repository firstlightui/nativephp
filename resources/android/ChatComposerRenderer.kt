package dev.firstlightui.plugins.firstlight_ui.ui

import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.ActivityResultLauncher
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import android.content.ActivityNotFoundException
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.input.TextFieldValue
import com.nativephp.mobile.ui.nativerender.NativeUIBridge
import com.nativephp.mobile.ui.nativerender.NativeUINode
import com.nativephp.mobile.ui.nativerender.NativeUITree
import com.nativephp.plugins.native_ui.NativeUITheme
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray

data class ChatComposerAttachment(
    val path: String,
    val name: String,
    val mime: String,
    val size: Long,
    val isImage: Boolean,
    val onRemove: Int,
)

data class ChatComposerRendererConfiguration(
    val nodeId: Int,
    val value: String,
    val label: String,
    val placeholder: String,
    val disabled: Boolean,
    val maxLines: Int,
    val syncMode: String,
    val debounceMilliseconds: Int,
    val sources: List<String>,
    val attachments: List<ChatComposerAttachment>,
    val accessibilityHint: String,
    val onChange: Int,
    val onSend: Int,
    val onAttach: Int,
    val onTyping: Int,
    val sendLabel: String,
    val attachLabel: String,
    val removeAttachmentLabel: String,
    val photoLibraryLabel: String,
    val cameraLabel: String,
    val browseFilesLabel: String,
) {
    constructor(node: NativeUINode) : this(
        nodeId = node.id,
        value = node.props.getString("value"),
        label = node.props.getString("a11y_label").ifEmpty { node.props.getString("label") },
        placeholder = node.props.getString("placeholder"),
        disabled = node.props.getBool("disabled"),
        maxLines = node.props.getInt("max_lines", 6).coerceAtLeast(1),
        syncMode = node.props.getString("sync_mode", "live"),
        debounceMilliseconds = node.props.getInt("debounce_ms", 300).coerceAtLeast(50),
        sources = node.props.getStringList("attach_sources"),
        attachments = parseComposerAttachments(node.props.getString("attachments_json", "[]")),
        accessibilityHint = node.props.getString("a11y_hint"),
        onChange = node.props.getCallbackId("on_change"),
        onSend = node.props.getCallbackId("on_send"),
        onAttach = node.props.getCallbackId("on_attach"),
        onTyping = node.props.getCallbackId("on_typing"),
        sendLabel = node.props.getString("send_label", "Send"),
        attachLabel = node.props.getString("attach_label", "Attach"),
        removeAttachmentLabel = node.props.getString("remove_attachment_label", "Remove :name"),
        photoLibraryLabel = node.props.getString("photo_library_label", "Photo Library"),
        cameraLabel = node.props.getString("camera_label", "Camera"),
        browseFilesLabel = node.props.getString("browse_files_label", "Browse Files"),
    )
}

internal fun parseComposerAttachments(json: String): List<ChatComposerAttachment> {
    val array = try {
        JSONArray(json)
    } catch (_: Exception) {
        return emptyList()
    }
    return (0 until array.length()).mapNotNull { index ->
        val item = array.optJSONObject(index) ?: return@mapNotNull null
        ChatComposerAttachment(
            path = item.optString("path"),
            name = item.optString("name"),
            mime = item.optString("mime"),
            size = item.optLong("size"),
            isImage = item.optString("kind") == "image",
            onRemove = item.optInt("on_remove"),
        )
    }
}

sealed interface ChatComposerRendererEvent {
    data class Press(val callbackId: Int, val nodeId: Int) : ChatComposerRendererEvent
    data class Text(val callbackId: Int, val nodeId: Int, val text: String) : ChatComposerRendererEvent
}

class ChatComposerRendererEvents(private val send: (ChatComposerRendererEvent) -> Unit) {
    fun dispatch(event: ChatComposerRendererEvent) = send(event)

    companion object {
        val native = ChatComposerRendererEvents { event ->
            when (event) {
                is ChatComposerRendererEvent.Press -> NativeUIBridge.sendPressEvent(event.callbackId, event.nodeId)
                is ChatComposerRendererEvent.Text -> NativeUIBridge.sendTextChangeEvent(event.callbackId, event.nodeId, event.text)
            }
        }
    }
}

class ChatComposerRendererState(node: NativeUINode, private val clock: () -> Long = System::currentTimeMillis) {
    var configuration by mutableStateOf(ChatComposerRendererConfiguration(node)); private set
    var draft by mutableStateOf(TextFieldValue(configuration.value)); private set

    /** Tray tiles hidden after a removal, until PHP publishes the tray again. */
    var hiddenPaths by mutableStateOf(emptySet<String>()); private set

    /** Picks sent to PHP that it hasn't published in the tray yet. */
    var pendingPicks by mutableStateOf(0); private set

    var lastCommitted = configuration.value; private set
    private var focused = false
    private var lastTypingAt = Long.MIN_VALUE / 2

    val visibleAttachments: List<ChatComposerAttachment>
        get() = configuration.attachments.filter { it.path !in hiddenPaths }

    /** Send follows the native draft, so it is right before a debounced value reaches PHP. */
    val canSend: Boolean
        get() = !configuration.disabled && configuration.onSend != 0 &&
            (draft.text.isNotBlank() || visibleAttachments.isNotEmpty())

    fun userChanged(value: TextFieldValue): List<ChatComposerRendererEvent> {
        if (configuration.disabled) return emptyList()
        val edited = value.text != draft.text
        draft = value
        val events = mutableListOf<ChatComposerRendererEvent>()
        if (edited && configuration.onTyping != 0 && value.text.isNotEmpty() && clock() - lastTypingAt >= TYPING_INTERVAL_MILLIS) {
            lastTypingAt = clock()
            events += ChatComposerRendererEvent.Press(configuration.onTyping, configuration.nodeId)
        }
        if (configuration.syncMode == "live") flush()?.let(events::add)
        return events
    }

    fun focusChanged(value: Boolean): ChatComposerRendererEvent? {
        focused = value
        return if (value) null else flush()
    }

    fun flush(): ChatComposerRendererEvent? {
        if (draft.text == lastCommitted) return null
        lastCommitted = draft.text
        return configuration.onChange.takeIf { it != 0 }?.let {
            ChatComposerRendererEvent.Text(it, configuration.nodeId, draft.text)
        }
    }

    /** The final draft first, then the send press, so PHP reads the text it is sending. */
    fun send(): List<ChatComposerRendererEvent> {
        if (!canSend) return emptyList()
        return listOfNotNull(flush(), ChatComposerRendererEvent.Press(configuration.onSend, configuration.nodeId))
    }

    fun picked(path: String): ChatComposerRendererEvent? {
        val callback = configuration.onAttach.takeIf { it != 0 } ?: return null
        if (configuration.disabled) return null
        pendingPicks += 1
        return ChatComposerRendererEvent.Text(callback, configuration.nodeId, path)
    }

    fun remove(attachment: ChatComposerAttachment): ChatComposerRendererEvent? {
        if (attachment.onRemove == 0 || configuration.disabled) return null
        hiddenPaths = hiddenPaths + attachment.path
        return ChatComposerRendererEvent.Press(attachment.onRemove, configuration.nodeId)
    }

    fun serverPublished(tree: NativeUITree) {
        val published = tree.root.findComposerNode(configuration.nodeId)
            ?.let(::ChatComposerRendererConfiguration) ?: return
        val previous = configuration
        configuration = published
        hiddenPaths = emptySet()
        if (published.attachments.size != previous.attachments.size) {
            pendingPicks = (pendingPicks - (published.attachments.size - previous.attachments.size).coerceAtLeast(0)).coerceAtLeast(0)
        }
        // A sent draft is cleared even while the field keeps focus, unless typing has moved on since.
        if (!focused || draft.text == lastCommitted) {
            if (draft.text != published.value) draft = TextFieldValue(published.value)
            lastCommitted = published.value
        }
    }

    companion object {
        const val TYPING_INTERVAL_MILLIS = 3000L
    }
}

object ChatComposerRenderer {
    @Composable
    fun Render(
        node: NativeUINode,
        modifier: Modifier,
        events: ChatComposerRendererEvents = ChatComposerRendererEvents.native,
    ) {
        val context = LocalContext.current
        val scope = rememberCoroutineScope()
        val state = remember(node.id) { ChatComposerRendererState(node) }
        var chooserOpen by remember { mutableStateOf(false) }
        var cameraFile by remember { mutableStateOf<File?>(null) }
        val focusChanged = firstlightInputFocus(
            state,
            flush = { state.flush()?.let(events::dispatch) },
            focusChanged = { state.focusChanged(it)?.let(events::dispatch) },
        )

        NativeUIBridge.currentTree.value?.let { tree ->
            LaunchedEffect(tree) { state.serverPublished(tree) }
        }

        LaunchedEffect(state.draft.text) {
            if (state.configuration.syncMode == "debounce") {
                delay(state.configuration.debounceMilliseconds.toLong())
                state.flush()?.let(events::dispatch)
            }
        }

        fun copyAndAttach(uris: List<Uri>) {
            scope.launch {
                uris.forEach { uri ->
                    val path = withContext(Dispatchers.IO) { runCatching { MediaTempFiles.copy(context, uri) }.getOrNull() }
                    path?.let { state.picked(it)?.let(events::dispatch) }
                }
            }
        }

        val photos = rememberLauncherForActivityResult(ActivityResultContracts.PickMultipleVisualMedia(10)) { uris ->
            copyAndAttach(uris)
        }
        val camera = rememberLauncherForActivityResult(ActivityResultContracts.TakePicture()) { saved ->
            val file = cameraFile
            cameraFile = null
            if (saved && file != null) state.picked(file.absolutePath)?.let(events::dispatch) else file?.delete()
        }
        val files = rememberLauncherForActivityResult(ActivityResultContracts.OpenMultipleDocuments()) { uris ->
            copyAndAttach(uris)
        }

        fun launch(source: String) {
            chooserOpen = false
            when (source) {
                "photos" -> photos.launchSafely(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
                "camera" -> {
                    val file = MediaTempFiles.newFile(context, "jpg")
                    cameraFile = file
                    if (!camera.launchSafely(MediaTempFiles.shareableUri(context, file))) cameraFile = null
                }
                "files" -> files.launchSafely(arrayOf("*/*"))
            }
        }

        FirstlightChatComposerControl(
            state = state,
            tokens = if (isSystemInDarkTheme()) NativeUITheme.dark else NativeUITheme.light,
            chooserOpen = chooserOpen,
            onValueChange = { value -> state.userChanged(value).forEach(events::dispatch) },
            onSend = { state.send().forEach(events::dispatch) },
            onAttach = {
                val sources = state.configuration.sources
                if (sources.size == 1) launch(sources.first()) else chooserOpen = true
            },
            onChooseSource = ::launch,
            onDismissChooser = { chooserOpen = false },
            onRemove = { attachment -> state.remove(attachment)?.let(events::dispatch) },
            modifier = modifier,
            fieldModifier = Modifier.onFocusChanged { focusChanged(it.isFocused) },
        )
    }
}

private fun <I> ActivityResultLauncher<I>.launchSafely(input: I): Boolean = try {
    launch(input)
    true
} catch (_: ActivityNotFoundException) {
    false
} catch (_: SecurityException) {
    false
}

private fun NativeUINode.findComposerNode(id: Int): NativeUINode? {
    if (this.id == id) return this
    children.forEach { child -> child.findComposerNode(id)?.let { return it } }
    return null
}
