package dev.firstlightui.plugins.firstlight_ui.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.indication
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilledIconButton
import androidx.compose.material3.IconButton
import androidx.compose.material3.IconButtonDefaults
import androidx.compose.material3.ListItem
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.ripple
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import coil3.compose.AsyncImage
import com.nativephp.mobile.ui.MaterialIcon
import com.nativephp.plugins.native_ui.NativeUITokens
import java.io.File

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun FirstlightChatComposerControl(
    state: ChatComposerRendererState,
    tokens: NativeUITokens,
    chooserOpen: Boolean,
    onValueChange: (TextFieldValue) -> Unit,
    onSend: () -> Unit,
    onAttach: () -> Unit,
    onChooseSource: (String) -> Unit,
    onDismissChooser: () -> Unit,
    onRemove: (ChatComposerAttachment) -> Unit,
    modifier: Modifier = Modifier,
    fieldModifier: Modifier = Modifier,
) {
    val configuration = state.configuration
    val enabled = !configuration.disabled

    Column(modifier.fillMaxWidth().testTag("firstlight-chat-composer")) {
        val tray = state.visibleAttachments
        if (tray.isNotEmpty() || state.pendingPicks > 0) {
            LazyRow(
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                modifier = Modifier.fillMaxWidth().padding(start = 56.dp, end = 8.dp, top = 8.dp),
            ) {
                items(tray, key = { it.path }) { attachment ->
                    ChatComposerTile(attachment, configuration, tokens, enabled, onRemove = { onRemove(attachment) })
                }
                items(state.pendingPicks) {
                    Box(Modifier.size(64.dp).clip(RoundedCornerShape(12.dp)).background(tokens.surfaceVariant))
                }
            }
        }

        Row(
            verticalAlignment = Alignment.Bottom,
            horizontalArrangement = Arrangement.spacedBy(4.dp),
            modifier = Modifier.fillMaxWidth().padding(horizontal = 4.dp, vertical = 6.dp),
        ) {
            if (configuration.sources.isNotEmpty()) {
                IconButton(
                    onClick = onAttach,
                    enabled = enabled,
                    modifier = Modifier.size(48.dp),
                    colors = IconButtonDefaults.iconButtonColors(contentColor = tokens.primary, disabledContentColor = tokens.onSurfaceVariant),
                ) {
                    MaterialIcon(name = "add_circle", contentDescription = configuration.attachLabel)
                }
            }

            OutlinedTextField(
                value = state.draft,
                onValueChange = onValueChange,
                enabled = enabled,
                maxLines = configuration.maxLines,
                shape = RoundedCornerShape(24.dp),
                placeholder = configuration.placeholder.takeIf(String::isNotEmpty)?.let { { Text(it) } },
                colors = OutlinedTextFieldDefaults.colors(unfocusedBorderColor = firstlightInputOutline(tokens)),
                modifier = fieldModifier
                    .weight(1f)
                    .heightIn(min = 48.dp)
                    .semantics {
                        contentDescription = listOf(configuration.label, configuration.accessibilityHint)
                            .filter(String::isNotEmpty).joinToString(". ")
                    },
            )

            FilledIconButton(
                onClick = onSend,
                enabled = state.canSend,
                modifier = Modifier.size(48.dp),
                colors = IconButtonDefaults.filledIconButtonColors(
                    containerColor = tokens.primary,
                    contentColor = tokens.onPrimary,
                    disabledContainerColor = tokens.surfaceVariant,
                    disabledContentColor = tokens.onSurfaceVariant,
                ),
            ) {
                MaterialIcon(name = "send", contentDescription = configuration.sendLabel)
            }
        }
    }

    if (chooserOpen) {
        ModalBottomSheet(onDismissRequest = onDismissChooser) {
            Column(Modifier.navigationBarsPadding().padding(bottom = 8.dp)) {
                configuration.sources.forEach { source ->
                    val (label, icon) = when (source) {
                        "photos" -> configuration.photoLibraryLabel to "photo_library"
                        "camera" -> configuration.cameraLabel to "photo_camera"
                        else -> configuration.browseFilesLabel to "folder_open"
                    }
                    Surface(onClick = { onChooseSource(source) }, color = Color.Transparent) {
                        ListItem(
                            headlineContent = { Text(label) },
                            leadingContent = { MaterialIcon(name = icon, contentDescription = null) },
                            modifier = Modifier.heightIn(min = 56.dp),
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun ChatComposerTile(
    attachment: ChatComposerAttachment,
    configuration: ChatComposerRendererConfiguration,
    tokens: NativeUITokens,
    enabled: Boolean,
    onRemove: () -> Unit,
) {
    // The tile plus half the badge, so the badge can straddle the tile's top-trailing corner as on iOS.
    Box(Modifier.size(75.dp)) {
        Surface(
            shape = RoundedCornerShape(12.dp),
            color = tokens.surfaceVariant,
            modifier = Modifier.size(64.dp).align(Alignment.BottomStart),
        ) {
            if (attachment.isImage) {
                AsyncImage(model = File(attachment.path), contentDescription = attachment.name, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
            } else {
                Column(
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.Center,
                    modifier = Modifier.padding(4.dp).semantics(mergeDescendants = true) {},
                ) {
                    MaterialIcon(name = chatFileIcon(attachment.mime), contentDescription = null, tint = tokens.onSurfaceVariant)
                    Text(attachment.name, style = MaterialTheme.typography.labelSmall, maxLines = 1, overflow = TextOverflow.Ellipsis, color = tokens.onSurface)
                }
            }
        }
        if (attachment.onRemove != 0 && enabled) {
            // The visible badge is small; the touch target around it meets 48 dp. The badge sits in the target's
            // top-trailing corner, which puts its centre on the tile's corner. Not an IconButton: that clips its
            // content to a 40 dp circle around its own centre, which cut the badge. The ripple draws on the badge.
            val interactions = remember { MutableInteractionSource() }
            Box(
                contentAlignment = Alignment.TopEnd,
                modifier = Modifier
                    .align(Alignment.TopEnd)
                    .size(48.dp)
                    .clickable(interactionSource = interactions, indication = null, role = Role.Button, onClick = onRemove),
            ) {
                Box(
                    Modifier.size(22.dp).clip(CircleShape).background(tokens.onSurface).indication(interactions, ripple()),
                    contentAlignment = Alignment.Center,
                ) {
                    MaterialIcon(
                        name = "close",
                        contentDescription = configuration.removeAttachmentLabel.replace(":name", attachment.name),
                        size = 14.dp,
                        tint = tokens.surface,
                    )
                }
            }
        }
    }
}
