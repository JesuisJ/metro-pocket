package io.github.jesuisj.metropocket.core

import java.time.Instant

/** One row of the route timeline: a node (place + time) or a leg (walk / ride / transfer). Port of Swift `TimelineRow`. */
data class TimelineRow(
    val kind: Kind,
    val time: Instant? = null,
    val icon: String,
    val title: String,
    val subtitle: String? = null,
    /** Chip shown before the title (ride) or after the subtitle (boarding node). */
    val line: String? = null,
    val chipInSubtitle: Boolean = false,
) {
    enum class Kind { NODE, WALK, RIDE, TRANSFER, END }

    val isLeg get() = kind == Kind.WALK || kind == Kind.RIDE || kind == Kind.TRANSFER

    companion object {
        /** origin → walk → station (board) → ride → station (get off) → … → home. */
        fun build(j: Journey, l: L10n, origin: String): List<TimelineRow> {
            val rows = ArrayList<TimelineRow>()
            val first = j.legs.first()
            rows.add(TimelineRow(Kind.NODE, first.departure, "pin", origin))
            fun minutes(n: Int) = "$n ${l.t("min")}"
            for (leg in j.legs) {
                when (leg.mode) {
                    LegMode.WALK -> rows.add(
                        TimelineRow(Kind.WALK, null, "walk", "${l.t("walk")} · ${minutes(leg.durationMinutes)}",
                            leg.distanceMeters?.let { "$it m" }),
                    )
                    LegMode.TRANSFER -> rows.add(
                        TimelineRow(Kind.TRANSFER, null, "transfer", "${l.t("transfer")} · ${minutes(leg.durationMinutes)}",
                            "${l.t("walk")} ${minutes(leg.walkMinutes ?: 0)} + ${l.t("wait")} ${minutes(leg.waitMinutes ?: 0)}"),
                    )
                    else -> {
                        val stops = leg.stops?.let { "$it ${if (it == 1) l.t("stop1") else l.t("stops")} · " } ?: ""
                        rows.add(TimelineRow(Kind.NODE, leg.departure, "station", leg.from.name ?: "", l.t("board"), leg.line, true))
                        rows.add(
                            TimelineRow(Kind.RIDE, null, if (leg.mode == LegMode.RER) "rer" else "metro",
                                "${l.t("dir")} ${leg.direction ?: ""}", stops + minutes(leg.durationMinutes), leg.line),
                        )
                        rows.add(TimelineRow(Kind.NODE, leg.arrival, "station", leg.to.name ?: "", l.t("alight")))
                    }
                }
            }
            val homeTown = j.legs.lastOrNull()?.to?.name?.let { " · $it" } ?: ""
            rows.add(TimelineRow(Kind.END, j.arrival, "home", l.t("arrivalHome"), l.t("home") + homeTown))
            return rows
        }
    }
}
