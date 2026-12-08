package io.github.jesuisj.metropocket.android

import android.app.Application
import android.content.Context
import android.content.Intent
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import io.github.jesuisj.metropocket.core.AppLanguage
import io.github.jesuisj.metropocket.core.DataCondition
import io.github.jesuisj.metropocket.core.DataSource
import io.github.jesuisj.metropocket.core.DemoClock
import io.github.jesuisj.metropocket.core.DemoScenario
import io.github.jesuisj.metropocket.core.HomeStatus
import io.github.jesuisj.metropocket.core.HomeStatusEngine
import io.github.jesuisj.metropocket.core.KeyValueStore
import io.github.jesuisj.metropocket.core.L10n
import io.github.jesuisj.metropocket.core.MockTransitDataProvider
import io.github.jesuisj.metropocket.core.ProviderError
import io.github.jesuisj.metropocket.core.ProviderFactory
import io.github.jesuisj.metropocket.core.ResourceReader
import io.github.jesuisj.metropocket.core.SettingsStore
import io.github.jesuisj.metropocket.core.TransitScenario
import io.github.jesuisj.metropocket.core.UserSettings
import java.time.Instant
import java.util.Locale

enum class AppScreen(val key: String, val titleKey: String) {
    HOME("home", "sHome"), ROUTE("route", "sRoute"), SETTINGS("settings", "sSettings");

    val icon get() = key

    companion object {
        fun of(s: String?) = entries.firstOrNull { it.key == s }
    }
}

/** SharedPreferences behind the core SettingsStore. `commit()` so a save survives an immediate process kill. */
class PrefsStore(context: Context) : KeyValueStore {
    private val prefs = context.getSharedPreferences("metro-pocket-settings", Context.MODE_PRIVATE)
    override fun getString(key: String): String? = prefs.getString(key, null)
    override fun getBoolean(key: String): Boolean? = if (prefs.contains(key)) prefs.getBoolean(key, true) else null
    override fun write(strings: Map<String, String>, booleans: Map<String, Boolean>) {
        val e = prefs.edit()
        strings.forEach { (k, v) -> e.putString(k, v) }
        booleans.forEach { (k, v) -> e.putBoolean(k, v) }
        e.commit()
    }
    override fun remove(keys: List<String>) {
        val e = prefs.edit()
        keys.forEach(e::remove)
        e.commit()
    }
}

/**
 * App state (port of the Swift AppModel). One DEMO clock drives countdown, Mochi and badges.
 * Launch extras (review and UI tests only), same names as the iOS launch arguments:
 *   scenario=READY|…|dst-autumn   lang=fr|en (session only, not saved)   screen=home|route|settings
 *   pause=true (freeze the DEMO clock)   reset=true (delete saved settings before starting)
 */
class AppModel(app: Application) : AndroidViewModel(app) {
    private val reader = ResourceReader { path -> app.assets.open(path).use { it.readBytes().toString(Charsets.UTF_8) } }
    private val tables = L10n.tables(reader.read("translations/strings.json"))
    val store = SettingsStore(PrefsStore(app), AppLanguage.systemDefault(listOf(Locale.getDefault().toLanguageTag())))
    /** Android apps have no environment variables: the factory gets an empty map, so the Mock is always chosen. */
    private val environment: Map<String, String> = emptyMap()

    var screen by mutableStateOf(AppScreen.HOME)
        private set
    /** Saved settings (what the app uses). */
    var settings by mutableStateOf(store.load())
        private set
    /** Settings form being edited (saved with the Save button; language applies at once). */
    var draft by mutableStateOf(settings)
    var toast by mutableStateOf<String?>(null)
        private set
    var scenario by mutableStateOf(DemoScenario.default)
        private set
    var snapshot by mutableStateOf<TransitScenario?>(null)
        private set
    var loadError by mutableStateOf<String?>(null)
        private set
    /** Real time, refreshed every second while the app is visible. */
    var realNow by mutableStateOf(Instant.now())
        private set
    var clock by mutableStateOf(DemoClock.start(null, realNow, paused = false))
        private set
    private var configured = false

    init {
        load(scenario)
    }

    /** Applies launch extras once per ViewModel (not again after rotation or re-entry). */
    fun configure(intent: Intent?) {
        if (configured) return
        configured = true
        val ex = intent?.extras ?: return
        if (ex.getBoolean("reset", false)) {
            store.reset()
            settings = store.load()
            draft = settings
        }
        val sc = ex.getString("scenario")?.let(DemoScenario::named) ?: DemoScenario.default
        load(sc, paused = ex.getBoolean("pause", false))
        AppLanguage.of(ex.getString("lang"))?.let { setLanguage(it, persist = false) }
        AppScreen.of(ex.getString("screen"))?.let { screen = it }
    }

    fun tick(now: Instant = Instant.now()) {
        realNow = now
    }

    // Data

    fun load(sc: DemoScenario, paused: Boolean? = null) {
        scenario = sc
        val keepPaused = paused ?: clock.isPaused
        val provider = ProviderFactory.make(environment, reader, sc)
        try {
            val mock = provider as? MockTransitDataProvider ?: throw ProviderError.NotConfigured()
            snapshot = mock.loadSnapshot()
            loadError = null
        } catch (e: Exception) {
            // PRIM stub or a broken fixture: show UNKNOWN, never fall back silently.
            snapshot = null
            loadError = e.message
        }
        clock = DemoClock.start(snapshot?.now, realNow, keepPaused)
    }

    val demoNow: Instant? get() = clock.now(realNow)

    val status: HomeStatus
        get() {
            val s = snapshot ?: return HomeStatusEngine.compute(
                TransitScenario(id = "error", source = DataSource.PRIM, fetchedAt = null, now = null,
                    condition = DataCondition.API_ERROR, journey = null, nextDepartures = null),
                now = null,
            )
            // The Mock "refreshes" with the running clock, so its data age stays the one of the fixture.
            val fetched = s.fetchedAt?.plusMillis(clock.elapsedMs(realNow))
            return HomeStatusEngine.compute(s, demoNow, fetched)
        }

    /** DEMO badge is mandatory for Mock data; no setting can hide it. */
    val showsDemoBadge: Boolean get() = snapshot?.source != DataSource.PRIM

    fun togglePause() {
        clock = if (clock.isPaused) clock.resumed(realNow) else clock.paused(realNow)
    }

    fun restartScenarioTime() = load(scenario)

    // Language & settings

    val l: L10n get() = L10n(settings.language, tables.getValue(settings.language))

    fun setLanguage(lang: AppLanguage, persist: Boolean = true) {
        settings = settings.copy(language = lang)
        draft = draft.copy(language = lang)
        if (persist) store.saveLanguage(lang)
    }

    val hasUnsavedChanges: Boolean
        get() = draft.copy(language = AppLanguage.FR) != settings.copy(language = AppLanguage.FR)

    fun updateDraft(f: (UserSettings) -> UserSettings) {
        draft = f(draft)
        toast = null
    }

    fun saveSettings() {
        store.save(draft.copy(language = settings.language))
        settings = store.load()
        draft = settings
        toast = l.t("saved")
    }

    fun go(s: AppScreen) {
        screen = s
        toast = null
    }

    /** Origin label: current location, or the manual station when location is off. */
    val originLabel: String
        get() = if (!settings.useLocation && settings.manualStation.isNotEmpty()) settings.manualStation else l.t("here")
}
