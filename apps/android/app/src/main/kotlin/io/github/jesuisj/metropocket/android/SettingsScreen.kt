package io.github.jesuisj.metropocket.android

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.onFocusEvent
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.disabled
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.unit.dp
import io.github.jesuisj.metropocket.core.AppLanguage
import io.github.jesuisj.metropocket.core.DemoScenario
import io.github.jesuisj.metropocket.core.L10n
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

@Composable
private fun Label(s: String) = Txt(s, body(14, FontWeight.Bold), Modifier.padding(bottom = 6.dp).semantics { heading() })

/** Text field in the Concept D style; scrolls itself above the keyboard when focused. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun RetroTextField(value: String, placeholder: String, tag: String, label: String, onChange: (String) -> Unit) {
    val requester = remember { BringIntoViewRequester() }
    val scope = rememberCoroutineScope()
    val focus = LocalFocusManager.current
    BasicTextField(
        value = value, onValueChange = onChange, singleLine = true, textStyle = body(15),
        cursorBrush = SolidColor(Palette.pixelPrimary),
        keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Sentences, imeAction = ImeAction.Done),
        keyboardActions = KeyboardActions(onDone = { focus.clearFocus() }),
        modifier = Modifier.fillMaxWidth().bringIntoViewRequester(requester)
            .onFocusEvent { if (it.isFocused) scope.launch { delay(350); requester.bringIntoView() } }
            .semantics { contentDescription = label }.testTag(tag),
        decorationBox = { inner ->
            Box(Modifier.fillMaxWidth().heightIn(min = MinTouch).roundedBox(Palette.field, 10.dp, Palette.shellDark)
                .padding(horizontal = 12.dp), contentAlignment = Alignment.CenterStart) {
                if (value.isEmpty()) Txt(placeholder, body(15, color = Palette.pixelSecondary), maxLines = 1)
                inner()
            }
        },
    )
}

@Composable
private fun RetroSwitch(on: Boolean, label: String, onChange: (Boolean) -> Unit) {
    Box(
        Modifier.size(width = 56.dp, height = MinTouch)
            .toggleable(value = on, role = Role.Switch, onValueChange = onChange)
            .semantics { contentDescription = label }.testTag("settings-location"),
        contentAlignment = Alignment.Center,
    ) {
        Box(Modifier.size(52.dp, 30.dp).roundedBox(if (on) Palette.lcd else Palette.shellDark, 15.dp, Palette.pixelPrimary)) {
            Box(Modifier.align(Alignment.CenterStart).offset(x = if (on) 27.dp else 5.dp).size(20.dp).background(Palette.pixelPrimary, CircleShape))
        }
    }
}

@Composable
private fun LanguageSegment(selected: AppLanguage, onSelect: (AppLanguage) -> Unit) {
    val shape = RoundedCornerShape(12.dp)
    Row(Modifier.clip(shape).border(2.dp, Palette.pixelPrimary, shape)) {
        listOf(AppLanguage.FR to "Français", AppLanguage.EN to "English").forEach { (lang, name) ->
            val on = selected == lang
            Box(
                Modifier.heightIn(min = MinTouch).background(if (on) Palette.pixelPrimary else Color.Transparent)
                    .selectable(selected = on, role = Role.RadioButton) { onSelect(lang) }
                    .padding(horizontal = 16.dp).testTag("lang-${lang.code}"),
                contentAlignment = Alignment.Center,
            ) { Txt(name, body(14, FontWeight.Bold, if (on) Palette.lcd else Palette.pixelPrimary)) }
        }
    }
}

/**
 * Address search is not connected (no geocoding API in DEMO). The control is disabled but must read as
 * unavailable: dashed muted outline and an explicit label, plus the instruction to type the address and save.
 */
@Composable
private fun SearchUnavailable(l: L10n) {
    Box(
        Modifier.heightIn(min = MinTouch).roundedBox(Palette.shell, Radius.button).dashedBorder(Palette.shellInk, Radius.button)
            .padding(horizontal = 14.dp)
            .semantics(mergeDescendants = true) { disabled(); stateDescription = l.t("searchHow") }.testTag("settings-search"),
        contentAlignment = Alignment.Center,
    ) { Txt(l.t("searchUnavailable"), body(15, FontWeight.SemiBold, Palette.shellInk), maxLines = 1) }
}

@Composable
fun SettingsCard(model: AppModel) {
    val l = model.l
    val d = model.draft
    Card(Modifier.testTag("settings-card")) {
        CardTitle(l.t("setTitle"))
        Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Column {
                Label(l.t("homeAddr"))
                // Phone width: the field takes the full row, the unavailable search button goes below (prototype flex-wrap).
                RetroTextField(d.homeAddress, l.t("homePlaceholder"), "settings-address", l.t("homeAddr")) { v ->
                    model.updateDraft { it.copy(homeAddress = v) }
                }
                Spacer(Modifier.padding(top = 8.dp))
                SearchUnavailable(l)
                Txt(l.t("searchHow"), body(13, FontWeight.SemiBold), Modifier.padding(top = 6.dp).testTag("settings-search-note"))
                SmallNote(l.t("addrLocal"), 13, Modifier.padding(top = 2.dp))
            }
            Column {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Txt(l.t("useLoc"), body(14, FontWeight.Bold), Modifier.weight(1f))
                    RetroSwitch(d.useLocation, l.t("useLoc")) { v -> model.updateDraft { it.copy(useLocation = v) } }
                }
                SmallNote(l.t("locNote"), 13, Modifier.testTag("location-note"))
            }
            if (!d.useLocation) {
                Column {
                    Label(l.t("manual"))
                    RetroTextField(d.manualStation, l.t("manualPlaceholder"), "settings-manual", l.t("manual")) { v ->
                        model.updateDraft { it.copy(manualStation = v) }
                    }
                    SmallNote(l.t("manualHint"), 13, Modifier.padding(top = 6.dp))
                }
            }
            Column {
                Label(l.t("language"))
                LanguageSegment(model.settings.language) { model.setLanguage(it) }
            }
            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Txt(l.t("dataSrc"), body(14, FontWeight.Bold), Modifier.semantics { heading() })
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    if (model.showsDemoBadge) DemoChip(l)
                    Txt(l.t("dataDemo"), body(15, FontWeight.SemiBold))
                }
                SmallNote(l.t("prim"), 13, Modifier.testTag("prim-note"))
            }
            PrimaryButton(l.t("save"), "settings-save") { model.saveSettings() }
            Txt(if (model.hasUnsavedChanges) l.t("unsaved") else (model.toast ?: " "), body(14),
                Modifier.semantics { liveRegion = LiveRegionMode.Polite }.testTag("settings-status"))
        }
    }
}

/** Android counterpart of the macOS "Démo" menu (same as iOS): the 14 DEMO scenarios + clock controls. */
@Composable
fun DemoToolsCard(model: AppModel) {
    val l = model.l
    Card(Modifier.testTag("demo-tools")) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.weight(1f)) { CardTitle(l.t("demoTools")) }
            DemoChip(l)
        }
        SmallNote(l.t("demoToolsHint"), 13, Modifier.padding(bottom = 10.dp))
        ScenarioGroup(model, l.t("demoStates"), DemoScenario.mochiStates)
        Spacer(Modifier.padding(top = 10.dp))
        ScenarioGroup(model, l.t("demoSituations"), DemoScenario.situations)
        SmallNote(if (model.clock.isPaused) l.t("demoClockPaused") else l.t("demoClockRunning"), 13,
            Modifier.padding(top = 12.dp, bottom = 6.dp).testTag("demo-clock-status"))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            GhostButton(if (model.clock.isPaused) l.t("menuResume") else l.t("menuPause"), "demo-pause") { model.togglePause() }
            GhostButton(l.t("menuRestart"), "demo-restart") { model.restartScenarioTime() }
        }
    }
}

@Composable
private fun ScenarioGroup(model: AppModel, title: String, items: List<DemoScenario>) {
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Txt(title, body(14, FontWeight.Bold), Modifier.semantics { heading() })
        items.forEach { sc ->
            val on = model.scenario == sc
            Row(
                Modifier.fillMaxWidth().heightIn(min = MinTouch)
                    .roundedBox(if (on) Palette.lcd else Palette.paper, 10.dp, if (on) Palette.pixelPrimary else Palette.shellDark)
                    .selectable(selected = on, role = Role.RadioButton) { model.load(sc) }
                    .padding(horizontal = 12.dp).testTag("scenario-${sc.id}"),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Txt(if (on) "●" else "○", body(14, FontWeight.Bold), Modifier.width(14.dp).semantics { contentDescription = "" })
                Txt(model.l.t("sc_" + sc.id), body(15, if (on) FontWeight.Bold else FontWeight.Normal), Modifier.padding(vertical = 6.dp))
            }
        }
    }
}
