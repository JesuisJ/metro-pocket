package io.github.jesuisj.metropocket.core

import java.time.Instant

/** Where the data came from. DEMO must always be shown with a DEMO badge (no setting hides it). */
enum class DataSource(val json: String) {
    DEMO("demo"), PRIM("prim");

    companion object {
        fun of(s: String) = entries.firstOrNull { it.json == s } ?: throw JsonException("bad source $s")
    }
}

/** Provider-level condition. Anything but OK → Mochi UNKNOWN, no time asserted. */
enum class DataCondition(val json: String) {
    OK("ok"), NO_DATA("noData"), API_ERROR("apiError"), NO_ROUTE("noRoute"), LOCATION_DENIED("locationDenied");

    companion object {
        fun of(s: String) = entries.firstOrNull { it.json == s } ?: throw JsonException("bad condition $s")
    }
}

data class Place(val kind: Kind, val name: String? = null) {
    enum class Kind(val json: String) {
        ORIGIN("origin"), STOP("stop"), HOME("home");

        companion object {
            fun of(s: String) = entries.firstOrNull { it.json == s } ?: throw JsonException("bad place kind $s")
        }
    }
}

enum class LegMode(val json: String) {
    WALK("walk"), METRO("metro"), RER("rer"), BUS("bus"), TRAM("tram"), TRAIN("train"), TRANSFER("transfer");

    /** Public-transport legs (the ones you board). */
    val isTransit: Boolean get() = this != WALK && this != TRANSFER

    companion object {
        fun of(s: String) = entries.firstOrNull { it.json == s } ?: throw JsonException("bad mode $s")
    }
}

data class Leg(
    val mode: LegMode,
    val line: String? = null,
    val direction: String? = null,
    val from: Place,
    val to: Place,
    val departure: Instant,
    val arrival: Instant,
    val stops: Int? = null,
    val distanceMeters: Int? = null,
    val walkMinutes: Int? = null,
    val waitMinutes: Int? = null,
) {
    /** Real elapsed minutes (DST-safe). */
    val durationMinutes: Int get() = ServiceTime.wholeMinutes(departure, arrival)
}

data class Journey(
    /** Route start. The first walk is already included, so the margin is subtracted only once. */
    val departure: Instant,
    val arrival: Instant,
    /** True only when the provider confirmed there is no later route home. */
    val isLastOfService: Boolean,
    val realtime: Boolean,
    val legs: List<Leg>,
) {
    val durationMinutes: Int get() = ServiceTime.wholeMinutes(departure, arrival)
    val transitLegs: List<Leg> get() = legs.filter { it.mode.isTransit }
    /** Boarding of the first vehicle: "Dernier M6" / "Last M6". */
    val lastBoarding: Leg? get() = transitLegs.firstOrNull()
    val transferCount: Int get() = maxOf(0, transitLegs.size - 1)
    /** Walk legs plus the walking part of transfers. */
    val walkingMinutes: Int
        get() = legs.sumOf {
            when (it.mode) {
                LegMode.WALK -> it.durationMinutes
                LegMode.TRANSFER -> it.walkMinutes ?: 0
                else -> 0
            }
        }
}

data class NextDepartures(
    val line: String,
    val mode: LegMode,
    val stop: String,
    val direction: String,
    val walkMinutes: Int,
    /** Stops drawn on the simulated track (Mock only). */
    val track: List<String>? = null,
    val trackStopIndex: Int? = null,
    val times: List<Instant>,
)

/** Expected results stored in fixtures (tests only). */
data class Checkpoint(
    val label: String?,
    val now: Instant?,
    /** Absent = fresh data (fetchedAt == now). */
    val fetchedAt: Instant?,
    val mochi: MochiState,
    val remainingMinutes: Int?,
    val recommendedDeparture: String?,
    val recommendedNextDay: Boolean,
    val stale: Boolean?,
    val nextInMinutes: Int?,
    val nextCatch: CatchStatus?,
)

/** One snapshot returned by a [TransitDataProvider] (shared contract v1, shared/api-contracts/journey.schema.json). */
data class TransitScenario(
    val schemaVersion: Int = 1,
    val id: String,
    val description: String? = null,
    val source: DataSource,
    val timeZone: String = ServiceTime.ZONE_ID,
    val fetchedAt: Instant?,
    val now: Instant?,
    val condition: DataCondition,
    val origin: Place = Place(Place.Kind.ORIGIN),
    val journey: Journey?,
    val nextDepartures: NextDepartures?,
    val checkpoints: List<Checkpoint> = emptyList(),
) {
    companion object {
        fun decode(text: String): TransitScenario {
            @Suppress("UNCHECKED_CAST")
            val o = Json.parse(text) as? Map<String, Any> ?: throw JsonException("root is not an object")
            return ScenarioDecoder.scenario(o)
        }
    }
}

@Suppress("UNCHECKED_CAST")
internal object ScenarioDecoder {
    fun date(s: String?): Instant? = s?.let { ServiceTime.parseIso(it) ?: throw JsonException("Invalid ISO 8601 date: $it") }
    private fun reqDate(o: Map<String, Any>, k: String) = date(o.req(k))!!

    fun place(o: Map<String, Any>) = Place(Place.Kind.of(o.req("kind")), o.str("name"))

    fun leg(o: Map<String, Any>) = Leg(
        mode = LegMode.of(o.req("mode")),
        line = o.str("line"),
        direction = o.str("direction"),
        from = place(o.obj("from") ?: throw JsonException("leg.from")),
        to = place(o.obj("to") ?: throw JsonException("leg.to")),
        departure = reqDate(o, "departure"),
        arrival = reqDate(o, "arrival"),
        stops = o.int("stops"),
        distanceMeters = o.int("distanceMeters"),
        walkMinutes = o.int("walkMinutes"),
        waitMinutes = o.int("waitMinutes"),
    )

    fun journey(o: Map<String, Any>) = Journey(
        departure = reqDate(o, "departure"),
        arrival = reqDate(o, "arrival"),
        isLastOfService = o.bool("isLastOfService") ?: throw JsonException("journey.isLastOfService"),
        realtime = o.bool("realtime") ?: false,
        legs = (o.list("legs") ?: throw JsonException("journey.legs")).map { leg(it as Map<String, Any>) },
    )

    fun next(o: Map<String, Any>) = NextDepartures(
        line = o.req("line"),
        mode = LegMode.of(o.req("mode")),
        stop = o.req("stop"),
        direction = o.req("direction"),
        walkMinutes = o.int("walkMinutes") ?: throw JsonException("walkMinutes"),
        track = o.list("track")?.map { it as String },
        trackStopIndex = o.int("trackStopIndex"),
        times = (o.list("times") ?: emptyList()).map { date(it as String)!! },
    )

    fun checkpoint(o: Map<String, Any>): Checkpoint {
        val n = o.obj("next")
        return Checkpoint(
            label = o.str("label"),
            now = date(o.str("now")),
            fetchedAt = date(o.str("fetchedAt")),
            mochi = MochiState.of(o.req("mochi")),
            remainingMinutes = o.int("remainingMinutes"),
            recommendedDeparture = o.str("recommendedDeparture"),
            recommendedNextDay = o.bool("recommendedNextDay") ?: false,
            stale = o.bool("stale"),
            nextInMinutes = n?.int("inMinutes"),
            nextCatch = n?.str("catch")?.let(CatchStatus::of),
        )
    }

    fun scenario(o: Map<String, Any>) = TransitScenario(
        schemaVersion = o.int("schemaVersion") ?: throw JsonException("schemaVersion"),
        id = o.req("id"),
        description = o.str("description"),
        source = DataSource.of(o.req("source")),
        timeZone = o.req("timeZone"),
        fetchedAt = date(o.str("fetchedAt")),
        now = date(o.str("now")),
        condition = DataCondition.of(o.req("condition")),
        origin = o.obj("origin")?.let(::place) ?: Place(Place.Kind.ORIGIN),
        journey = o.obj("journey")?.let(::journey),
        nextDepartures = o.obj("nextDepartures")?.let(::next),
        checkpoints = (o.list("checkpoints") ?: emptyList()).map { checkpoint(it as Map<String, Any>) },
    )
}
