package io.github.jesuisj.metropocket.core

import java.time.Instant

/** Mochi states (docs/DESIGN.md). Derived from data only, never set by hand. */
enum class MochiState(val raw: String, /** 2-frame animation period in seconds. */ val framePeriod: Double) {
    IDLE("IDLE", 1.6),
    READY("READY", 0.9),
    RUN("RUN", 0.36),
    DEADLINE_PASSED("DEADLINE_PASSED", 0.8),
    MISSED("MISSED", 1.3),
    UNKNOWN("UNKNOWN", 0.9);

    companion object {
        fun of(s: String) = entries.firstOrNull { it.raw == s } ?: throw JsonException("bad mochi $s")
    }
}

/** "Can I catch the next train?" badge. Separate from the recommended-departure margin. */
enum class CatchStatus(val raw: String) {
    CATCHABLE("catchable"), TIGHT("tight"), TOO_LATE("tooLate");

    companion object {
        fun of(s: String) = entries.firstOrNull { it.raw == s } ?: throw JsonException("bad catch $s")
    }
}

/** Port of Swift `Rules` (same constants, same boundaries; checked against shared/design-tokens/tokens.json). */
object Rules {
    /** Safety margin for the recommended departure (home countdown). */
    const val RECOMMENDED_MARGIN_MINUTES = 5
    /** Separate margin used only for the next-departure badge. */
    const val CATCH_MARGIN_MINUTES = 2
    /** Data older than this is flagged as stale. */
    const val STALE_AFTER_MINUTES = 10
    const val IDLE_ABOVE_MINUTES = 30
    const val RUN_BELOW_MINUTES = 10

    /** Recommended departure = route start − 5 min. The first walk is already inside the route start. */
    fun recommendedDeparture(j: Journey): Instant = j.departure.minusSeconds(RECOMMENDED_MARGIN_MINUTES * 60L)

    fun mochiState(remainingMinutes: Int, routeHasLeft: Boolean): MochiState = when {
        routeHasLeft -> MochiState.MISSED
        remainingMinutes < 0 -> MochiState.DEADLINE_PASSED
        remainingMinutes < RUN_BELOW_MINUTES -> MochiState.RUN
        remainingMinutes <= IDLE_ABOVE_MINUTES -> MochiState.READY
        else -> MochiState.IDLE
    }

    /** spare = minutes until the train − walk. ≥ 2 catchable, 0…1 tight, < 0 too late. */
    fun catchStatus(inMinutes: Int, walkMinutes: Int): CatchStatus {
        val spare = inMinutes - walkMinutes
        return when {
            spare < 0 -> CatchStatus.TOO_LATE
            spare < CATCH_MARGIN_MINUTES -> CatchStatus.TIGHT
            else -> CatchStatus.CATCHABLE
        }
    }

    sealed interface JourneyIssue {
        data object Empty : JourneyIssue
        data class LegEndsBeforeStart(val index: Int) : JourneyIssue
        /** Next leg leaves before this one arrives (impossible transfer). */
        data class Gap(val afterLeg: Int) : JourneyIssue
        /** journey.departure/arrival differ from first/last leg. */
        data object BoundsMismatch : JourneyIssue
    }

    /** Checks that every leg and every transfer is actually possible. */
    fun validate(j: Journey): JourneyIssue? {
        val first = j.legs.firstOrNull() ?: return JourneyIssue.Empty
        val last = j.legs.last()
        j.legs.forEachIndexed { i, leg -> if (leg.arrival < leg.departure) return JourneyIssue.LegEndsBeforeStart(i) }
        for (i in 0 until j.legs.size - 1) {
            if (j.legs[i].arrival > j.legs[i + 1].departure) return JourneyIssue.Gap(i)
        }
        if (first.departure != j.departure || last.arrival != j.arrival) return JourneyIssue.BoundsMismatch
        return null
    }
}
