package dev.firstlightui.plugins.firstlight_ui.ui

import android.provider.Settings
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.snap
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.draggable
import androidx.compose.foundation.gestures.rememberDraggableState
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ListItem
import androidx.compose.material3.MenuDefaults
import androidx.compose.material3.ListItemDefaults
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.minimumInteractiveComponentSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.disabled
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.onLongClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpOffset
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.semantics.stateDescription
import coil3.compose.AsyncImage
import com.nativephp.mobile.ui.MaterialIcon
import com.nativephp.plugins.native_ui.NativeUITokens
import kotlinx.coroutines.delay
import kotlin.math.roundToInt

enum class FirstlightListItemLeadingType(val wireName: String) {
    None(""),
    Icon("icon"),
    Avatar("avatar"),
    Monogram("monogram"),
    Label("label");

    companion object {
        fun fromWire(value: String): FirstlightListItemLeadingType = entries.firstOrNull {
            it.wireName == value
        } ?: None
    }
}

enum class FirstlightListItemTrailingType(val wireName: String) {
    None(""),
    Icon("icon"),
    Text("text"),
    Status("status");

    companion object {
        fun fromWire(value: String): FirstlightListItemTrailingType = entries.firstOrNull {
            it.wireName == value
        } ?: None
    }
}

val FIRSTLIGHT_LIST_ITEM_MINIMUM_TARGET: Dp = 48.dp

/**
 * True when the row sits directly in a List or List Section, Mobile UI's or Firstlight's, so
 * it paints the surface colour. Elsewhere a row paints no container, as on iOS, so a rounded
 * parent's background and corners show through: Compose layouts don't clip their children
 * to rounded corners.
 */
internal val LocalFirstlightListRow = staticCompositionLocalOf { false }
const val FIRSTLIGHT_LIST_ITEM_LEADING_CONTENT_DECORATIVE = true
const val FIRSTLIGHT_LIST_ITEM_TRAILING_CONTENT_DECORATIVE = true

internal fun firstlightListItemDescription(
    headline: String,
    supporting: String,
    accessibilityLabel: String,
    accessibilityHint: String,
): String {
    val parts = if (accessibilityLabel.isNotBlank()) {
        listOf(accessibilityLabel, accessibilityHint)
    } else {
        listOf(headline, supporting, accessibilityHint)
    }

    return parts.map(String::trim).filter(String::isNotEmpty).fold("") { description, part ->
        when {
            description.isEmpty() -> part
            description.last() in ".!?…。！？" -> "$description $part"
            else -> "$description. $part"
        }
    }
}

@Composable
fun FirstlightListItemControl(
    configuration: ListItemRendererConfiguration,
    tokens: NativeUITokens,
    onPress: () -> Unit,
    modifier: Modifier = Modifier,
    onAction: (Int) -> Unit = {},
) {
    val activate: (Int) -> Unit = { callbackId ->
        if (configuration.actionEvent(callbackId) != null) onAction(callbackId)
    }
    val hasLeading = configuration.leadingActions.isNotEmpty()
    val hasTrailing = configuration.trailingActions.isNotEmpty()
    val swipeable = configuration.enabled && (hasLeading || hasTrailing)
    val context = LocalContext.current
    var hint by remember(configuration.nodeId) {
        val preview = swipeable && configuration.swipeHint &&
            Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) > 0f
        mutableStateOf(if (preview) Animatable(0f) else null)
    }
    // Animate only the visual fraction. Never open a drawer or move the row's hit target.
    hint?.let { motion ->
        LaunchedEffect(motion, swipeable, configuration.swipeHint, hasLeading, hasTrailing) {
            try {
                if (!swipeable || !configuration.swipeHint) return@LaunchedEffect
                delay(400)
                suspend fun reveal(target: Float) {
                    motion.animateTo(target, tween(220))
                    delay(160)
                    motion.animateTo(0f, tween(220))
                }
                if (hasTrailing) reveal(-1f)
                if (hasLeading) reveal(1f)
            } finally {
                hint = null
            }
        }
    }
    if (!swipeable) {
        FirstlightListItemContent(configuration, tokens, onPress, modifier, activate, opaque = false)
        return
    }

    val density = LocalDensity.current
    val direction = if (LocalLayoutDirection.current == LayoutDirection.Rtl) -1f else 1f
    var offset by remember(configuration) { mutableFloatStateOf(0f) }
    var dragging by remember(configuration) { mutableStateOf(false) }
    val animatedOffset by animateFloatAsState(offset, if (dragging) snap() else spring(), label = "list-item-reveal")
    val textMeasurer = rememberTextMeasurer()
    val labelStyle = MaterialTheme.typography.labelLarge

    // Keep the observer attached through up so the same pointer can drag the row.
    val observeTouch = if (configuration.swipeHint) Modifier.pointerInput(configuration.nodeId) {
        awaitPointerEventScope {
            awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
            hint = null
        }
    } else Modifier
    BoxWithConstraints(modifier = modifier.clipToBounds().then(observeTouch)) {
        val widestLabel = (configuration.leadingActions + configuration.trailingActions).maxOf { action ->
            textMeasurer.measure(AnnotatedString(action.label), style = labelStyle).size.width
        }
        val actionWidth = with(density) { (widestLabel.toDp() + 16.dp).coerceAtLeast(88.dp).coerceAtMost(maxWidth) }
        val leadingWidth = with(density) { (actionWidth * configuration.leadingActions.size).coerceAtMost(maxWidth).toPx() }
        val trailingWidth = with(density) { (actionWidth * configuration.trailingActions.size).coerceAtMost(maxWidth).toPx() }
        val hintOffset = (hint?.value ?: 0f) * with(density) { minOf(64.dp, maxWidth / 4).toPx() }
        val reveal = offset + hintOffset
        val actions = if (reveal > 0) configuration.leadingActions else configuration.trailingActions.asReversed()
        if (reveal != 0f) {
            Row(
                modifier = Modifier
                    .matchParentSize()
                    .then(if (hintOffset != 0f) Modifier.clearAndSetSemantics {} else Modifier),
                horizontalArrangement = if (reveal > 0) Arrangement.Start else Arrangement.End,
            ) {
                Row(
                    modifier = Modifier
                        .width(with(density) { (if (reveal > 0) leadingWidth else trailingWidth).toDp() })
                        .fillMaxHeight()
                        .horizontalScroll(rememberScrollState(), reverseScrolling = reveal < 0),
                ) {
                    actions.forEach { action ->
                        val destructive = action.role == "destructive"
                        val background = if (destructive) tokens.destructive else tokens.primary
                        val foreground = if (destructive) tokens.onDestructive else tokens.onPrimary
                        CompositionLocalProvider(LocalContentColor provides foreground) {
                            Column(
                                modifier = Modifier
                                    .width(actionWidth)
                                    .fillMaxHeight()
                                    .background(background)
                                    .clickable(enabled = hintOffset == 0f, role = Role.Button) {
                                        offset = 0f
                                        activate(action.callbackId)
                                    }
                                    .padding(8.dp),
                                horizontalAlignment = Alignment.CenterHorizontally,
                                verticalArrangement = Arrangement.spacedBy(4.dp, Alignment.CenterVertically),
                            ) {
                                if (action.icon.isNotEmpty()) {
                                    // Core renders icons as text in a fixed 24dp box.
                                    // Scale action labels, not the decorative icon font.
                                    CompositionLocalProvider(LocalDensity provides Density(density.density, 1f)) {
                                        MaterialIcon(action.icon, contentDescription = null, modifier = Modifier.size(24.dp))
                                    }
                                }
                                Text(action.label, color = foreground, style = MaterialTheme.typography.labelLarge,
                                    textAlign = TextAlign.Center, maxLines = 2, overflow = TextOverflow.Ellipsis)
                            }
                        }
                    }
                }
            }
        }
        FirstlightListItemContent(
            configuration, tokens,
            onPress = { if (offset != 0f) offset = 0f else onPress() },
            modifier = Modifier
                .offset { IntOffset(animatedOffset.roundToInt(), 0) }
                .heightIn(min = 64.dp * density.fontScale.coerceAtLeast(1f))
                .draggable(
                    state = rememberDraggableState { delta ->
                        offset = (offset + delta * direction).coerceIn(-trailingWidth, leadingWidth)
                    },
                    orientation = Orientation.Horizontal,
                    onDragStarted = { dragging = true },
                    onDragStopped = {
                        dragging = false
                        offset = when {
                            offset > leadingWidth / 2 -> leadingWidth
                            offset < -trailingWidth / 2 -> -trailingWidth
                            else -> 0f
                        }
                    },
                ),
            onAction = activate,
            // Revealed actions sit under the row, so it covers them while it moves.
            opaque = reveal != 0f || animatedOffset != 0f,
            hintOffset = hintOffset,
        )
    }
}

@Composable
private fun FirstlightListItemContent(
    configuration: ListItemRendererConfiguration,
    tokens: NativeUITokens,
    onPress: () -> Unit,
    modifier: Modifier,
    onAction: (Int) -> Unit,
    opaque: Boolean,
    hintOffset: Float = 0f,
) {
    val description = firstlightListItemDescription(
        headline = listOf(
            configuration.leadingValue.takeIf { configuration.leadingType == FirstlightListItemLeadingType.Label }.orEmpty(),
            configuration.headline,
            configuration.trailingValue.takeIf { configuration.trailingType == FirstlightListItemTrailingType.Status }.orEmpty(),
        ).filter(String::isNotEmpty).joinToString(". "),
        supporting = configuration.supporting,
        accessibilityLabel = configuration.accessibilityLabel,
        accessibilityHint = configuration.accessibilityHint,
    )
    val enabled = configuration.enabled
    val isDark = isSystemInDarkTheme()
    val hasMenu = configuration.hasContextMenu
    val isRtl = LocalLayoutDirection.current == LayoutDirection.Rtl
    // Republishing the menu or disabling the row closes an open menu.
    var menuExpanded by remember(configuration.contextMenu, hasMenu) { mutableStateOf(false) }
    var menuAnchor by remember { mutableStateOf(Offset.Zero) }
    var rowSize by remember { mutableStateOf(IntSize.Zero) }
    val accessibilityActions = buildList {
        (configuration.leadingActions + configuration.trailingActions).forEach { add(it.label to it.callbackId) }
        // Enabled menu items are direct screen-reader actions; no long press needed.
        if (hasMenu) configuration.contextMenu.filter { it.enabled }.forEach { add(it.label to it.callbackId) }
    }
    val rowModifier = modifier
        .minimumInteractiveComponentSize()
        .onSizeChanged { rowSize = it }
        .then(
            if (hasMenu) {
                Modifier.pointerInput(Unit) {
                    // Observe, never consume, the press so the menu opens at the touch point.
                    awaitEachGesture {
                        menuAnchor = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial).position
                    }
                }
            } else {
                Modifier
            },
        )
        .combinedClickable(
            enabled = enabled,
            role = Role.Button,
            onClick = onPress,
            onLongClick = if (hasMenu) ({ menuExpanded = true }) else null,
        )
        .clearAndSetSemantics {
            contentDescription = description
            if (configuration.state != "normal" && configuration.stateLabel.isNotEmpty()) {
                stateDescription = configuration.stateLabel
            }
            role = Role.Button
            if (!enabled) {
                disabled()
            } else if (accessibilityActions.isNotEmpty()) {
                customActions = accessibilityActions.map { (label, callbackId) ->
                    CustomAccessibilityAction(label) {
                        if (configuration.actionEvent(callbackId) == null) false else {
                            onAction(callbackId)
                            true
                        }
                    }
                }
            }
            onClick {
                if (enabled) {
                    onPress()
                    true
                } else {
                    false
                }
            }
            if (hasMenu) {
                onLongClick {
                    // Assistive long press anchors the menu below the row's logical start.
                    menuAnchor = Offset(if (isRtl) rowSize.width.toFloat() else 0f, rowSize.height.toFloat())
                    menuExpanded = true
                    true
                }
            }
        }
        .alpha(if (configuration.disabled) 0.5f else 1f)

    Box(modifier = if (hintOffset == 0f) rowModifier else rowModifier.offset { IntOffset(hintOffset.roundToInt(), 0) }) {
        val containerColor = if (opaque || LocalFirstlightListRow.current) tokens.surface else Color.Transparent
        FirstlightListItemRow(configuration, tokens, isDark, containerColor)
        if (hasMenu) {
            val density = LocalDensity.current
            DropdownMenu(
                expanded = menuExpanded,
                onDismissRequest = { menuExpanded = false },
                // Offsets are relative to the row's bottom logical-start corner.
                offset = with(density) {
                    DpOffset(
                        (if (isRtl) rowSize.width - menuAnchor.x else menuAnchor.x).toDp(),
                        (menuAnchor.y - rowSize.height).toDp(),
                    )
                },
            ) {
                configuration.contextMenu.forEach { item ->
                    val destructive = item.role == "destructive"
                    DropdownMenuItem(
                        text = { Text(item.label) },
                        onClick = {
                            menuExpanded = false
                            onAction(item.callbackId)
                        },
                        enabled = item.enabled,
                        leadingIcon = if (item.icon.isEmpty()) null else ({
                            // Core renders icons as text; scale the label, not the glyph.
                            CompositionLocalProvider(LocalDensity provides Density(density.density, 1f)) {
                                MaterialIcon(item.icon, contentDescription = null, modifier = Modifier.size(24.dp))
                            }
                        }),
                        colors = if (destructive) {
                            MenuDefaults.itemColors(textColor = tokens.destructive, leadingIconColor = tokens.destructive)
                        } else {
                            MenuDefaults.itemColors()
                        },
                    )
                }
            }
        }
    }
}

@Composable
private fun FirstlightListItemRow(
    configuration: ListItemRendererConfiguration,
    tokens: NativeUITokens,
    isDark: Boolean,
    containerColor: Color,
) {
    // At large text a trailing status or text squeezes the supporting line until words break
    // mid-word, so it moves under the supporting text instead.
    val stackedStatus = (configuration.trailingType == FirstlightListItemTrailingType.Status ||
        configuration.trailingType == FirstlightListItemTrailingType.Text) && LocalDensity.current.fontScale >= 1.5f
    ListItem(
        headlineContent = {
            Text(
                text = configuration.headline,
                style = MaterialTheme.typography.bodyLarge,
                textDecoration = if (configuration.state == "pending-removal") TextDecoration.LineThrough else null,
            )
        },
        modifier = Modifier.fillMaxWidth(),
        supportingContent = if (configuration.supporting.isNotEmpty() || stackedStatus) {
            {
                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    if (configuration.supporting.isNotEmpty()) {
                        Text(
                            text = configuration.supporting,
                            style = MaterialTheme.typography.bodyMedium,
                            textDecoration = if (configuration.state == "pending-removal") TextDecoration.LineThrough else null,
                        )
                    }
                    if (stackedStatus) firstlightListItemTrailingContent(configuration, tokens, isDark)?.invoke()
                }
            }
        } else {
            null
        },
        leadingContent = firstlightListItemLeadingContent(configuration, tokens),
        trailingContent = if (stackedStatus) null else firstlightListItemTrailingContent(configuration, tokens, isDark),
        colors = ListItemDefaults.colors(
            containerColor = containerColor,
            headlineColor = if (configuration.state == "provisional") tokens.onSurfaceVariant else tokens.onSurface,
            supportingColor = tokens.onSurfaceVariant,
            leadingIconColor = firstlightListItemIconColor(
                configuration.leadingIconColor, configuration.leadingIconTone,
                tokens, configuration.warningColors, isDark, tokens.primary,
            ),
            trailingIconColor = firstlightListItemIconColor(
                configuration.trailingIconColor, configuration.trailingIconTone,
                tokens, configuration.warningColors, isDark, tokens.onSurfaceVariant,
            ),
        ),
    )
}

private fun firstlightListItemLeadingContent(
    configuration: ListItemRendererConfiguration,
    tokens: NativeUITokens,
): (@Composable () -> Unit)? = when (configuration.leadingType) {
    FirstlightListItemLeadingType.None -> null
    FirstlightListItemLeadingType.Label -> ({
        Text(configuration.leadingValue, style = MaterialTheme.typography.labelLarge, color = tokens.onSurfaceVariant)
    })
    FirstlightListItemLeadingType.Icon -> ({
        MaterialIcon(
            name = firstlightDirectionalIconName(configuration.leadingValue),
            contentDescription = null,
            modifier = Modifier.size(24.dp),
        )
    })
    FirstlightListItemLeadingType.Avatar -> ({
        AsyncImage(
            model = configuration.leadingValue,
            contentDescription = null,
            modifier = Modifier
                .size(40.dp)
                .clip(CircleShape),
            contentScale = ContentScale.Crop,
        )
    })
    FirstlightListItemLeadingType.Monogram -> ({
        Box(
            modifier = Modifier
                .size(40.dp)
                .background(tokens.primary, CircleShape),
            contentAlignment = Alignment.Center,
        ) {
            Text(
                text = configuration.leadingValue.uppercase(),
                color = tokens.onPrimary,
                fontSize = 14.sp,
                fontWeight = FontWeight.SemiBold,
                textAlign = TextAlign.Center,
                maxLines = 1,
            )
        }
    })
}

private fun firstlightListItemTrailingContent(
    configuration: ListItemRendererConfiguration,
    tokens: NativeUITokens,
    isDark: Boolean,
): (@Composable () -> Unit)? = when (configuration.trailingType) {
    FirstlightListItemTrailingType.None -> null
    FirstlightListItemTrailingType.Status -> ({
        FirstlightStatusLabelControl(
            label = configuration.trailingValue,
            colors = resolveStatusLabelTokenColors(tokens, StatusLabelTone.fromWire(configuration.statusTone), configuration.warningColors, isDark),
            accessibilityDescription = configuration.trailingValue,
        )
    })
    FirstlightListItemTrailingType.Icon -> ({
        MaterialIcon(
            name = firstlightDirectionalIconName(configuration.trailingValue),
            contentDescription = null,
            modifier = Modifier.size(24.dp),
        )
    })
    FirstlightListItemTrailingType.Text -> ({
        Text(
            text = configuration.trailingValue,
            style = MaterialTheme.typography.labelLarge,
        )
    })
}

internal fun firstlightListItemIconColor(
    explicit: String, tone: String, tokens: NativeUITokens,
    warningColors: FirstlightWarningColors, isDark: Boolean, fallback: Color,
): Color {
    if (explicit.startsWith("#")) {
        val hex = if (explicit.length == 4) "#" + explicit.drop(1).map { "$it$it" }.joinToString("") else explicit
        try { return Color(android.graphics.Color.parseColor(hex)) }
        catch (_: IllegalArgumentException) { /* Malformed native frames fall back to tone. */ }
    }
    return when (tone) {
        "neutral" -> tokens.onSurfaceVariant
        "info" -> tokens.primary
        "success" -> tokens.success
        "warning" -> warningColors.resolve(isDark).first
        "danger" -> tokens.destructive
        else -> fallback
    }
}
