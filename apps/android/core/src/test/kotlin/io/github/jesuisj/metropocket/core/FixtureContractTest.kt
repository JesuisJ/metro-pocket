package io.github.jesuisj.metropocket.core

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assert.assertFalse
import org.junit.Test

/** Shared data contract and the 10 shared fixtures (#11), same checks as the Swift FixtureContractTests. */
@Suppress("UNCHECKED_CAST")
class FixtureContractTest {
    private val names = MockTransitDataProvider.fixtureNames
    private val schema by lazy { Json.parse(Repo.text("shared/api-contracts/journey.schema.json")) as Map<String, Any> }

    @Test fun tenFixturesExistInShared() {
        val files = Repo.file("shared/test-fixtures").list()!!.filter { it.endsWith(".json") }.sorted()
        assertEquals(names.map { "$it.json" }.sorted(), files)
        assertEquals(10, files.size)
    }

    @Test fun everyFixtureMatchesTheSchema() {
        for (n in names) {
            val json = Json.parse(Repo.text("shared/test-fixtures/$n.json"))
            val errors = MiniSchema(schema).validate(json, schema)
            assertTrue("$n: $errors", errors.isEmpty())
        }
    }

    @Test fun schemaValidatorRejectsBrokenData() {
        // Negative control: the validator must actually catch errors.
        val json = (Json.parse(Repo.text("shared/test-fixtures/normal.json")) as Map<String, Any>).toMutableMap()
        json["source"] = "fake"
        json.remove("condition")
        val j = (json["journey"] as Map<String, Any>).toMutableMap()
        j["departure"] = "00:12"
        json["journey"] = j
        val errors = MiniSchema(schema).validate(json, schema)
        assertTrue("$errors", errors.size >= 3)
    }

    @Test fun everyFixtureDecodesAndIsDemo() {
        for (n in names) {
            val s = Repo.fixture(n)
            assertEquals(n, s.id)
            assertEquals(DataSource.DEMO, s.source)
            assertEquals("Europe/Paris", s.timeZone)
            assertTrue(n, s.checkpoints.isNotEmpty())
        }
    }

    @Suppress("UNCHECKED_CAST")
    @Test fun tokensMatchKotlinRulesAndPalette() {
        val tokens = Json.parse(Repo.text("shared/design-tokens/tokens.json")) as Map<String, Any>
        val rules = tokens["rules"] as Map<String, Long>
        assertEquals(Rules.RECOMMENDED_MARGIN_MINUTES.toLong(), rules["recommendedMarginMinutes"])
        assertEquals(Rules.CATCH_MARGIN_MINUTES.toLong(), rules["catchMarginMinutes"])
        assertEquals(Rules.STALE_AFTER_MINUTES.toLong(), rules["staleAfterMinutes"])
        assertEquals(Rules.IDLE_ABOVE_MINUTES.toLong(), rules["mochiIdleAboveMinutes"])
        assertEquals(Rules.RUN_BELOW_MINUTES.toLong(), rules["mochiRunBelowMinutes"])
        val frames = tokens["mochiFrameSeconds"] as Map<String, Double>
        for (s in MochiState.entries) assertEquals(s.raw, frames[s.raw]!!, s.framePeriod, 0.0)
        val colors = tokens["color"] as Map<String, String>
        assertEquals(colors.keys, DesignTokens.colors.keys)
        for ((k, hex) in colors) assertEquals(k, hex.removePrefix("#").toLong(16), DesignTokens.colors[k])
        val radius = tokens["radius"] as Map<String, Long>
        for ((k, v) in radius) assertEquals(k, v.toInt(), DesignTokens.radius[k])
        assertEquals(DesignTokens.MIN_TARGET.toLong(), tokens["minTarget"])
        assertEquals(DesignTokens.BOTTOM_TAB_HEIGHT.toLong(), tokens["bottomTabHeight"])
        val type = tokens["type"] as Map<String, Long>
        for ((k, v) in type) assertEquals(k, v.toInt(), DesignTokens.type[k])
    }

    @Test fun validJourneysHaveContiguousLegs() {
        for (n in listOf("normal", "after-midnight", "dst-spring", "dst-autumn", "stale-data")) {
            val j = Repo.fixture(n).journey!!
            assertNull(n, Rules.validate(j))
            assertEquals(n, j.durationMinutes, j.legs.sumOf { it.durationMinutes })
        }
    }

    @Test fun fixturesContainNoPersonalData() {
        for (n in names) {
            val text = Repo.text("shared/test-fixtures/$n.json")
            assertFalse(n, text.lowercase().contains("rue "))
            assertFalse(n, text.contains("latitude"))
        }
    }

    @Test fun jsonParserHandlesEscapesAndRejectsGarbage() {
        assertEquals(mapOf("a" to listOf(1L, 2.5, true, JsonNull), "b" to "é\n\"x\""),
            Json.parse("""{"a":[1,2.5,true,null],"b":"é\n\"x\""}"""))
        for (bad in listOf("{", "[1,]", "{\"a\" 1}", "tru", "\"x", "1 2")) {
            assertTrue(bad, runCatching { Json.parse(bad) }.isFailure)
        }
    }
}
