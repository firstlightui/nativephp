package dev.firstlightui.plugins.firstlight_ui.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ColorScheme
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Snackbar
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.text
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nativephp.mobile.ui.nativerender.NativeUINode
import com.nativephp.plugins.native_ui.NativeUITheme
import com.nativephp.plugins.native_ui.NativeUITokens

class FeedbackCenterAnnouncementState {
    private var announcedId: String? = null
    var snapshot: String? = null
        private set

    fun update(visible: FeedbackCenterItemConfiguration?) {
        if (visible == null) {
            announcedId = null
            snapshot = null
        } else if (announcedId != visible.feedbackId) {
            announcedId = visible.feedbackId
            snapshot = visible.message
        }
    }

    fun consume(visibleId: String?): Boolean {
        if (visibleId == null) {
            announcedId = null
            snapshot = null
            return false
        }
        if (announcedId == visibleId) return false
        announcedId = visibleId
        return true
    }
}

enum class FeedbackCenterToneColorRole {
    InverseSurface,
    Warning,
}

data class FeedbackCenterRenderingPolicy(val tone: FeedbackCenterTone) {
    val colorRole: FeedbackCenterToneColorRole = when (tone) {
        // A Material snackbar is an inverse surface whatever it reports, as iOS keeps one
        // neutral material; the tone shows in the icon's shape and colour. Warning keeps the
        // shared warning surface on both platforms.
        FeedbackCenterTone.Warning -> FeedbackCenterToneColorRole.Warning
        else -> FeedbackCenterToneColorRole.InverseSurface
    }
    val iconTestTag: String = "firstlight-feedback-tone-${tone.wireName}"

    companion object {
        const val ReflowFontScale = 1.5f

        /** The action sits beside the message, which wraps, until large text needs the room. */
        fun actionOnNewLine(fontScale: Float): Boolean = fontScale >= ReflowFontScale

        // NativePHP's Scaffold is inside the root host. Reserve the expanded bar
        // even while scrolling, so a returning title can't cover the snackbar.
        @OptIn(ExperimentalMaterial3Api::class)
        fun topBarHeight(root: NativeUINode, density: Density): Dp {
            if (root.props.getBool("hide_nav_bar")) return 0.dp
            val tabs = root.type == "native_root_tabs"
            if (!tabs && root.type != "native_root_stack") return 0.dp
            val prefix = if (tabs) "nav_" else ""
            val title = root.props.getString("${prefix}title").isNotEmpty()
            val text = title || root.props.getString("${prefix}subtitle").isNotEmpty()
            val custom = root.children.any { it.type == "top_bar_title" }
            val search = root.props.getString("${prefix}search_placeholder").isNotEmpty() &&
                !(tabs && root.children.any { it.type == "bottom_nav_item" && it.props.getBool("search") })
            if (tabs && !title && !custom && !search && !root.props.getBool("nav_back") &&
                root.children.none { it.type == "top_bar_action" } &&
                (root.atTabRoot() || root.props.getInt("stack_depth") <= 1)) return 0.dp

            val large = text && root.props.getString("${prefix}display_mode") == "large"
            val bar = if (large) TopAppBarDefaults.LargeAppBarExpandedHeight else TopAppBarDefaults.TopAppBarExpandedHeight
            // Inline search below a title: 8 dp outer and 12 dp inner vertical padding per side.
            return if (search && (text || custom)) bar + 40.dp + with(density) { maxOf(20.dp, 24.sp.toDp()) } else bar
        }

        /**
         * The tab bar NativePHP draws inside the content this host wraps: Material's 80 dp
         * navigation bar, or Firstlight's tab bar when the layout selects it. The snackbar sits
         * above it.
         */
        fun tabBarHeight(root: NativeUINode, imeVisible: Boolean, screenHeightDp: Int): Dp {
            val tabs = root.takeIf { it.type == "native_root_tabs" } ?: return 0.dp
            val hidden = tabs.props.getBool("hide_tab_bar") || tabs.children.none { it.type == "bottom_nav_item" }
            if (tabs.props.getString("tab_presentation_id") == FirstlightTabBar.IDENTIFIER) {
                return FirstlightTabBar.form(hidden, imeVisible, screenHeightDp).height
            }
            return if (hidden) 0.dp else 80.dp
        }
    }
}

internal data class FeedbackCenterColors(
    val container: Color,
    val content: Color,
    val action: Color,
    val dismiss: Color,
    val accent: Color,
)

@Composable
internal fun feedbackCenterColors(tone: FeedbackCenterTone, warningColors: FirstlightWarningColors): FeedbackCenterColors =
    feedbackCenterColors(
        tone,
        MaterialTheme.colorScheme,
        if (isSystemInDarkTheme()) NativeUITheme.dark else NativeUITheme.light,
        warningColors,
        isSystemInDarkTheme(),
    )

internal fun feedbackCenterColors(
    tone: FeedbackCenterTone,
    scheme: ColorScheme,
    tokens: NativeUITokens,
    warningColors: FirstlightWarningColors = FirstlightWarningColors(),
    isDark: Boolean = false,
    inverseTheme: NativeUITokens = if (isDark) NativeUITheme.light else NativeUITheme.dark,
): FeedbackCenterColors {
    val warning = resolveStatusLabelTokenColors(tokens, StatusLabelTone.Warning, warningColors, isDark)
    return when (FeedbackCenterRenderingPolicy(tone).colorRole) {
        FeedbackCenterToneColorRole.InverseSurface -> {
            // The inverse surface takes the opposite appearance's tone colour, which is
            // made for that background; an icon below 3:1 falls back to the text colour.
            // Mobile UI maps inversePrimary to primary, which is low contrast on the inverse
            // surface; the opposite appearance's primary is made for it, as Material intends.
            val action = inverseTheme.primary.takeIf {
                statusLabelContrastRatio(it.compositeOver(scheme.inverseSurface), scheme.inverseSurface) >= 4.5f
            } ?: scheme.inverseOnSurface
            val toneColor = when (tone) {
                FeedbackCenterTone.Success -> inverseTheme.success
                FeedbackCenterTone.Danger -> inverseTheme.destructive
                else -> action
            }
            FeedbackCenterColors(
                container = scheme.inverseSurface,
                content = scheme.inverseOnSurface,
                action = action,
                dismiss = scheme.inverseOnSurface,
                accent = toneColor.takeIf {
                    statusLabelContrastRatio(it.compositeOver(scheme.inverseSurface), scheme.inverseSurface) >= 3f
                } ?: scheme.inverseOnSurface,
            )
        }
        FeedbackCenterToneColorRole.Warning -> FeedbackCenterColors(
            container = warning.background,
            content = warning.foreground,
            action = warning.foreground,
            dismiss = warning.foreground,
            accent = warning.foreground,
        )
    }
}

@Composable
fun FirstlightFeedbackCenterControl(
    configuration: FeedbackCenterItemConfiguration,
    announcementMessage: String = configuration.message,
    actionOnNewLine: Boolean,
    onAction: () -> Unit,
    onDismiss: () -> Unit,
    onFocusChanged: (Boolean) -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = feedbackCenterColors(configuration.tone, configuration.warningColors)
    var actionFocused by remember(configuration.feedbackId) { mutableStateOf(false) }
    var dismissFocused by remember(configuration.feedbackId) { mutableStateOf(false) }

    Snackbar(
        modifier = modifier.testTag("firstlight-feedback-snackbar"),
            action = if (configuration.hasAction) {
                {
                    TextButton(
                        onClick = onAction,
                        modifier = Modifier
                            .defaultMinSize(minWidth = 48.dp, minHeight = 48.dp)
                            .onFocusChanged {
                                actionFocused = it.isFocused
                                onFocusChanged(actionFocused || dismissFocused)
                            },
                        colors = ButtonDefaults.textButtonColors(contentColor = colors.action),
                    ) {
                        Text(configuration.actionLabel.orEmpty())
                    }
                }
            } else null,
            dismissAction = if ((configuration.hold || configuration.hasAction) && configuration.manualCallback != null) {
                {
                    IconButton(
                        onClick = onDismiss,
                        modifier = Modifier
                            .size(48.dp)
                            .onFocusChanged {
                                dismissFocused = it.isFocused
                                onFocusChanged(actionFocused || dismissFocused)
                            }
                            .semantics {
                                contentDescription = configuration.dismissA11yLabel
                            },
                    ) {
                        DismissIcon(colors.dismiss)
                    }
                }
            } else null,
            actionOnNewLine = actionOnNewLine,
            containerColor = colors.container,
            contentColor = colors.content,
            actionContentColor = colors.action,
            dismissActionContentColor = colors.dismiss,
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            ToneIcon(configuration.tone, colors.accent)
            Spacer(Modifier.width(12.dp))
            Box(
                Modifier.clearAndSetSemantics {
                    text = AnnotatedString(announcementMessage)
                },
            ) {
                Text(configuration.message)
            }
        }
    }
}

@Composable
private fun ToneIcon(tone: FeedbackCenterTone, color: Color) {
    val renderingPolicy = FeedbackCenterRenderingPolicy(tone)
    Canvas(
        Modifier
            .size(20.dp)
            .testTag(renderingPolicy.iconTestTag)
            .clearAndSetSemantics {},
    ) {
        val stroke = Stroke(width = size.minDimension * 0.1f, cap = StrokeCap.Round)
        drawCircle(color = color, style = stroke)
        when (tone) {
            FeedbackCenterTone.Success -> {
                drawLine(color, Offset(size.width * .28f, size.height * .52f), Offset(size.width * .44f, size.height * .68f), strokeWidth = stroke.width, cap = StrokeCap.Round)
                drawLine(color, Offset(size.width * .44f, size.height * .68f), Offset(size.width * .74f, size.height * .34f), strokeWidth = stroke.width, cap = StrokeCap.Round)
            }
            FeedbackCenterTone.Warning -> {
                drawLine(color, Offset(size.width * .5f, size.height * .28f), Offset(size.width * .5f, size.height * .58f), strokeWidth = stroke.width, cap = StrokeCap.Round)
                drawCircle(color, size.minDimension * .055f, Offset(size.width * .5f, size.height * .73f))
            }
            FeedbackCenterTone.Danger -> {
                drawLine(color, Offset(size.width * .34f, size.height * .34f), Offset(size.width * .66f, size.height * .66f), strokeWidth = stroke.width, cap = StrokeCap.Round)
                drawLine(color, Offset(size.width * .66f, size.height * .34f), Offset(size.width * .34f, size.height * .66f), strokeWidth = stroke.width, cap = StrokeCap.Round)
            }
            FeedbackCenterTone.Default -> {
                drawCircle(color, size.minDimension * .055f, Offset(size.width * .5f, size.height * .3f))
                drawLine(color, Offset(size.width * .5f, size.height * .46f), Offset(size.width * .5f, size.height * .72f), strokeWidth = stroke.width, cap = StrokeCap.Round)
            }
        }
    }
}

@Composable
private fun DismissIcon(color: Color) {
    Canvas(Modifier.size(18.dp).clearAndSetSemantics {}) {
        val strokeWidth = size.minDimension * .12f
        drawLine(color, Offset(size.width * .25f, size.height * .25f), Offset(size.width * .75f, size.height * .75f), strokeWidth, StrokeCap.Round)
        drawLine(color, Offset(size.width * .75f, size.height * .25f), Offset(size.width * .25f, size.height * .75f), strokeWidth, StrokeCap.Round)
    }
}
