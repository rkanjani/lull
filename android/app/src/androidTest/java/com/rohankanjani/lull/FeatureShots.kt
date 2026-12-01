package com.rohankanjani.lull

import android.Manifest
import android.app.NotificationManager
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.graphics.Bitmap
import android.util.Log
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isEnabled
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.lifecycle.Lifecycle
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.uiautomator.By
import androidx.test.uiautomator.UiDevice
import androidx.test.uiautomator.Until
import com.rohankanjani.lull.bedjetkit.Generation
import com.rohankanjani.lull.bedjetkit.Mode
import com.rohankanjani.lull.widgets.BothSidesWidgetReceiver
import com.rohankanjani.lull.widgets.LastNightWidgetReceiver
import com.rohankanjani.lull.widgets.QuickRemoteWidgetReceiver
import com.rohankanjani.lull.widgets.TonightWidgetReceiver
import java.io.File
import java.util.regex.Pattern
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

/** TEMPORARY (scratch branch only): screenshots of the 1.3 features on Android. Runs only with featureShots=true. */
@RunWith(AndroidJUnit4::class)
class FeatureShots {
    @get:Rule
    val compose = createEmptyComposeRule()
    private val instrumentation get() = InstrumentationRegistry.getInstrumentation()
    private val context get() = instrumentation.targetContext
    private val device get() = UiDevice.getInstance(instrumentation)
    private val folder get() = File(context.getExternalFilesDir(null), "features").apply { mkdirs() }

    private fun shell(command: String) {
        instrumentation.uiAutomation.executeShellCommand(command).close()
        Thread.sleep(500)
    }

    private fun shot(name: String) {
        Thread.sleep(1500)
        val bitmap = instrumentation.uiAutomation.takeScreenshot() ?: return
        File(folder, "$name.png").outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }

    private fun attempt(name: String, block: () -> Unit) {
        try {
            block()
        } catch (e: Throwable) {
            Log.e("FeatureShots", "$name failed", e)
            File(folder, "$name.FAILED.txt").writeText(e.stackTraceToString())
        }
    }

    private val addButton = Pattern.compile("(?i)(add( to home screen| automatically)?|save)")

    private fun confirmDialogs() {
        repeat(3) {
            val button = device.wait(Until.findObject(By.text(addButton).clickable(true)), 4000)
                ?: device.wait(Until.findObject(By.text(addButton)), 1000)
            button?.click()
            Thread.sleep(1500)
        }
    }

    @Test
    fun captureFeatures() {
        assumeTrue(InstrumentationRegistry.getArguments().getString("featureShots") == "true")
        attempt("grant") { instrumentation.uiAutomation.grantRuntimePermission(context.packageName, Manifest.permission.POST_NOTIFICATIONS) }
        val scenario = launchLull(ephemeral = false, demoElapsedMinutes = 200, demoHistory = true)
        try {
            attempt("android-04-live-update") {
                compose.waitFor(hasText("Heat"), timeoutMillis = 10_000)
                compose.onNodeWithText("Schedule").performClick()
                compose.waitFor(hasContentDescription("Start Night") and isEnabled(), timeoutMillis = 15_000)
                compose.onNodeWithContentDescription("Start Night").performScrollTo().performClick()
                compose.waitFor(hasText("End Night"), timeoutMillis = 10_000)
                Thread.sleep(3000)
                device.pressHome()
                Thread.sleep(4000)
                shot("android-04-live-update-status-bar")
                device.openNotification()
                Thread.sleep(3000)
                shot("android-05-live-update-notification")
                device.pressBack()
                device.pressHome()
            }

            attempt("android-06-widgets") {
                val receivers = listOf(
                    TonightWidgetReceiver::class.java, LastNightWidgetReceiver::class.java,
                    QuickRemoteWidgetReceiver::class.java, BothSidesWidgetReceiver::class.java,
                )
                receivers.forEach { receiver ->
                    attempt("pin-${receiver.simpleName}") {
                        scenario.moveToState(Lifecycle.State.RESUMED)
                        Thread.sleep(1500)
                        scenario.onActivity {
                            AppWidgetManager.getInstance(it).requestPinAppWidget(ComponentName(it, receiver), null, null)
                        }
                        confirmDialogs()
                        device.pressHome()
                        Thread.sleep(2000)
                    }
                }
                device.pressHome()
                Thread.sleep(5000)
                shot("android-06-home-screen-widgets")
                device.swipe(device.displayWidth * 9 / 10, device.displayHeight / 2, device.displayWidth / 10, device.displayHeight / 2, 20)
                Thread.sleep(3000)
                shot("android-07-home-screen-widgets-page-2")
                device.pressHome()
            }

            attempt("android-08-quick-settings") {
                shell("cmd statusbar add-tile ${context.packageName}/.widgets.StartNightTile")
                shell("cmd statusbar add-tile ${context.packageName}/.widgets.RemoteTile")
                device.openQuickSettings()
                Thread.sleep(3000)
                shot("android-08-quick-settings-tiles")
                device.pressBack()
                device.pressBack()
            }
        } finally {
            attempt("end-night") {
                scenario.moveToState(Lifecycle.State.RESUMED)
                compose.onNodeWithText("Schedule").performClick()
                compose.waitFor(hasText("End Night"), timeoutMillis = 5_000)
                compose.onNodeWithText("End Night").performScrollTo().performClick()
                Thread.sleep(2000)
            }
            scenario.close()
        }

        attempt("android-09-live-update-two-bedjets") {
            val manager = context.getSystemService(NotificationManager::class.java)
            manager.cancelAll()
            val now = System.currentTimeMillis()
            val night = ActiveRun(Schedule.templates[0], startedAt = now - 200 * 60_000L)
            LiveNotifications(context).show(
                listOf(
                    "my-side" to LiveNotifications.Wanted.Show(
                        LiveSide("my-side", LiveStatus.Air(Mode.HEAT, 60, 40, now + 3_600_000L), "My side", Generation.V3),
                    ),
                    "other-side" to LiveNotifications.Wanted.Show(
                        LiveSide("other-side", LiveStatus.Night(night), "Other side", Generation.V3),
                    ),
                ),
                useFahrenheit = false,
                now = now,
            )
            Thread.sleep(8000)
            device.openNotification()
            Thread.sleep(3000)
            shot("android-09-live-update-two-bedjets")
            device.pressBack()
            LiveNotifications(context).show(emptyList(), useFahrenheit = false)
            manager.cancelAll()
        }
    }
}
