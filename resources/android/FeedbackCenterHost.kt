package dev.firstlightui.plugins.firstlight_ui.ui

import android.content.Context
import android.os.SystemClock
import android.view.accessibility.AccessibilityManager
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.material3.SnackbarDuration
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.SnackbarResult
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.nativephp.mobile.ui.nativerender.NativeUIBridge
import com.nativephp.mobile.ui.nativerender.NativeUINode
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.delay

internal class FeedbackCenterHostRuntime(
    initialNowMillis: Long,
    recommendTimeoutMillis: (baseMillis: Int, contentFlags: Int) -> Int,
    private val sendPress: (callbackId: Int, nodeId: Int) -> Unit,
    private val nowMillis: () -> Long,
) {
    private val queue = FeedbackCenterQueueState(
        nowMillis = initialNowMillis,
        timeoutPolicy = androidFeedbackTimeoutPolicy(recommendTimeoutMillis),
    )
    private val announcements = FeedbackCenterAnnouncementState()

    val visible: FeedbackCenterItemConfiguration? get() = queue.visible
    val pendingIds: List<String> get() = queue.pendingIds
    val remainingMillis: Long get() = queue.remainingMillis
    val isPaused: Boolean get() = queue.isPaused
    val elapsedMillis: Long get() = queue.elapsedMillis
    val announcementMessage: String? get() = announcements.snapshot

    fun reconcile(configurations: List<FeedbackCenterItemConfiguration>): Boolean =
        apply(queue.reconcile(configurations, nowMillis()))

    fun action(feedbackId: String): Boolean = apply(queue.action(feedbackId, nowMillis()))

    fun manualDismiss(feedbackId: String): Boolean =
        apply(queue.manualDismiss(feedbackId, nowMillis()))

    fun snackbarDismissed(feedbackId: String): Boolean = manualDismiss(feedbackId)

    fun timeout(feedbackId: String): Boolean = apply(queue.timeout(feedbackId, nowMillis()))

    fun pause(): Boolean = apply(queue.pause(nowMillis()))

    fun resume(): Boolean = apply(queue.resume(nowMillis()))

    private fun apply(event: FeedbackCenterWireEvent?): Boolean {
        if (event is FeedbackCenterWireEvent.Press) {
            sendPress(event.callbackId, event.nodeId)
        }
        announcements.update(queue.visible)
        return event != null
    }
}

@Composable
fun FirstlightFeedbackCenterHost(
    centerNode: NativeUINode?,
    tabBarHeight: Dp = 0.dp,
    topBarHeight: Dp = 0.dp,
    content: @Composable () -> Unit,
) {
    val context = LocalContext.current
    val accessibilityManager = remember(context) {
        context.getSystemService(Context.ACCESSIBILITY_SERVICE) as AccessibilityManager
    }
    val runtime = remember(accessibilityManager) {
        FeedbackCenterHostRuntime(
            initialNowMillis = nowMillis(),
            recommendTimeoutMillis = accessibilityManager::getRecommendedTimeoutMillis,
            sendPress = NativeUIBridge::sendPressEvent,
            nowMillis = ::nowMillis,
        )
    }
    FirstlightFeedbackCenterHost(centerNode, runtime, tabBarHeight, topBarHeight, content)
}

@Composable
internal fun FirstlightFeedbackCenterHost(
    centerNode: NativeUINode?,
    runtime: FeedbackCenterHostRuntime,
    tabBarHeight: Dp = 0.dp,
    topBarHeight: Dp = 0.dp,
    content: @Composable () -> Unit,
) {
    val lifecycleOwner = LocalLifecycleOwner.current
    val snackbarHostState = remember { SnackbarHostState() }
    var revision by remember { mutableIntStateOf(0) }
    var lifecycleResumed by remember(lifecycleOwner) {
        mutableStateOf(lifecycleOwner.lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED))
    }
    @Suppress("UNUSED_EXPRESSION")
    revision
    val visible = runtime.visible
    val visibleId = visible?.feedbackId
    var controlFocused by remember(visibleId, visible?.isIndicator) { mutableStateOf(false) }
    var expanded by remember(visibleId, visible?.isIndicator) { mutableStateOf(false) }
    val interacting by rememberUpdatedState(controlFocused || expanded)
    val corner = centerNode?.props?.getString("position") == "corner"
    val configurations = centerNode?.children
        ?.filter { it.type == "firstlight.feedback-item" }
        ?.map { FeedbackCenterItemConfiguration(it, corner) }
        .orEmpty()

    fun mutate(block: () -> Unit) {
        block()
        revision += 1
    }

    DisposableEffect(lifecycleOwner) {
        val observer = LifecycleEventObserver { _, _ ->
            lifecycleResumed = lifecycleOwner.lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)
            mutate {
                if (!lifecycleResumed || interacting) runtime.pause() else runtime.resume()
            }
        }
        lifecycleOwner.lifecycle.addObserver(observer)
        onDispose { lifecycleOwner.lifecycle.removeObserver(observer) }
    }

    LaunchedEffect(configurations) {
        mutate { runtime.reconcile(configurations) }
    }

    val suspended = !lifecycleResumed || interacting
    LaunchedEffect(suspended) {
        mutate { if (suspended) runtime.pause() else runtime.resume() }
    }

    LaunchedEffect(visibleId, visible?.isIndicator) {
        val initiatingId = visibleId ?: return@LaunchedEffect
        if (visible.isIndicator) return@LaunchedEffect
        val result = try {
            snackbarHostState.showSnackbar(
                message = runtime.announcementMessage ?: visible.message,
                duration = SnackbarDuration.Indefinite,
            )
        } catch (_: CancellationException) {
            return@LaunchedEffect
        }

        if (result == SnackbarResult.Dismissed) {
            runtime.snackbarDismissed(initiatingId)
            revision += 1
        }
    }

    val remainingMillis = runtime.remainingMillis
    val cornerOpacity = remember(visibleId, suspended, visible?.isIndicator, remainingMillis) { Animatable(1f) }
    LaunchedEffect(cornerOpacity) {
        val scheduledId = visibleId ?: return@LaunchedEffect
        if (suspended || visible.persistent || remainingMillis == Long.MAX_VALUE) return@LaunchedEffect
        if (remainingMillis > 0) delay(remainingMillis)
        if (visible.isIndicator) cornerOpacity.animateTo(0f, tween(200))
        mutate { runtime.timeout(scheduledId) }
    }

    Box(Modifier.fillMaxSize()) {
        content()

        if (visible != null && visible.isIndicator && centerNode != null) {
            CornerFeedback(
                item = visible,
                center = centerNode,
                pending = runtime.pendingIds.size,
                topBarHeight = topBarHeight,
                expanded = expanded,
                opacity = { cornerOpacity.value },
                onExpand = { expanded = true },
                onAction = { mutate { runtime.action(visible.feedbackId) } },
                onDismiss = { mutate { runtime.manualDismiss(visible.feedbackId) } },
                onFocusChanged = { controlFocused = it },
            )
        } else if (visible != null && !visible.isIndicator) {
            val top = corner || centerNode?.props?.getString("position") == "top"
            val placement = if (top) {
                Modifier.align(Alignment.TopCenter)
                    .windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Top + WindowInsetsSides.Horizontal))
                    .padding(top = topBarHeight)
            } else {
                Modifier.align(Alignment.BottomCenter)
                    .navigationBarsPadding()
                    .imePadding()
                    .padding(bottom = tabBarHeight)
            }
            SnackbarHost(
                hostState = snackbarHostState,
                modifier = placement.padding(12.dp),
            ) { snackbarData ->
                val current = runtime.visible
                if (current != null) {
                    // A held corner notice must not slide through the toolbar.
                    val entry = if (top && !corner) {
                        val offset = remember(snackbarData) { Animatable(-1f) }
                        LaunchedEffect(offset) { offset.animateTo(0f, tween(180)) }
                        Modifier.graphicsLayer { translationY = offset.value * size.height }
                    } else Modifier
                    BoxWithConstraints(entry) {
                        val actionOnNewLine = FeedbackCenterRenderingPolicy.actionOnNewLine(
                            fontScale = LocalDensity.current.fontScale,
                        )
                        FirstlightFeedbackCenterControl(
                            configuration = current,
                            announcementMessage = runtime.announcementMessage ?: current.message,
                            actionOnNewLine = actionOnNewLine,
                            onAction = {
                                controlFocused = false
                                mutate { runtime.action(current.feedbackId) }
                                snackbarData.dismiss()
                            },
                            onDismiss = {
                                controlFocused = false
                                mutate { runtime.manualDismiss(current.feedbackId) }
                                snackbarData.dismiss()
                            },
                            onFocusChanged = { focused ->
                                if (runtime.visible?.feedbackId == current.feedbackId) {
                                    controlFocused = focused
                                }
                            },
                        )
                    }
                }
            }
        }
    }
}

internal fun androidFeedbackTimeoutPolicy(
    accessibilityManager: AccessibilityManager,
): (FeedbackCenterItemConfiguration) -> Long =
    androidFeedbackTimeoutPolicy(accessibilityManager::getRecommendedTimeoutMillis)

internal fun androidFeedbackTimeoutPolicy(
    recommendTimeoutMillis: (baseMillis: Int, contentFlags: Int) -> Int,
): (FeedbackCenterItemConfiguration) -> Long = { configuration ->
    val base = configuration.baseMillis
        .coerceAtMost(Int.MAX_VALUE.toLong())
        .toInt()
    val recommended = recommendTimeoutMillis(base, feedbackCenterContentFlags(configuration))
    if (configuration.isIndicator) maxOf(base, recommended).toLong() else recommended.toLong()
}

internal fun feedbackCenterContentFlags(configuration: FeedbackCenterItemConfiguration): Int =
    AccessibilityManager.FLAG_CONTENT_TEXT or AccessibilityManager.FLAG_CONTENT_ICONS or
        if (configuration.hasAction || configuration.hold || configuration.corner) AccessibilityManager.FLAG_CONTENT_CONTROLS else 0

private fun nowMillis(): Long = SystemClock.elapsedRealtime()
