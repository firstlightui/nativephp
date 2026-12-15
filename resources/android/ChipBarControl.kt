package dev.firstlightui.plugins.firstlight_ui.ui

import android.provider.Settings
import android.view.accessibility.AccessibilityManager
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.rememberScrollState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.isTraversalGroup
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.delay
import kotlinx.coroutines.ensureActive

/**
 * When and how far a Chip Bar peeks: a short slide toward the chips that are
 * off screen and back, so people notice the row scrolls.
 */
internal object ChipBarPeek {
    val MaximumDistance = 48.dp

    /** Less than this would read as a glitch rather than a hint. */
    val MinimumDistance = 8.dp
    const val DELAY_MILLIS = 600L
    const val TRAVEL_MILLIS = 350
    const val HOLD_MILLIS = 150L

    private val peekedTokens = mutableSetOf<String>()

    /**
     * Claims the token for this process, so a bar drawn again for the same
     * opening, after a republish or a recomposition, does not peek twice.
     */
    fun claim(token: String): Boolean =
        token.isNotEmpty() && synchronized(peekedTokens) { peekedTokens.add(token) }

    /**
     * How far to slide in pixels, or null to stay still. Reduced motion and
     * assistive technology skip the peek entirely rather than jumping, as
     * does a touch, since the person has found the row already.
     */
    fun distance(
        remaining: Int,
        maximum: Int,
        minimum: Int,
        reduceMotion: Boolean,
        assistiveTechnology: Boolean,
        touched: Boolean,
    ): Int? {
        if (reduceMotion || assistiveTechnology || touched) return null
        val distance = minOf(maximum, remaining)

        return if (distance >= minimum) distance else null
    }
}

/** One horizontally scrolling row of chips that peeks once for each new [peekToken]. */
@Composable
internal fun FirstlightChipBar(
    accessibilityLabel: String,
    peekToken: String,
    modifier: Modifier = Modifier,
    reduceMotion: Boolean = rememberAnimationsRemoved(),
    assistiveTechnology: Boolean = rememberTouchExploration(),
    content: @Composable RowScope.() -> Unit,
) {
    val scrollState = rememberScrollState()
    val density = LocalDensity.current
    var touched by remember { mutableStateOf(false) }

    LaunchedEffect(peekToken) {
        touched = false
        if (!ChipBarPeek.claim(peekToken)) return@LaunchedEffect

        delay(ChipBarPeek.DELAY_MILLIS)
        val start = scrollState.value
        val distance = ChipBarPeek.distance(
            remaining = scrollState.maxValue - start,
            maximum = with(density) { ChipBarPeek.MaximumDistance.roundToPx() },
            minimum = with(density) { ChipBarPeek.MinimumDistance.roundToPx() },
            reduceMotion = reduceMotion,
            assistiveTechnology = assistiveTechnology,
            touched = touched,
        ) ?: return@LaunchedEffect

        if (!scrollState.glideTo(start + distance)) return@LaunchedEffect
        delay(ChipBarPeek.HOLD_MILLIS)
        if (!touched) scrollState.glideTo(start)
    }

    Row(
        modifier = modifier
            .fillMaxWidth()
            .semantics {
                contentDescription = accessibilityLabel
                isTraversalGroup = true
            }
            // Any touch, a tap on a chip included, cancels the return, so the
            // peek never undoes a scroll. The scroll container itself stops a
            // glide that is under way when a finger lands.
            .pointerInput(Unit) {
                awaitEachGesture {
                    awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
                    touched = true
                }
            }
            .horizontalScroll(scrollState),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.CenterVertically,
        content = content,
    )
}

/** False when a touch interrupted the glide; the peek then leaves the row alone. */
private suspend fun ScrollState.glideTo(value: Int): Boolean = try {
    animateScrollTo(value, tween(ChipBarPeek.TRAVEL_MILLIS, easing = FastOutSlowInEasing))
    true
} catch (interrupted: CancellationException) {
    currentCoroutineContext().ensureActive()
    false
}

/** Android's "Remove animations" sets the animator duration scale to 0. */
@Composable
private fun rememberAnimationsRemoved(): Boolean {
    val context = LocalContext.current

    return remember {
        Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
    }
}

@Composable
private fun rememberTouchExploration(): Boolean {
    val context = LocalContext.current

    return remember {
        (context.getSystemService(android.content.Context.ACCESSIBILITY_SERVICE) as? AccessibilityManager)
            ?.isTouchExplorationEnabled == true
    }
}
