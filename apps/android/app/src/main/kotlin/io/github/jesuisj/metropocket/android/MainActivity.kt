package io.github.jesuisj.metropocket.android

import android.graphics.Color as AndroidColor
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.isImeVisible
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.testTagsAsResourceId
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.repeatOnLifecycle
import io.github.jesuisj.metropocket.core.ServiceTime
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** Métro Pocket for Android (Kotlin + Jetpack Compose, native). Logic in :core (Kotlin port of the Swift core). */
class MainActivity : ComponentActivity() {
    private val model: AppModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        // Edge-to-edge with dark system-bar icons on the light Concept D shell.
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.light(AndroidColor.TRANSPARENT, AndroidColor.TRANSPARENT),
            navigationBarStyle = SystemBarStyle.light(AndroidColor.TRANSPARENT, AndroidColor.TRANSPARENT),
        )
        super.onCreate(savedInstanceState)
        model.configure(intent)
        setContent { MetroPocketApp(model) }
        // DEMO clock: one tick per second while the app is visible (stops in the background).
        lifecycleScope.launch {
            repeatOnLifecycle(Lifecycle.State.STARTED) {
                while (true) {
                    model.tick()
                    delay(1000 - System.currentTimeMillis() % 1000)
                }
            }
        }
    }
}

/**
 * Phone layout of Concept D (the approved "mobile 390" design, same composition as iOS): top bar with gear,
 * LCD in row style, cards stacked, bottom tabs above the navigation bar. No Compact Mode on mobile.
 */
@OptIn(ExperimentalLayoutApi::class, ExperimentalComposeUiApi::class)
@Composable
fun MetroPocketApp(model: AppModel, animated: Boolean = true) {
    val d = LocalDensity.current
    // System font size is followed for body text, capped at 1.35× like iOS so the LCD layout keeps working.
    CompositionLocalProvider(LocalDensity provides Density(d.density, minOf(d.fontScale, MAX_FONT_SCALE))) {
        BackHandler(enabled = model.screen != AppScreen.HOME) { model.go(AppScreen.HOME) }
        val scroll = rememberScrollState()
        LaunchedEffect(model.screen) { scroll.scrollTo(0) }
        val imeVisible = WindowInsets.isImeVisible
        Column(
            Modifier.fillMaxSize().background(Palette.shell).semantics { testTagsAsResourceId = true },
        ) {
            TopBar(model, Modifier.windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Top + WindowInsetsSides.Horizontal)))
            Box(
                Modifier.weight(1f).fillMaxWidth()
                    .windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Horizontal))
                    .windowInsetsPadding(WindowInsets.ime)
                    .verticalScroll(scroll).testTag("scroll"),
                contentAlignment = Alignment.TopCenter,
            ) {
                Column(
                    Modifier.widthIn(max = 600.dp).fillMaxWidth().padding(start = 12.dp, end = 12.dp, bottom = 16.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    val st = model.status
                    val l = model.l
                    when (model.screen) {
                        AppScreen.HOME -> {
                            LCDDevice(st, l, animated)
                            LastRideCard(st, l, model.originLabel) { model.go(AppScreen.ROUTE) }
                            NextDepartureCard(st, l, animated)
                        }
                        AppScreen.ROUTE -> RouteScreen(st, l, model.originLabel)
                        AppScreen.SETTINGS -> {
                            SettingsCard(model)
                            DemoToolsCard(model)
                        }
                    }
                }
            }
            // The tab bar is hidden while the keyboard is up (it would otherwise sit on top of the keyboard).
            if (!imeVisible) BottomTabs(model)
        }
    }
}

/** Top bar: logo, DEMO clock, DEMO chip, settings gear. */
@Composable
private fun TopBar(model: AppModel, modifier: Modifier) {
    val fonts = rememberFonts()
    val l = model.l
    val now = model.demoNow?.let(ServiceTime::hm) ?: "--:--"
    Row(
        modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Txt("Métro Pocket", pixelStyle(fonts, 20, bold = true), Modifier.weight(1f), maxLines = 1)
        Txt(now, digitStyle(fonts, 11), Modifier.semantics { contentDescription = "${l.t("now")} $now" }.testTag("demo-clock"))
        if (model.showsDemoBadge) DemoChip(l)
        IconButton("settings", l.t("openSettings"), "gear") { model.go(AppScreen.SETTINGS) }
    }
}

@Composable
private fun BottomTabs(model: AppModel) {
    Row(
        Modifier.fillMaxWidth().background(Palette.paper)
            .drawBehind { drawLine(Palette.shellDark, Offset(0f, 0f), Offset(size.width, 0f), 2.dp.toPx()) }
            .windowInsetsPadding(WindowInsets.navigationBars).testTag("tabs"),
    ) {
        AppScreen.entries.forEach { s ->
            val on = model.screen == s
            val col = if (on) Palette.pixelPrimary else Palette.pixelSecondary
            Column(
                Modifier.weight(1f).heightIn(min = 56.dp)
                    .selectable(selected = on, role = Role.Tab) { model.go(s) }.testTag("tab-${s.key}"),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center,
            ) {
                Box(Modifier.then(if (on) Modifier.roundedBox(Palette.lcd, 4.dp) else Modifier).padding(4.dp)) {
                    PixelIcon(s.icon, 20.dp, col)
                }
                Txt(model.l.t(s.titleKey), body(12, if (on) FontWeight.Bold else FontWeight.Normal, col))
            }
        }
    }
}
