package dev.firstlightui.plugins.firstlight_ui.ui

import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Modifier
import androidx.compose.ui.MotionDurationScale
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.sp

@Composable
internal fun SkeletonControl(lines: Int, animated: Boolean, label: String, color: Color, modifier: Modifier) {
    val scale = rememberCoroutineScope().coroutineContext[MotionDurationScale]?.scaleFactor ?: 1f
    val pulse = if (animated && scale > 0f) {
        rememberInfiniteTransition(label = "Skeleton").animateFloat(
            initialValue = 1f, targetValue = 0.5f,
            animationSpec = infiniteRepeatable(tween(900), RepeatMode.Reverse),
            label = "Opacity",
        )
    } else null
    val lineHeight = with(LocalDensity.current) { 12.sp.toDp() }
    Column(
        modifier.semantics { contentDescription = label }
            .graphicsLayer { alpha = pulse?.value ?: 1f },
        verticalArrangement = Arrangement.spacedBy(lineHeight * 0.75f),
    ) {
        repeat(lines) { index ->
            val short = lines > 1 && index == lines - 1
            Spacer(Modifier.fillMaxWidth(if (short) 0.62f else 1f).height(lineHeight)
                .background(color.copy(alpha = 0.2f), MaterialTheme.shapes.extraSmall))
        }
    }
}
