package dev.firstlightui.plugins.firstlight_ui.ui

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.width
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.ComposeUiTest
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.runComposeUiTest
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.nativephp.mobile.ui.nativerender.GenericProps
import com.nativephp.mobile.ui.nativerender.NativeUINode
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

private val billLabels = listOf("DOS", "Provider", "Fee schedule", "Referral")

/** Four 160dp chips on a 412dp screen, so the row overflows by far more than a peek. */
@Composable
private fun BillChipBar(
    token: String,
    labels: List<String> = billLabels,
    reduceMotion: Boolean = false,
    assistiveTechnology: Boolean = false,
) {
    MaterialTheme {
        FirstlightChipBar("Bill details", token, reduceMotion = reduceMotion, assistiveTechnology = assistiveTechnology) {
            labels.forEach { Box(Modifier.width(160.dp).height(48.dp)) { Text(it) } }
        }
    }
}

@OptIn(ExperimentalTestApi::class)
@RunWith(RobolectricTestRunner::class)
@Config(qualifiers = "w412dp-h892dp")
class ChipBarTest {
    private fun ComposeUiTest.firstChipLeft(): Dp = onNodeWithText("DOS").getUnclippedBoundsInRoot().left

    @Test
    fun `peeks toward the hidden chips once and comes back`() = runComposeUiTest {
        mainClock.autoAdvance = false
        setContent { BillChipBar("peek-once") }
        mainClock.advanceTimeBy(100)
        val start = firstChipLeft()

        mainClock.advanceTimeBy(ChipBarPeek.DELAY_MILLIS + ChipBarPeek.TRAVEL_MILLIS + 50)
        val peeked = start - firstChipLeft()
        assertTrue("slid about 48dp toward the hidden chips, was $peeked", peeked.value in 47f..49f)

        mainClock.advanceTimeBy(ChipBarPeek.HOLD_MILLIS + ChipBarPeek.TRAVEL_MILLIS + 200L)
        assertEquals(start, firstChipLeft())
    }

    @Test
    fun `the same token does not peek again when the bar is drawn again`() = runComposeUiTest {
        mainClock.autoAdvance = false
        var generation by mutableIntStateOf(0)
        setContent { key(generation) { BillChipBar("peek-redrawn") } }
        mainClock.advanceTimeBy(3_000)
        generation = 1
        mainClock.advanceTimeBy(100)
        val start = firstChipLeft()

        mainClock.advanceTimeBy(ChipBarPeek.DELAY_MILLIS + ChipBarPeek.TRAVEL_MILLIS)
        assertEquals(start, firstChipLeft())
    }

    @Test
    fun `reduced motion and assistive technology skip the peek instead of jumping`() {
        for ((name, reduceMotion, assistive) in listOf(Triple("motion", true, false), Triple("talkback", false, true))) {
            runComposeUiTest {
                mainClock.autoAdvance = false
                setContent { BillChipBar("peek-skip-$name", reduceMotion = reduceMotion, assistiveTechnology = assistive) }
                mainClock.advanceTimeBy(100)
                val start = firstChipLeft()
                for (step in 1..20) {
                    mainClock.advanceTimeBy(100)
                    assertEquals("$name moved at ${step * 100}ms", start, firstChipLeft())
                }
            }
        }
    }

    @Test
    fun `a touch stops the peek where it is and cancels the return`() = runComposeUiTest {
        mainClock.autoAdvance = false
        setContent { BillChipBar("peek-touched") }
        mainClock.advanceTimeBy(100)
        val start = firstChipLeft()
        mainClock.advanceTimeBy(ChipBarPeek.DELAY_MILLIS + ChipBarPeek.TRAVEL_MILLIS / 2L)

        onNodeWithContentDescription("Bill details").performTouchInput { down(center) }
        mainClock.advanceTimeBy(32)
        val stopped = firstChipLeft()
        mainClock.advanceTimeBy(500)
        onNodeWithContentDescription("Bill details").performTouchInput { up() }
        mainClock.advanceTimeBy(2_000)

        assertTrue("had moved before the touch", stopped < start)
        assertTrue("stopped short of the full peek", start - stopped < 47.dp)
        assertEquals("stays where the touch left it", stopped, firstChipLeft())
    }

    @Test
    fun `a tap while the peek holds keeps the row where it is`() = runComposeUiTest {
        mainClock.autoAdvance = false
        setContent { BillChipBar("peek-held") }
        mainClock.advanceTimeBy(100)
        val start = firstChipLeft()
        mainClock.advanceTimeBy(ChipBarPeek.DELAY_MILLIS + ChipBarPeek.TRAVEL_MILLIS + 20)

        // Input is handled on the next frame, still inside the hold.
        onNodeWithContentDescription("Bill details").performTouchInput { down(center) }
        mainClock.advanceTimeByFrame()
        onNodeWithContentDescription("Bill details").performTouchInput { up() }
        mainClock.advanceTimeBy(2_000)

        assertEquals(48f, (start - firstChipLeft()).value, 1f)
    }

    @Test
    fun `a row that fits stays still`() = runComposeUiTest {
        mainClock.autoAdvance = false
        setContent { BillChipBar("peek-fits", labels = listOf("DOS", "Provider")) }
        mainClock.advanceTimeBy(100)
        val start = firstChipLeft()
        mainClock.advanceTimeBy(2_000)
        assertEquals(start, firstChipLeft())
    }

    @Test
    fun `the renderer names the row and claims its token`() = runComposeUiTest {
        val node = NativeUINode(
            id = 1,
            type = "firstlight.chip-bar",
            props = GenericProps(mapOf("a11y_label" to "Bill details", "peek" to "renderer-token")),
            children = listOf(NativeUINode(id = 2, type = "firstlight.select", props = GenericProps(mapOf("label" to "DOS")))),
        )
        setContent { MaterialTheme { ChipBarRenderer.Render(node, Modifier) } }
        onNodeWithContentDescription("Bill details").assertExists()
        onNodeWithText("DOS").assertExists()
        assertFalse("the renderer already claimed the bar's token", ChipBarPeek.claim("renderer-token"))
    }

    @Test
    fun `distance is capped, skipped when tiny, and empty tokens never claim`() {
        assertEquals(126, ChipBarPeek.distance(500, 126, 21, false, false, false))
        assertEquals(60, ChipBarPeek.distance(60, 126, 21, false, false, false))
        assertNull(ChipBarPeek.distance(20, 126, 21, false, false, false))
        assertNull(ChipBarPeek.distance(500, 126, 21, false, false, true))
        assertFalse(ChipBarPeek.claim(""))
        assertTrue(ChipBarPeek.claim("claim-twice"))
        assertFalse(ChipBarPeek.claim("claim-twice"))
    }
}
