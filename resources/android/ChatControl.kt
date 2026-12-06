package dev.firstlightui.plugins.firstlight_ui.ui

import android.provider.Settings
import android.text.format.Formatter
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.gestures.detectTransformGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imeNestedScroll
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Badge
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import coil3.compose.AsyncImage
import com.nativephp.mobile.ui.MaterialIcon
import com.nativephp.plugins.native_ui.NativeUITokens
import java.time.Instant
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle

private val BubbleRadius = 18.dp
private val TailRadius = 4.dp
private const val MAX_GRID_TILES = 4

@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun FirstlightChatControl(
    state: ChatRendererState,
    listState: LazyListState,
    tokens: NativeUITokens,
    onJumpToLatest: () -> Unit,
    onRetry: (ChatMessage) -> Unit,
    onAction: (ChatAction, ChatMessage) -> Unit,
    onOpenFile: (ChatMessage, ChatAttachment) -> Unit,
    modifier: Modifier = Modifier,
) {
    val configuration = state.configuration
    val rows = state.rows.asReversed()
    var viewer by remember { mutableStateOf<Pair<ChatMessage, Int>?>(null) }
    val density = LocalDensity.current

    Box(modifier.testTag("firstlight-chat")) {
        LazyColumn(
            state = listState,
            reverseLayout = true,
            verticalArrangement = Arrangement.spacedBy(2.dp, Alignment.Bottom),
            modifier = Modifier
                .fillMaxSize()
                .imeNestedScroll()
                .semantics { contentDescription = configuration.label },
        ) {
            items(rows, key = { it.key }) { row ->
                when (row) {
                    is ChatRow.Message -> ChatMessageRow(
                        row = row,
                        configuration = configuration,
                        tokens = tokens,
                        onRetry = onRetry,
                        onAction = onAction,
                        onOpenImage = { index -> viewer = row.message to index },
                        onOpenFile = onOpenFile,
                        modifier = Modifier.onSizeChanged { state.measured(row.message.id, it.height) },
                    )
                    is ChatRow.Day -> ChatDaySeparator(row.day, configuration, tokens)
                    is ChatRow.Placeholder -> Spacer(
                        Modifier
                            .fillMaxWidth()
                            .height(with(density) { (state.placeholderHeight(row.index) ?: 0).toDp() }.coerceAtLeast(56.dp))
                            .clearAndSetSemantics {},
                    )
                    ChatRow.Older -> Box(Modifier.fillMaxWidth().padding(12.dp), contentAlignment = Alignment.Center) {
                        CircularProgressIndicator(Modifier.size(24.dp), strokeWidth = 2.dp, color = tokens.onSurfaceVariant)
                    }
                    ChatRow.Typing -> ChatTypingRow(configuration.typingText, tokens)
                }
            }
        }

        if (state.unseenCount > 0) {
            Surface(
                onClick = onJumpToLatest,
                shape = CircleShape,
                color = tokens.primary,
                contentColor = tokens.onPrimary,
                shadowElevation = 3.dp,
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .padding(bottom = 12.dp)
                    .heightIn(min = 48.dp)
                    .semantics { contentDescription = "${configuration.newMessagesLabel}, ${state.unseenCount}" },
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    modifier = Modifier.padding(horizontal = 16.dp, vertical = 12.dp),
                ) {
                    MaterialIcon(name = "arrow_downward", contentDescription = null, size = 18.dp)
                    Text(configuration.newMessagesLabel, style = MaterialTheme.typography.labelLarge)
                    Badge(containerColor = tokens.onPrimary, contentColor = tokens.primary) {
                        Text(state.unseenCount.toString())
                    }
                }
            }
        }
    }

    viewer?.let { (message, index) ->
        ChatImageViewer(message.attachments.filter { it.isImage }, index, configuration.closeLabel, onDismiss = { viewer = null })
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun ChatMessageRow(
    row: ChatRow.Message,
    configuration: ChatRendererConfiguration,
    tokens: NativeUITokens,
    onRetry: (ChatMessage) -> Unit,
    onAction: (ChatAction, ChatMessage) -> Unit,
    onOpenImage: (Int) -> Unit,
    onOpenFile: (ChatMessage, ChatAttachment) -> Unit,
    modifier: Modifier,
) {
    val message = row.message
    val context = LocalContext.current
    val clipboard = LocalClipboardManager.current
    val haptics = LocalHapticFeedback.current
    var menuOpen by remember { mutableStateOf(false) }
    var showsTime by remember { mutableStateOf(false) }
    val time = chatTime(message, configuration)
    val actions = message.actions.mapNotNull(configuration::action)
    val bubbleColor = if (row.outgoing) tokens.primary else tokens.surfaceVariant
    val textColor = if (row.outgoing) tokens.onPrimary else tokens.onSurface
    val shape = chatBubbleShape(row)

    val spoken = buildList {
        add(if (row.outgoing) configuration.youLabel else message.authorName.ifEmpty { message.author })
        if (message.body.isNotBlank()) add(message.body)
        if (message.photosText.isNotEmpty()) add(message.photosText)
        message.attachments.filter { !it.isImage }.forEach { add(chatFileText(context, it, configuration)) }
        add(time)
        when {
            message.failed -> add(configuration.notSentLabel)
            message.statusLine.isNotEmpty() -> add(message.statusLine)
            message.tickLabel.isNotEmpty() -> add(message.tickLabel)
        }
    }.joinToString(", ")

    val hasMenu = message.body.isNotBlank() || actions.isNotEmpty()
    val openMenu = {
        if (hasMenu) {
            haptics.performHapticFeedback(HapticFeedbackType.LongPress)
            menuOpen = true
        }
    }

    val accessibilityActions = buildList {
        if (message.body.isNotBlank()) {
            add(CustomAccessibilityAction(configuration.copyLabel) { clipboard.setText(AnnotatedString(message.body)); true })
        }
        actions.forEach { action -> add(CustomAccessibilityAction(action.label) { onAction(action, message); true }) }
        if (message.failed && configuration.onRetry != 0) {
            add(CustomAccessibilityAction(configuration.retryLabel) { onRetry(message); true })
        }
        message.attachments.forEachIndexed { index, attachment ->
            val name = attachment.name.ifEmpty { attachment.id }
            add(CustomAccessibilityAction(configuration.openAttachmentLabel.replace(":name", name)) {
                if (attachment.isImage) onOpenImage(message.attachments.take(index).count { it.isImage }) else onOpenFile(message, attachment)
                true
            })
        }
    }

    Column(
        horizontalAlignment = if (row.outgoing) Alignment.End else Alignment.Start,
        modifier = modifier
            .fillMaxWidth()
            .padding(horizontal = 12.dp)
            .padding(top = if (row.startsGroup) 8.dp else 0.dp)
            .clearAndSetSemantics {
                contentDescription = spoken
                customActions = accessibilityActions
            },
    ) {
        if (row.showsAuthorName) {
            Text(
                message.authorName,
                style = MaterialTheme.typography.labelMedium,
                color = tokens.onSurfaceVariant,
                modifier = Modifier.padding(start = 12.dp, bottom = 2.dp),
            )
        }

        Row(verticalAlignment = Alignment.Bottom) {
            if (message.tick.isNotEmpty()) ChatTick(message.tick, tokens, Modifier.padding(end = 4.dp, bottom = 2.dp))
            Box {
                Surface(
                    shape = shape,
                    color = bubbleColor,
                    contentColor = textColor,
                    modifier = Modifier
                        .widthIn(max = 300.dp)
                        .clip(shape)
                        .combinedClickable(
                            onClick = { showsTime = !showsTime },
                            onLongClick = openMenu,
                        ),
                ) {
                    Column {
                        // Images and files take their own taps, so they hand the bubble's long press back to it.
                        val images = message.attachments.filter { it.isImage }
                        if (images.isNotEmpty()) ChatImageGrid(images, tokens, onOpenImage, onLongPress = openMenu)
                        message.attachments.filter { !it.isImage }.forEach { attachment ->
                            ChatFileRow(attachment, configuration, textColor, onOpen = { onOpenFile(message, attachment) }, onLongPress = openMenu)
                        }
                        if (message.body.isNotBlank()) {
                            Text(
                                message.body,
                                style = MaterialTheme.typography.bodyLarge,
                                color = textColor,
                                modifier = Modifier.padding(horizontal = 12.dp, vertical = 8.dp),
                            )
                        }
                    }
                }

                DropdownMenu(expanded = menuOpen, onDismissRequest = { menuOpen = false }) {
                    if (message.body.isNotBlank()) {
                        DropdownMenuItem(
                            text = { Text(configuration.copyLabel) },
                            leadingIcon = { MaterialIcon(name = "content_copy", contentDescription = null) },
                            onClick = { clipboard.setText(AnnotatedString(message.body)); menuOpen = false },
                        )
                    }
                    actions.forEach { action ->
                        DropdownMenuItem(
                            text = { Text(action.label, color = if (action.destructive) tokens.destructive else Color.Unspecified) },
                            leadingIcon = action.icon.takeIf { it.isNotEmpty() }?.let { icon ->
                                { MaterialIcon(name = icon, contentDescription = null, tint = if (action.destructive) tokens.destructive else tokens.onSurface) }
                            },
                            onClick = { onAction(action, message); menuOpen = false },
                        )
                    }
                }
            }
        }

        if (showsTime) {
            Text(time, style = MaterialTheme.typography.labelSmall, color = tokens.onSurfaceVariant, modifier = Modifier.padding(4.dp))
        }

        when {
            message.failed -> Row(verticalAlignment = Alignment.CenterVertically) {
                MaterialIcon(name = "error", contentDescription = null, size = 16.dp, tint = tokens.destructive)
                Text(
                    configuration.notSentLabel,
                    style = MaterialTheme.typography.labelMedium,
                    color = tokens.destructive,
                    modifier = Modifier.padding(start = 4.dp),
                )
                if (configuration.onRetry != 0) {
                    TextButton(onClick = { onRetry(message) }, modifier = Modifier.heightIn(min = 48.dp)) {
                        Text(configuration.retryLabel, color = tokens.primary)
                    }
                }
            }
            message.statusLine.isNotEmpty() -> Text(
                message.statusLine,
                style = MaterialTheme.typography.labelSmall,
                color = tokens.onSurfaceVariant,
                modifier = Modifier.padding(horizontal = 4.dp, vertical = 2.dp),
            )
        }
    }
}

private fun chatBubbleShape(row: ChatRow.Message): RoundedCornerShape {
    // The tail corner sits at the bottom of the group's newest bubble, on the author's side.
    val joinedAbove = !row.startsGroup
    return if (row.outgoing) {
        RoundedCornerShape(
            topStart = BubbleRadius,
            topEnd = if (joinedAbove) TailRadius else BubbleRadius,
            bottomEnd = TailRadius,
            bottomStart = BubbleRadius,
        )
    } else {
        RoundedCornerShape(
            topStart = if (joinedAbove) TailRadius else BubbleRadius,
            topEnd = BubbleRadius,
            bottomEnd = BubbleRadius,
            bottomStart = TailRadius,
        )
    }
}

@Composable
private fun ChatImageGrid(images: List<ChatAttachment>, tokens: NativeUITokens, onOpen: (Int) -> Unit, onLongPress: () -> Unit) {
    if (images.size == 1) {
        ChatImageTile(images[0], tokens, Modifier.fillMaxWidth().aspectRatio((images[0].aspectRatio ?: 1f).coerceIn(0.5f, 2f)), onLongPress) { onOpen(0) }
        return
    }
    val shown = images.take(MAX_GRID_TILES)
    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
        shown.chunked(2).forEachIndexed { rowIndex, pair ->
            Row(horizontalArrangement = Arrangement.spacedBy(2.dp)) {
                pair.forEachIndexed { column, image ->
                    val index = rowIndex * 2 + column
                    Box(Modifier.weight(1f).aspectRatio(1f)) {
                        ChatImageTile(image, tokens, Modifier.fillMaxSize(), onLongPress) { onOpen(index) }
                        val extra = images.size - MAX_GRID_TILES
                        if (index == MAX_GRID_TILES - 1 && extra > 0) {
                            Box(
                                Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.45f)),
                                contentAlignment = Alignment.Center,
                            ) {
                                Text("+$extra", color = Color.White, style = MaterialTheme.typography.titleLarge)
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun ChatImageTile(image: ChatAttachment, tokens: NativeUITokens, modifier: Modifier, onLongPress: () -> Unit, onOpen: () -> Unit) {
    Box(modifier.background(tokens.outline).combinedClickableTap(onOpen, onLongPress)) {
        AsyncImage(
            model = image.imageModel,
            contentDescription = null,
            contentScale = ContentScale.Crop,
            modifier = Modifier.fillMaxSize(),
        )
        if (image.progress >= 0f) {
            CircularProgressIndicator(
                progress = { image.progress },
                color = Color.White,
                trackColor = Color.White.copy(alpha = 0.3f),
                modifier = Modifier.align(Alignment.Center).size(36.dp),
            )
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
private fun Modifier.combinedClickableTap(onTap: () -> Unit, onLongPress: () -> Unit): Modifier =
    combinedClickable(role = Role.Image, onClick = onTap, onLongClick = onLongPress)

/** One grey tick once sent, two once delivered, two in the accent once read. TalkBack reads the row's status instead. */
@Composable
private fun ChatTick(tick: String, tokens: NativeUITokens, modifier: Modifier = Modifier) {
    MaterialIcon(
        name = if (tick == "sent") "done" else "done_all",
        contentDescription = null,
        size = 16.dp,
        tint = if (tick == "read") tokens.primary else tokens.onSurfaceVariant,
        modifier = modifier,
    )
}

@Composable
private fun ChatFileRow(attachment: ChatAttachment, configuration: ChatRendererConfiguration, color: Color, onOpen: () -> Unit, onLongPress: () -> Unit) {
    val context = LocalContext.current
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
        modifier = Modifier
            .heightIn(min = 56.dp)
            .combinedClickableTap(onOpen, onLongPress)
            .padding(horizontal = 12.dp, vertical = 8.dp),
    ) {
        Box(contentAlignment = Alignment.Center, modifier = Modifier.size(40.dp)) {
            if (attachment.progress >= 0f) {
                CircularProgressIndicator(progress = { attachment.progress }, color = color, modifier = Modifier.size(36.dp))
            }
            MaterialIcon(name = chatFileIcon(attachment.mime), contentDescription = null, size = 24.dp, tint = color)
        }
        Column {
            Text(attachment.name.ifEmpty { attachment.id }, style = MaterialTheme.typography.bodyMedium, color = color, maxLines = 2)
            if (attachment.size > 0) {
                Text(
                    Formatter.formatShortFileSize(context, attachment.size),
                    style = MaterialTheme.typography.labelSmall,
                    color = color,
                    modifier = Modifier.alpha(0.75f),
                )
            }
        }
    }
}

internal fun chatFileIcon(mime: String): String = when {
    mime == "application/pdf" -> "picture_as_pdf"
    mime.startsWith("audio/") -> "audio_file"
    mime.startsWith("video/") -> "video_file"
    mime.startsWith("text/") -> "description"
    mime.contains("zip") || mime.contains("compressed") -> "folder_zip"
    else -> "insert_drive_file"
}

internal fun chatFileText(context: android.content.Context, attachment: ChatAttachment, configuration: ChatRendererConfiguration): String =
    attachment.accessibilityLabel.ifEmpty {
        configuration.fileLabel
            .replace(":name", attachment.name.ifEmpty { attachment.id })
            .replace(":size", if (attachment.size > 0) Formatter.formatShortFileSize(context, attachment.size) else "")
            .trimEnd(',', ' ')
    }

internal fun chatTime(message: ChatMessage, configuration: ChatRendererConfiguration): String =
    DateTimeFormatter.ofLocalizedTime(FormatStyle.SHORT)
        .withLocale(configuration.locale)
        .format(Instant.ofEpochMilli(message.sentAt).atZone(configuration.zone))

@Composable
private fun ChatDaySeparator(day: LocalDate, configuration: ChatRendererConfiguration, tokens: NativeUITokens) {
    val label = DateTimeFormatter.ofLocalizedDate(FormatStyle.MEDIUM).withLocale(configuration.locale).format(day)
    Box(Modifier.fillMaxWidth().padding(vertical = 12.dp), contentAlignment = Alignment.Center) {
        Text(
            label,
            style = MaterialTheme.typography.labelMedium,
            color = tokens.onSurfaceVariant,
            modifier = Modifier.semantics { heading() },
        )
    }
}

@Composable
private fun ChatTypingRow(text: String, tokens: NativeUITokens) {
    val context = LocalContext.current
    val reduceMotion = remember {
        Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
    }
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        modifier = Modifier
            .padding(horizontal = 12.dp, vertical = 8.dp)
            .semantics(mergeDescendants = true) {
                contentDescription = text
                liveRegion = LiveRegionMode.Polite
            },
    ) {
        Surface(shape = RoundedCornerShape(BubbleRadius), color = tokens.surfaceVariant) {
            Row(horizontalArrangement = Arrangement.spacedBy(4.dp), modifier = Modifier.padding(horizontal = 14.dp, vertical = 12.dp)) {
                val transition = rememberInfiniteTransition(label = "typing")
                repeat(3) { dot ->
                    val alpha = if (reduceMotion) 0.6f else transition.animateFloat(
                        initialValue = 0.3f,
                        targetValue = 1f,
                        animationSpec = infiniteRepeatable(tween(600, delayMillis = dot * 150), RepeatMode.Reverse),
                        label = "dot$dot",
                    ).value
                    Box(Modifier.size(7.dp).alpha(alpha).background(tokens.onSurfaceVariant, CircleShape))
                }
            }
        }
        Text(text, style = MaterialTheme.typography.labelMedium, color = tokens.onSurfaceVariant)
    }
}

@Composable
private fun ChatImageViewer(images: List<ChatAttachment>, initial: Int, closeLabel: String, onDismiss: () -> Unit) {
    Dialog(onDismissRequest = onDismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        val pager = rememberPagerState(initialPage = initial.coerceIn(0, (images.size - 1).coerceAtLeast(0))) { images.size }
        Box(Modifier.fillMaxSize().background(Color.Black)) {
            HorizontalPager(state = pager, modifier = Modifier.fillMaxSize()) { page ->
                var scale by remember { mutableFloatStateOf(1f) }
                BoxWithConstraints(
                    Modifier.fillMaxSize().pointerInput(Unit) {
                        detectTransformGestures { _, _, zoom, _ -> scale = (scale * zoom).coerceIn(1f, 4f) }
                    },
                ) {
                    AsyncImage(
                        model = images[page].imageModel,
                        contentDescription = images[page].accessibilityLabel.ifEmpty { images[page].name },
                        contentScale = ContentScale.Fit,
                        modifier = Modifier.fillMaxSize().graphicsLayer { scaleX = scale; scaleY = scale },
                    )
                }
            }
            Surface(
                onClick = onDismiss,
                shape = CircleShape,
                color = Color.Black.copy(alpha = 0.5f),
                contentColor = Color.White,
                modifier = Modifier.align(Alignment.TopEnd).padding(16.dp).size(48.dp),
            ) {
                Box(contentAlignment = Alignment.Center) { MaterialIcon(name = "close", contentDescription = closeLabel) }
            }
        }
    }
}
