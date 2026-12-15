package io.github.jesuisj.metropocket.android

import android.content.Intent
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotSelected
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.assertTextContains
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performImeAction
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextClearance
import androidx.compose.ui.test.performTextInput
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import androidx.lifecycle.Lifecycle
import androidx.test.core.app.ActivityScenario
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import io.github.jesuisj.metropocket.core.DemoScenario
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

/**
 * Compose UI tests on the emulator. Same scenarios and identifiers as the iOS XCUITests
 * (tab-home, scenario-IDLE, settings-address, …). Only fictional data is typed.
 * Real process death, the launcher icon and the running clock are checked by scripts/test-android.sh.
 */
@RunWith(AndroidJUnit4::class)
class MetroPocketUiTest {
    @get:Rule val rule = createEmptyComposeRule()
    private var scenario: ActivityScenario<MainActivity>? = null

    /** Fictional address only (never a real one). */
    private val testAddress = "12 rue de l’Exemple, 94300 Vincennes"

    private fun launch(vararg extras: Pair<String, Any>): ActivityScenario<MainActivity> {
        val i = Intent(ApplicationProvider.getApplicationContext(), MainActivity::class.java)
        for ((k, v) in extras) when (v) {
            is String -> i.putExtra(k, v)
            is Boolean -> i.putExtra(k, v)
        }
        return ActivityScenario.launch<MainActivity>(i).also { scenario = it; awaitCompose() }
    }

    /**
     * After a launch, a lifecycle change or a recreate, the new Compose root can register a moment after the
     * activity reports RESUMED ("No compose hierarchies found", seen once on a freshly booted emulator).
     * Wait for the screen instead of depending on that timing.
     */
    private fun awaitCompose() {
        rule.waitUntil(10_000) {
            try { rule.onAllNodes(hasTestTag("scroll")).fetchSemanticsNodes().isNotEmpty() } catch (e: IllegalStateException) { false }
        }
    }

    @After fun close() {
        scenario?.close()
    }

    private fun tag(t: String) = rule.onNodeWithTag(t)
    /** Tabs and the gear are outside the scrolling content; everything else is scrolled into view first. */
    private fun click(t: String) {
        if (t.startsWith("tab-") || t == "gear") tag(t).performClick() else tag(t).performScrollTo().performClick()
    }
    private fun hasText(s: String) = rule.onAllNodesWithText(s).fetchSemanticsNodes().isNotEmpty()
    private fun androidx.compose.ui.test.junit4.ComposeTestRule.onAllNodesWithText(s: String) =
        onAllNodes(androidx.compose.ui.test.hasText(s, substring = true))

    @Test fun tabsLanguageAndRoute() {
        launch("reset" to true, "pause" to true, "lang" to "fr")
        tag("mochi-READY").assertIsDisplayed()
        tag("countdown").assertTextContains("18", substring = true)
        tag("tab-home").assertIsSelected()
        tag("demo-badge").assertIsDisplayed()
        tag("lcd-demo").assertIsDisplayed()
        assertTrue(hasText("Dernier trajet"))

        click("tab-route")
        tag("tab-route").assertIsSelected()
        tag("tab-home").assertIsNotSelected()
        tag("route-summary").assertIsDisplayed()
        tag("route-timeline").performScrollTo()
        assertEquals(11, rule.onAllNodesWithTag("timeline-row").fetchSemanticsNodes().size)
        assertTrue(hasText("Correspondance"))
        tag("demo-badge").assertIsDisplayed()

        click("tab-settings")
        click("lang-en")
        tag("lang-en").assertIsSelected()
        assertTrue(hasText("Settings") && hasText("Home") && hasText("Route"))
        click("tab-home")
        assertTrue(hasText("Last ride home"))
        tag("mochi-bubble").assertTextContains("Get ready!")

        click("gear")
        tag("settings-card").assertIsDisplayed()
        click("lang-fr")
        assertTrue(hasText("Réglages"))
        click("tab-home")
        click("see-route")
        tag("route-summary").assertIsDisplayed()
    }

    @Test fun allSixMochiStatesFromDemoTools() {
        launch("reset" to true, "pause" to true, "lang" to "en", "screen" to "settings")
        val bubbles = mapOf("IDLE" to "You have time!", "READY" to "Get ready!", "RUN" to "Leave now!",
            "DEADLINE_PASSED" to "Check your route.", "MISSED" to "Last ride missed.", "UNKNOWN" to "Waiting for info")
        for (sc in DemoScenario.mochiStates) {
            click("tab-settings")
            click("scenario-${sc.id}")
            tag("scenario-${sc.id}").assertIsSelected()
            click("tab-home")
            tag("mochi-${sc.id}").assertIsDisplayed()
            tag("mochi-bubble").assertTextContains(bubbles.getValue(sc.id), substring = true)
            tag("demo-badge").assertIsDisplayed()
        }
        // UNKNOWN shows no time at all.
        tag("countdown").assertTextContains("--", substring = true)
        assertTrue(rule.onAllNodesWithTag("leave-by").fetchSemanticsNodes().isEmpty())
    }

    @Test fun allDemoSituations() {
        launch("reset" to true, "pause" to true, "lang" to "en", "screen" to "settings")
        val unknown = setOf("transfer-fail", "no-route", "permission-denied", "api-error")
        for (sc in DemoScenario.situations) {
            click("tab-settings")
            click("scenario-${sc.id}")
            click("tab-home")
            tag("demo-badge").assertIsDisplayed()
            if (sc.id in unknown) {
                tag("mochi-UNKNOWN").assertIsDisplayed()
                tag("alert-note").assertIsDisplayed()
                click("tab-route")
                tag("route-unknown").assertIsDisplayed()
            } else {
                click("tab-route")
                tag("route-summary").assertIsDisplayed()
            }
            if (sc.id == "stale-data") { click("tab-home"); tag("stale-note").assertIsDisplayed() }
        }
        // After midnight: no "+1" legend on the route (times are on the same day).
        click("tab-settings"); click("scenario-after-midnight"); click("tab-route")
        assertTrue(rule.onAllNodesWithTag("next-day-note").fetchSemanticsNodes().isEmpty())
    }

    @Test fun searchIsClearlyUnavailableAndOtherFeaturesAreLabelled() {
        launch("reset" to true, "pause" to true, "lang" to "fr", "screen" to "settings")
        tag("settings-search").performScrollTo()
            .assert(SemanticsMatcher.keyIsDefined(SemanticsProperties.Disabled))
            .assertTextContains("Recherche indisponible")
        tag("settings-search-note").assertTextContains("pas encore connectée", substring = true)
        tag("location-note").performScrollTo().assertIsDisplayed()
        tag("prim-note").performScrollTo().assertTextContains("PRIM", substring = true)
        click("lang-en")
        tag("settings-search").assertTextContains("Search unavailable")
        tag("settings-search-note").assertTextContains("then save", substring = true)
    }

    @Test fun addressAndLanguagePersistAfterRelaunch() {
        launch("reset" to true, "pause" to true, "screen" to "settings")
        click("lang-fr")
        tag("settings-address").performScrollTo().performTextClearance()
        tag("settings-address").performTextInput(testAddress)
        tag("settings-status").assertTextContains("Modifications non enregistrées", substring = true)
        click("settings-location")
        tag("settings-manual").performScrollTo().performTextInput("Place d’Italie")
        click("settings-save")
        tag("settings-status").assertTextContains("Enregistré", substring = true)
        scenario!!.close()
        scenario = null

        // New activity + new ViewModel: everything must come back from storage.
        launch("screen" to "settings")
        tag("settings-address").performScrollTo().assertTextContains(testAddress)
        tag("lang-fr").assertIsSelected()
        tag("settings-manual").performScrollTo().assertTextContains("Place d’Italie")
        // Location off + manual station: the route starts from the manual station, not "Position actuelle".
        click("tab-home")
        assertTrue(rule.onAllNodes(androidx.compose.ui.test.hasText("Place d’Italie") and
            androidx.compose.ui.test.hasAnyAncestor(hasTestTag("card-last-ride"))).fetchSemanticsNodes().isNotEmpty())
        assertTrue(!hasText("Position actuelle"))
    }

    @Test fun backgroundAndReentryKeepTheState() {
        launch("reset" to true, "pause" to true, "lang" to "en", "screen" to "settings")
        tag("settings-address").performScrollTo().performTextInput(testAddress)
        // "Done" closes the keyboard like a user would; with the keyboard up the tab bar is hidden on purpose.
        tag("settings-address").performImeAction()
        click("settings-save")
        rule.waitUntil(5_000) { rule.onAllNodes(hasTestTag("tabs")).fetchSemanticsNodes().isNotEmpty() }
        repeat(5) {
            scenario!!.moveToState(Lifecycle.State.CREATED) // app in the background (stopped)
            scenario!!.moveToState(Lifecycle.State.RESUMED) // back in front
            awaitCompose()
            tag("settings-address").performScrollTo().assertTextContains(testAddress)
        }
        repeat(2) {
            scenario!!.recreate() // rotation / configuration change
            awaitCompose()
            tag("settings-address").performScrollTo().assertTextContains(testAddress)
            rule.waitUntil(5_000) { rule.onAllNodes(hasTestTag("tabs")).fetchSemanticsNodes().isNotEmpty() }
            tag("tab-settings").assertIsSelected()
        }
    }

    @Test fun demoClockPauseResumeAndRestart() {
        launch("reset" to true, "pause" to true, "lang" to "en", "screen" to "settings")
        tag("demo-clock-status").performScrollTo().assertTextContains("paused", substring = true)
        click("demo-pause")
        tag("demo-clock-status").assertTextContains("running", substring = true)
        click("demo-restart")
        tag("demo-clock").assertTextContains("23:49")
        click("demo-pause")
        tag("demo-clock-status").assertTextContains("paused", substring = true)
    }

    @Test fun keyboardDoesNotCoverTheFieldAndHidesTheTabs() {
        launch("reset" to true, "pause" to true, "lang" to "fr", "screen" to "settings")
        // The keyboard is shown only for a window that has the input focus. On a loaded CI emulator the activity
        // window got the focus after the first frame, so a tap right after launch could be ignored (TASK 015-C).
        rule.waitUntil(15_000) { var f = false; scenario!!.onActivity { a -> f = a.hasWindowFocus() }; f }
        tag("settings-address").performScrollTo().performClick()
        var imeBottom = 0
        // 15 s: the first keyboard of a cold CI emulator (software GPU) took longer than 5 s to appear (TASK 015-C).
        // Only the waiting time changed; the keyboard must still really appear and must not cover the field.
        rule.waitUntil(15_000) {
            scenario!!.onActivity { a ->
                imeBottom = ViewCompat.getRootWindowInsets(a.window.decorView)?.getInsets(WindowInsetsCompat.Type.ime())?.bottom ?: 0
            }
            imeBottom > 400 // a real on-screen keyboard, not just the navigation bar
        }
        rule.waitForIdle()
        Thread.sleep(600) // bring-into-view runs after the keyboard animation
        rule.waitForIdle()
        var rootHeight = 0
        scenario!!.onActivity { a -> rootHeight = a.window.decorView.height }
        val field = tag("settings-address").fetchSemanticsNode().boundsInWindow
        assertTrue("field bottom ${field.bottom} must be above the keyboard top ${rootHeight - imeBottom}",
            field.bottom <= rootHeight - imeBottom)
        assertTrue("tab bar hidden while typing", rule.onAllNodes(hasTestTag("tabs")).fetchSemanticsNodes().isEmpty())
    }

    /**
     * Accessibility (TASK 011-B): every node TalkBack can activate or type into has a spoken name (text, content
     * description or field text/label), on the 3 screens in FR and EN. Not a TalkBack run.
     */
    @Test fun everyControlHasAnAccessibleName() {
        val actionable = SemanticsMatcher("clickable or editable") {
            it.config.contains(androidx.compose.ui.semantics.SemanticsActions.OnClick) ||
                it.config.contains(androidx.compose.ui.semantics.SemanticsActions.SetText)
        }
        fun unnamed(where: String): List<String> = rule.onAllNodes(actionable).fetchSemanticsNodes().mapNotNull { n ->
            val c = n.config
            val text = (c.getOrNull(SemanticsProperties.Text)?.joinToString { it.text } ?: "") +
                (c.getOrNull(SemanticsProperties.ContentDescription)?.joinToString() ?: "") +
                (c.getOrNull(SemanticsProperties.EditableText)?.text ?: "")
            if (text.isBlank()) "$where: tag='${c.getOrNull(SemanticsProperties.TestTag) ?: "-"}'" else null
        }
        for (lang in listOf("fr", "en")) {
            launch("reset" to true, "pause" to true, "lang" to lang)
            tag("countdown").assertIsDisplayed()
            for (t in listOf("countdown", "mochi-bubble", "demo-badge")) {
                val n = tag(t).fetchSemanticsNode()
                val spoken = (n.config.getOrNull(SemanticsProperties.Text)?.joinToString { it.text } ?: "") +
                    (n.config.getOrNull(SemanticsProperties.ContentDescription)?.joinToString() ?: "")
                assertTrue("$lang: $t has no spoken text", spoken.isNotBlank())
            }
            val missing = unnamed("$lang home").toMutableList()
            click("tab-route"); tag("route-summary").assertIsDisplayed()
            missing += unnamed("$lang route")
            click("tab-settings"); tag("settings-card").assertIsDisplayed()
            missing += unnamed("$lang settings")
            assertEquals("controls without an accessible name", emptyList<String>(), missing)
            scenario?.close()
        }
    }
}
