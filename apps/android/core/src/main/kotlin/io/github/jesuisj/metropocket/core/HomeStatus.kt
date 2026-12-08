package io.github.jesuisj.metropocket.core

import java.time.Instant

/** Why no time can be asserted (Mochi UNKNOWN), or why MISSED could not be confirmed. */
enum class UnknownReason(val raw: String) {
    NO_DATA("noData"), API_ERROR("apiError"), NO_ROUTE("noRoute"),
    LOCATION_DENIED("locationDenied"), TRANSFER_INVALID("transferInvalid"), NOT_LAST("notLast"),
}

data class UpcomingDeparture(
    val time: Instant,
    val inMinutes: Int,
    val catchStatus: CatchStatus,
    /** This departure is the boarding of the last route home. */
    val isLastBoarding: Boolean,
)

/**
 * Everything the Home / Route screens show, computed from ONE scenario and ONE `now`,
 * so the countdown, the Mochi state and the badges can never disagree.
 */
data class HomeStatus(
    val now: Instant?,
    val source: DataSource,
    val fetchedAt: Instant?,
    val mochi: MochiState = MochiState.UNKNOWN,
    val reason: UnknownReason? = null,
    /** null whenever the route cannot be trusted (UNKNOWN): the UI then shows no time at all. */
    val journey: Journey? = null,
    val recommendedDeparture: Instant? = null,
    /** Whole minutes until the recommended departure (negative once passed). null for MISSED / UNKNOWN. */
    val remainingMinutes: Int? = null,
    val nextDepartures: NextDepartures? = null,
    val upcoming: List<UpcomingDeparture> = emptyList(),
    val isStale: Boolean = false,
    val dataAgeMinutes: Int? = null,
) {
    val isKnown get() = mochi != MochiState.UNKNOWN
    val showsCountdown get() = remainingMinutes != null
    val routeStart get() = journey?.departure
    val lastBoarding get() = journey?.lastBoarding?.departure
    val arrival get() = journey?.arrival

    fun isNextDay(t: Instant) = ServiceTime.isNextDay(t, now)

    /** Show the "+1 = next day" legend only when at least one shown time carries the tag. */
    val showsPlusOneLegend: Boolean
        get() {
            val j = journey ?: return false
            if (now == null) return false
            return isNextDay(j.departure) || isNextDay(j.arrival)
        }
}

/** Port of Swift `HomeStatusEngine.compute`, line for line. */
object HomeStatusEngine {
    fun compute(scenario: TransitScenario, now: Instant?, fetchedAt: Instant? = null): HomeStatus {
        val fetched = fetchedAt ?: scenario.fetchedAt
        val base = HomeStatus(now = now, source = scenario.source, fetchedAt = fetched)
        if (now == null) return base.copy(reason = UnknownReason.NO_DATA)
        when (scenario.condition) {
            DataCondition.OK -> Unit
            DataCondition.NO_DATA -> return base.copy(reason = UnknownReason.NO_DATA)
            DataCondition.API_ERROR -> return base.copy(reason = UnknownReason.API_ERROR)
            DataCondition.NO_ROUTE -> return base.copy(reason = UnknownReason.NO_ROUTE)
            DataCondition.LOCATION_DENIED -> return base.copy(reason = UnknownReason.LOCATION_DENIED)
        }
        val journey = scenario.journey ?: return base.copy(reason = UnknownReason.NO_ROUTE)
        if (Rules.validate(journey) != null) return base.copy(reason = UnknownReason.TRANSFER_INVALID)

        var st = base
        if (fetched != null) {
            val age = ServiceTime.wholeMinutes(fetched, now)
            st = st.copy(dataAgeMinutes = maxOf(0, age), isStale = age > Rules.STALE_AFTER_MINUTES)
        }

        val routeHasLeft = now > journey.departure
        // We cannot claim "last ride missed" without confirmation: unknown, ask for fresh data.
        if (routeHasLeft && !journey.isLastOfService) return st.copy(reason = UnknownReason.NOT_LAST)
        st = st.copy(journey = journey, nextDepartures = scenario.nextDepartures)
        if (routeHasLeft) return st.copy(mochi = MochiState.MISSED)

        val recommended = Rules.recommendedDeparture(journey)
        val remaining = ServiceTime.wholeMinutes(now, recommended)
        st = st.copy(
            recommendedDeparture = recommended,
            remainingMinutes = remaining,
            mochi = Rules.mochiState(remaining, routeHasLeft = false),
        )
        val deps = scenario.nextDepartures ?: return st
        val lastBoard = journey.lastBoarding?.departure
        val upcoming = deps.times.filter { it > now }.sorted().take(2).map { t ->
            val inMin = ServiceTime.wholeMinutes(now, t)
            UpcomingDeparture(t, inMin, Rules.catchStatus(inMin, deps.walkMinutes), isLastBoarding = t == lastBoard)
        }
        return st.copy(upcoming = upcoming)
    }
}

/**
 * DEMO clock: starts at the scenario's own "now" and runs in real time (or stays paused).
 * Countdown, Mochi and badges are all computed from this single clock.
 */
data class DemoClock(val base: Instant?, val startedAt: Instant, val pausedElapsedMs: Long? = null) {
    val isPaused get() = pausedElapsedMs != null

    fun elapsedMs(real: Instant): Long = pausedElapsedMs ?: maxOf(0L, real.toEpochMilli() - startedAt.toEpochMilli())
    fun now(real: Instant): Instant? = base?.plusMillis(elapsedMs(real))

    fun paused(real: Instant): DemoClock = if (isPaused) this else copy(pausedElapsedMs = elapsedMs(real))
    fun resumed(real: Instant): DemoClock =
        pausedElapsedMs?.let { copy(startedAt = real.minusMillis(it), pausedElapsedMs = null) } ?: this

    companion object {
        fun start(base: Instant?, real: Instant, paused: Boolean) = DemoClock(base, real, if (paused) 0L else null)
    }
}
