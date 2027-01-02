package dev.firstlightui.plugins.firstlight_ui.ui

import androidx.activity.compose.BackHandler
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.sizeIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.MotionDurationScale
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.lerp
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalInspectionMode
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.paneTitle
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import com.nativephp.mobile.ui.nativerender.NativeUINode

@Composable
internal fun CornerFeedback(
    item: FeedbackCenterItemConfiguration,
    center: NativeUINode,
    pending: Int,
    topBarHeight: Dp,
    expanded: Boolean,
    opacity: () -> Float,
    onExpand: () -> Unit,
    onAction: () -> Unit,
    onDismiss: () -> Unit,
    onFocusChanged: (Boolean) -> Unit,
) = key(item.feedbackId) {
    val title = if (item.problem) center.props.getString("problem_label", "Problem")
        else center.props.getString("done_label", "Done")
    val label = "$title. ${item.message}"
    // Only the first label is a live region, even if a later update restores its text.
    val revision = remember(label) { Any() }
    val arrival = remember { revision }
    val colors = feedbackCenterColors(FeedbackCenterTone.Default, item.warningColors)
    if (expanded) {
        BackHandler(onBack = onDismiss)
        Box(Modifier.fillMaxSize().pointerInput(Unit) { detectTapGestures { onDismiss() } })
    }
    Box(
        Modifier.fillMaxSize().safeDrawingPadding().padding(top = topBarHeight, end = 8.dp, start = 8.dp),
        contentAlignment = Alignment.TopEnd,
    ) {
        Box(
            Modifier.size(48.dp).zIndex(1f).graphicsLayer { alpha = opacity() }
                .onFocusChanged { onFocusChanged(it.isFocused) }
                .clickable(
                    role = Role.Button,
                    onClickLabel = if (expanded) center.props.getString("close_label", "Close")
                        else center.props.getString("show_hint", "Show message"),
                    onClick = if (expanded) onDismiss else onExpand,
                ).semantics {
                    if (revision === arrival) liveRegion = LiveRegionMode.Polite
                    contentDescription = label
                },
            contentAlignment = Alignment.Center,
        ) {
            CornerMark(item.problem)
            if (pending > 0) {
                Box(
                    Modifier.align(Alignment.TopEnd).background(colors.container, CircleShape)
                        .sizeIn(minWidth = 18.dp, minHeight = 18.dp).clearAndSetSemantics {},
                    contentAlignment = Alignment.Center,
                ) {
                    // Keep the decorative count clear of the mark at large font scales.
                    Text(
                        if (pending > 99) "99+" else pending.toString(),
                        Modifier.padding(horizontal = 3.dp), color = colors.content,
                        style = MaterialTheme.typography.labelSmall,
                        fontSize = with(LocalDensity.current) { 11.dp.toSp() },
                        lineHeight = with(LocalDensity.current) { 16.dp.toSp() },
                    )
                }
            }
        }
        if (expanded) {
            Surface(
                // Align the card corner with the centre of the 48 dp button.
                modifier = Modifier.fillMaxWidth().padding(start = 24.dp, end = 24.dp, top = 24.dp)
                    .semantics { paneTitle = title },
                color = colors.container, contentColor = colors.content,
                shape = MaterialTheme.shapes.medium, shadowElevation = 6.dp,
            ) {
                Column(Modifier.verticalScroll(rememberScrollState()).padding(horizontal = 16.dp, vertical = 8.dp)) {
                    Text(title, Modifier.padding(end = 20.dp), style = MaterialTheme.typography.titleSmall)
                    Text(item.message, Modifier.padding(vertical = 4.dp), style = MaterialTheme.typography.bodyMedium)
                    FlowRow(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.End) {
                        if (item.hasAction) {
                            TextButton(onClick = onAction, colors = ButtonDefaults.textButtonColors(contentColor = colors.action)) {
                                Text(item.actionLabel.orEmpty())
                            }
                        }
                        TextButton(onClick = onDismiss, colors = ButtonDefaults.textButtonColors(contentColor = colors.dismiss)) {
                            Text(center.props.getString("close_label", "Close"))
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun CornerMark(problem: Boolean) {
    val reduced = rememberCoroutineScope().coroutineContext[MotionDurationScale]?.scaleFactor == 0f
    val preview = LocalInspectionMode.current
    val progress = remember(problem, reduced, preview) { Animatable(if (preview) 1f else 0f) }
    if (!preview) LaunchedEffect(progress) {
        repeat(if (problem && !reduced) 2 else 1) {
            progress.snapTo(0f)
            progress.animateTo(1f, tween(if (reduced) 180 else if (problem) 1_600 else 450))
        }
    }
    Canvas(Modifier.size(30.dp).graphicsLayer { if (reduced) alpha = progress.value }) {
        val color = if (problem) Color(0xFFC2402F) else Color(0xFF14875E)
        drawCircle(color)
        val p = if (reduced) 1f else progress.value
        val stroke = 2.4.dp.toPx()
        if (problem) {
            drawCircle(color, radius = (16 + 7 * p).dp.toPx(), alpha = 1 - p, style = Stroke(2.dp.toPx()))
            drawLine(Color.White, Offset(center.x, size.height * .32f), Offset(center.x, size.height * .56f), stroke, StrokeCap.Round)
            drawCircle(Color.White, stroke / 2, Offset(center.x, size.height * .69f))
        } else {
            val start = Offset(size.width * .28f, size.height * .51f)
            val bend = Offset(size.width * .43f, size.height * .66f)
            val end = Offset(size.width * .73f, size.height * .35f)
            drawLine(Color.White, start, lerp(start, bend, minOf(1f, p * 3)), stroke, StrokeCap.Round)
            if (p > 1f / 3) drawLine(Color.White, bend, lerp(bend, end, (3 * p - 1) / 2), stroke, StrokeCap.Round)
        }
    }
}
