package io.github.jesuisj.metropocket.core

/** Reads a bundled shared file by relative path ("fixtures/normal.json", "translations/strings.json"). */
fun interface ResourceReader {
    fun read(path: String): String
}

sealed class ProviderError(message: String) : Exception(message) {
    /** PRIM is on hold: no key, no request is ever sent. */
    class NotConfigured : ProviderError("notConfigured")
    class NotSupported : ProviderError("notSupported")
    class ScenarioNotFound(name: String) : ProviderError("scenarioNotFound($name)")
    class Decoding(detail: String) : ProviderError("decoding($detail)")
}

data class Coordinate(val latitude: Double, val longitude: Double)

/** Same interface name on all 5 platforms (docs/ARCHITECTURE.md). Screens only talk to this. */
interface TransitDataProvider {
    val source: DataSource
    fun searchPlaces(query: String): List<Place>
    fun nearbyStops(around: Coordinate): List<Place>
    /** The last possible route home, plus next departures at the first boarding stop. */
    fun homeScenario(from: Place): TransitScenario
}

/**
 * DEMO scenarios of the Demo tools. The six Mochi states come from the `normal` fixture
 * (different "now"), except UNKNOWN which uses the `unknown` fixture.
 */
data class DemoScenario(val id: String, val fixture: String, val checkpointLabel: String?) {
    companion object {
        val mochiStates: List<DemoScenario> = MochiState.entries.map { s ->
            if (s == MochiState.UNKNOWN) DemoScenario(s.raw, "unknown", "UNKNOWN") else DemoScenario(s.raw, "normal", s.raw)
        }
        val situations: List<DemoScenario> = listOf(
            "after-midnight", "dst-spring", "dst-autumn", "transfer-fail", "no-route",
            "permission-denied", "api-error", "stale-data",
        ).map { DemoScenario(it, it, null) }
        val all = mochiStates + situations
        /** READY 23:49, same as the approved prototype. */
        val default = mochiStates[1]

        fun named(id: String): DemoScenario? = all.firstOrNull { it.id.equals(id, ignoreCase = true) }
    }
}

/** Reads shared/test-fixtures JSON bundled in the app. Never touches the network. Always DEMO. */
class MockTransitDataProvider(
    private val reader: ResourceReader,
    val scenario: DemoScenario = DemoScenario.default,
) : TransitDataProvider {
    override val source = DataSource.DEMO

    fun loadFixture(name: String): TransitScenario = loadFixture(reader, name)

    /** The scenario snapshot with its reference "now" (checkpoint time for the Mochi review states). */
    fun loadSnapshot(): TransitScenario {
        var s = loadFixture(scenario.fixture)
        val cp = scenario.checkpointLabel?.let { l -> s.checkpoints.firstOrNull { it.label == l } }
        if (cp != null) {
            s = s.copy(now = cp.now, fetchedAt = if (s.fetchedAt != null && s.id == "normal") cp.now else s.fetchedAt)
        }
        return s
    }

    override fun searchPlaces(query: String): List<Place> = throw ProviderError.NotSupported() // not connected (DEMO)
    override fun nearbyStops(around: Coordinate): List<Place> = throw ProviderError.NotSupported() // not connected (DEMO)
    override fun homeScenario(from: Place): TransitScenario = loadSnapshot()

    companion object {
        val fixtureNames = listOf(
            "normal", "after-midnight", "dst-spring", "dst-autumn", "transfer-fail",
            "no-route", "permission-denied", "api-error", "stale-data", "unknown",
        )

        fun loadFixture(reader: ResourceReader, name: String): TransitScenario {
            val text = try {
                reader.read("fixtures/$name.json")
            } catch (e: Exception) {
                throw ProviderError.ScenarioNotFound(name)
            }
            return try {
                // Mock data is DEMO by definition, whatever the file says.
                TransitScenario.decode(text).copy(source = DataSource.DEMO)
            } catch (e: Exception) {
                throw ProviderError.Decoding("$name: ${e.message}")
            }
        }
    }
}

/** PRIM is on hold (Issues #21–#22). This stub never sends a request and always reports NotConfigured. */
class PrimTransitDataProvider : TransitDataProvider {
    override val source = DataSource.PRIM
    override fun searchPlaces(query: String): List<Place> = throw ProviderError.NotConfigured()
    override fun nearbyStops(around: Coordinate): List<Place> = throw ProviderError.NotConfigured()
    override fun homeScenario(from: Place): TransitScenario = throw ProviderError.NotConfigured()
}

object ProviderFactory {
    enum class Choice { MOCK, PRIM }

    /** No key or METRO_POCKET_DEMO=1 → Mock. A PRIM failure is never silently replaced by Mock. */
    fun choose(environment: Map<String, String>): Choice {
        val key = environment["PRIM_API_KEY"]?.trim().orEmpty()
        return if (environment["METRO_POCKET_DEMO"] == "1" || key.isEmpty()) Choice.MOCK else Choice.PRIM
    }

    /** While PRIM is on hold the app always builds the Mock provider; PRIM would return the stub. */
    fun make(environment: Map<String, String>, reader: ResourceReader, scenario: DemoScenario = DemoScenario.default) =
        when (choose(environment)) {
            Choice.MOCK -> MockTransitDataProvider(reader, scenario)
            Choice.PRIM -> PrimTransitDataProvider()
        }
}
