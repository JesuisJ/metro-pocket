package io.github.jesuisj.metropocket.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

@Suppress("UNCHECKED_CAST")
class ProviderTest {
    @Test fun factoryUsesMockWithoutKeyOrWithDemoFlag() {
        assertEquals(ProviderFactory.Choice.MOCK, ProviderFactory.choose(emptyMap()))
        assertEquals(ProviderFactory.Choice.MOCK, ProviderFactory.choose(mapOf("PRIM_API_KEY" to "  ")))
        assertEquals(ProviderFactory.Choice.MOCK, ProviderFactory.choose(mapOf("PRIM_API_KEY" to "x", "METRO_POCKET_DEMO" to "1")))
        assertEquals(ProviderFactory.Choice.PRIM, ProviderFactory.choose(mapOf("PRIM_API_KEY" to "x")))
    }

    @Test fun mockIsAlwaysDemo() {
        for (sc in DemoScenario.all) {
            val p = MockTransitDataProvider(Repo.reader, sc)
            assertEquals(DataSource.DEMO, p.source)
            assertEquals(DataSource.DEMO, p.homeScenario(Place(Place.Kind.ORIGIN)).source)
        }
    }

    @Test fun primStubNeverPretendsToWork() {
        val p = PrimTransitDataProvider()
        assertTrue(runCatching { p.homeScenario(Place(Place.Kind.ORIGIN)) }.exceptionOrNull() is ProviderError.NotConfigured)
        assertTrue(runCatching { p.searchPlaces("Nation") }.exceptionOrNull() is ProviderError.NotConfigured)
    }

    @Test fun mockSearchAndLocationAreNotFaked() {
        val p = MockTransitDataProvider(Repo.reader)
        assertTrue(runCatching { p.searchPlaces("Vincennes") }.exceptionOrNull() is ProviderError.NotSupported)
        assertTrue(runCatching { p.nearbyStops(Coordinate(0.0, 0.0)) }.exceptionOrNull() is ProviderError.NotSupported)
    }

    @Test fun brokenOrMissingFixtureIsAnErrorNotAFallback() {
        val missing = MockTransitDataProvider(ResourceReader { error("no file") }, DemoScenario.default)
        assertTrue(runCatching { missing.loadSnapshot() }.exceptionOrNull() is ProviderError.ScenarioNotFound)
        val broken = MockTransitDataProvider(ResourceReader { "{\"id\":" }, DemoScenario.default)
        assertTrue(runCatching { broken.loadSnapshot() }.exceptionOrNull() is ProviderError.Decoding)
    }

    @Test fun demoScenarioIdsAreUniqueAndResolvable() {
        assertEquals(DemoScenario.all.size, DemoScenario.all.map { it.id }.toSet().size)
        assertEquals(14, DemoScenario.all.size)
        assertEquals(DemoScenario.default, DemoScenario.named("ready"))
        assertEquals("dst-autumn", DemoScenario.named("dst-autumn")?.fixture)
        assertNull(DemoScenario.named("nope"))
        for (sc in DemoScenario.all) MockTransitDataProvider(Repo.reader, sc).loadSnapshot()
    }

    /** Static check: no networking API anywhere in the Android sources, and no INTERNET permission. */
    @Test fun androidSourcesDoNotUseTheNetwork() {
        val src = Repo.file("apps/android")
        val banned = listOf("HttpURLConnection", "URLConnection", "okhttp", "OkHttp", "Retrofit", "WebView", "Socket(",
            "http://", "https://", "android.permission.INTERNET")
        var checked = 0
        src.walkTopDown()
            .onEnter { it.name != "build" && !it.name.startsWith(".") }
            .filter { it.isFile && (it.extension == "kt" || it.name == "AndroidManifest.xml") }
            .filter { !it.path.contains("/src/test/") } // this file lists the banned words itself
            .forEach { f ->
                // The Android XML namespace URI is a name, not a network address.
                val text = f.readText().replace("xmlns:android=\"http://schemas.android.com/apk/res/android\"", "")
                for (b in banned) assertFalse("${f.name} contains $b", text.contains(b))
                checked++
            }
        assertTrue("files checked: $checked", checked > 10)
        assertTrue(File(src, "app/src/main/AndroidManifest.xml").readText().contains("<manifest"))
    }
}

class SettingsTest {
    class MemoryKv : KeyValueStore {
        val strings = HashMap<String, String>()
        val bools = HashMap<String, Boolean>()
        override fun getString(key: String) = strings[key]
        override fun getBoolean(key: String) = bools[key]
        override fun write(strings: Map<String, String>, booleans: Map<String, Boolean>) {
            this.strings.putAll(strings); bools.putAll(booleans)
        }
        override fun remove(keys: List<String>) = keys.forEach { strings.remove(it); bools.remove(it) }
    }

    @Test fun defaultsWhenNothingSaved() {
        assertEquals(UserSettings("", true, "", AppLanguage.FR), SettingsStore(MemoryKv(), AppLanguage.FR).load())
    }

    @Test fun saveThenNewInstanceRestores() {
        // A new store instance on the same storage = app relaunch. Fictional test address only.
        val kv = MemoryKv()
        SettingsStore(kv, AppLanguage.FR).save(UserSettings("  1 rue Test, 75000 Paris ", false, "Nation", AppLanguage.EN))
        val r = SettingsStore(kv, AppLanguage.FR).load()
        assertEquals("1 rue Test, 75000 Paris", r.homeAddress)
        assertTrue(!r.useLocation && r.manualStation == "Nation" && r.language == AppLanguage.EN)
    }

    @Test fun languageCanBeSavedAlone() {
        val kv = MemoryKv()
        SettingsStore(kv, AppLanguage.FR).saveLanguage(AppLanguage.EN)
        assertEquals(AppLanguage.EN, SettingsStore(kv, AppLanguage.FR).load().language)
    }

    @Test fun resetRemovesEverySavedSetting() {
        val kv = MemoryKv()
        val store = SettingsStore(kv, AppLanguage.FR)
        store.save(UserSettings("x", false, "y", AppLanguage.EN))
        store.reset()
        assertEquals(UserSettings(language = AppLanguage.FR), store.load())
    }

    @Test fun systemLanguageDefault() {
        assertEquals(AppLanguage.EN, AppLanguage.systemDefault(listOf("en-GB")))
        assertEquals(AppLanguage.FR, AppLanguage.systemDefault(listOf("ko-KR", "fr-FR")))
        assertEquals(AppLanguage.FR, AppLanguage.systemDefault(listOf("ko-KR")))
    }
}

class L10nTest {
    private val fr = Repo.l10n(AppLanguage.FR)
    private val en = Repo.l10n(AppLanguage.EN)

    @Test fun sameKeysInBothLanguagesAndNoEmptyValue() {
        val f = Repo.tables.getValue(AppLanguage.FR); val e = Repo.tables.getValue(AppLanguage.EN)
        assertTrue(f.size > 100)
        assertEquals(f.keys, e.keys)
        for ((k, v) in f + e) assertTrue(k, v.isNotEmpty())
    }

    @Test fun placeholdersMatchBetweenLanguages() {
        val re = Regex("""\{\w+\}""")
        val f = Repo.tables.getValue(AppLanguage.FR); val e = Repo.tables.getValue(AppLanguage.EN)
        for (k in f.keys) assertEquals(k, re.findAll(f[k]!!).map { it.value }.toSet(), re.findAll(e[k]!!).map { it.value }.toSet())
    }

    @Test fun accentsArePreserved() {
        assertEquals("Réglages", fr.t("sSettings"))
        assertEquals("Prépare-toi !", fr.t("b_READY"))
        assertTrue(fr.t("lateBy").contains("Départ conseillé dépassé"))
        assertEquals("Métro Pocket", fr.t("appName"))
    }

    @Test fun everyStateReasonAndScenarioIsTranslated() {
        for (l in listOf(fr, en)) {
            for (s in MochiState.entries) assertTrue(l.has("b_" + s.raw))
            for (r in UnknownReason.entries) assertTrue(l.has("r_" + r.raw))
            for (sc in DemoScenario.all) assertTrue("sc_${sc.id}", l.has("sc_" + sc.id))
        }
        assertEquals("Attrapable", fr.catchLabel(CatchStatus.CATCHABLE))
        assertEquals("Tight", en.catchLabel(CatchStatus.TIGHT))
        assertEquals("Trop tard", fr.catchLabel(CatchStatus.TOO_LATE))
    }

    @Test fun marginTextsMatchTheRules() {
        assertTrue(fr.t("margin").contains("${Rules.RECOMMENDED_MARGIN_MINUTES} min"))
        assertTrue(en.t("margin").contains("${Rules.RECOMMENDED_MARGIN_MINUTES}-min"))
        assertEquals("Catchable = walk + 2-min margin.", en.t("catchRule", mapOf("m" to "${Rules.CATCH_MARGIN_MINUTES}")))
    }

    @Test fun unavailableSearchIsExplained() {
        assertEquals("Recherche indisponible", fr.t("searchUnavailable"))
        assertEquals("Search unavailable", en.t("searchUnavailable"))
        assertTrue(fr.t("searchHow").contains("pas encore connectée"))
        assertTrue(fr.t("searchHow").contains("puis enregistre"))
        assertTrue(en.t("searchHow").contains("then save"))
    }

    @Test fun pluralTransfers() {
        assertEquals("1 correspondance", fr.transfers(1))
        assertEquals("2 transfers", en.transfers(2))
        assertEquals("Direct", en.transfers(0))
    }

    @Test fun missingKeyReturnsTheKey() {
        assertEquals("no_such_key", fr.t("no_such_key"))
        assertNotEquals(fr.t("sHome"), en.t("sHome"))
    }
}

/** Mochi v2 port checked cell by cell against the golden file shared with macOS / iOS. */
@Suppress("UNCHECKED_CAST")
class MochiSpriteTest {
    @Test fun kotlinPortMatchesThePrototypeCellByCell() {
        val golden = Json.parse(Repo.text("apps/macos/Tests/MetroPocketUITests/Golden/mochi-v2-cells.json")) as Map<String, List<List<String>>>
        assertEquals(6, golden.size)
        for (s in MochiState.entries) {
            val frames = MochiSprite.frames(s)
            assertEquals(2, frames.size)
            frames.forEachIndexed { i, f ->
                val mine = f.map { "${it.x},${it.y},${it.ink.raw}" }.toSet()
                val theirs = golden.getValue(s.raw)[i].toSet()
                assertEquals("${s.raw} frame $i: +${(mine - theirs).sorted()} −${(theirs - mine).sorted()}", theirs, mine)
            }
        }
    }

    @Test fun framesDifferAndStayInsideTheViewBox() {
        val sigs = HashSet<Set<MochiSprite.Cell>>()
        for (s in MochiState.entries) {
            val f = MochiSprite.frames(s)
            assertNotEquals("$s has no animation", f[0].toSet(), f[1].toSet())
            for (c in f[0] + f[1]) {
                assertTrue(c.x >= MochiSprite.VB_MIN_X && c.x < MochiSprite.VB_MIN_X + MochiSprite.VB_WIDTH)
                assertTrue(c.y >= MochiSprite.VB_MIN_Y && c.y < MochiSprite.VB_MIN_Y + MochiSprite.VB_HEIGHT)
            }
            sigs.add(f[0].toSet())
        }
        assertEquals("every state looks different", 6, sigs.size)
    }

    @Test fun pixelIconsAreSevenBySeven() {
        for ((name, g) in PixelIcons.grids) {
            assertEquals(name, 7, g.size)
            g.forEach { assertEquals(name, 7, it.length) }
            assertTrue(name, PixelIcons.cells(name).isNotEmpty())
        }
    }
}

class TimelineTest {
    @Test fun normalRouteRowsMatchThePrototypeOrder() {
        val en = Repo.l10n(AppLanguage.EN)
        val rows = TimelineRow.build(Repo.fixture("normal").journey!!, en, "Current location")
        assertEquals(listOf("pin", "walk", "station", "metro", "station", "transfer", "station", "rer", "station", "walk", "home"),
            rows.map { it.icon })
        assertEquals("00:12", ServiceTime.hm(rows.first().time!!))
        assertEquals("00:46", ServiceTime.hm(rows.last().time!!))
        assertEquals("Transfer · 7 min", rows[5].title)
        assertEquals("Walk 4 min + wait 3 min", rows[5].subtitle)
        assertEquals("9 stops · 15 min", rows[3].subtitle)
        assertEquals("1 stop · 3 min", rows[7].subtitle)
        assertEquals("Home · Vincennes", rows.last().subtitle)
        assertTrue(rows[2].chipInSubtitle && rows[2].line == "M6")
    }
}
