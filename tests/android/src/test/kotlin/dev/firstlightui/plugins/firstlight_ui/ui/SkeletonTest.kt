package dev.firstlightui.plugins.firstlight_ui.ui

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Surface
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.assertHasNoClickAction
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.runComposeUiTest
import androidx.compose.ui.unit.dp
import app.cash.paparazzi.DeviceConfig
import app.cash.paparazzi.Paparazzi
import com.nativephp.mobile.ui.nativerender.GenericProps
import com.nativephp.mobile.ui.nativerender.NativeUINode
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
@OptIn(ExperimentalTestApi::class)
class SkeletonTest {
    @Test fun `one named loading region with no action`() = runComposeUiTest {
        val node = NativeUINode(id = 7, props = GenericProps(mapOf("a11y_label" to "Loading notes")))
        setContent { SkeletonRenderer.Render(node, Modifier) }
        onNodeWithContentDescription("Loading notes").assertHasNoClickAction()
    }
}

class SkeletonScreenshotTest {
    @get:Rule val paparazzi = Paparazzi(deviceConfig = DeviceConfig.PIXEL_5.copy(screenWidth = 518, screenHeight = 518))

    @Test fun lightAndDark() = paparazzi.snapshot {
        Column {
            for (dark in listOf(false, true)) {
                Surface(color = if (dark) Color.Black else Color.White) {
                    SkeletonControl(3, false, "Loading", if (dark) Color.White else Color.Black, Modifier.padding(20.dp))
                }
            }
        }
    }
}
