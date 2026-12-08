package io.github.jesuisj.metropocket.core

import java.time.Instant
import java.time.LocalDate
import java.time.OffsetDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter

/**
 * Time helpers (port of Swift `ServiceTime`). All displayed times are Europe/Paris wall-clock times,
 * whatever the device time zone. Durations are computed from absolute instants, so DST never adds
 * or removes an hour.
 */
object ServiceTime {
    const val ZONE_ID = "Europe/Paris"
    val zone: ZoneId = ZoneId.of(ZONE_ID)

    /** A transit "service day" runs until this local hour of the next calendar day. */
    const val SERVICE_DAY_END_HOUR = 4

    private val hmFormat = DateTimeFormatter.ofPattern("HH:mm").withZone(zone)

    // Same acceptance as Swift's ISO8601 internet date-time: seconds and an explicit offset are required.
    private val isoShape = Regex("""^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+-]\d{2}:\d{2})$""")

    /** ISO 8601 with an explicit offset, with or without fractional seconds. null if invalid. */
    fun parseIso(s: String): Instant? {
        if (!isoShape.matches(s)) return null
        return try {
            OffsetDateTime.parse(s).toInstant()
        } catch (_: Exception) {
            null
        }
    }

    /** "HH:mm" in Europe/Paris. */
    fun hm(t: Instant): String = hmFormat.format(t)

    /** Whole minutes between two instants, rounded toward −∞ (30 s late counts as −1 min). */
    fun wholeMinutes(from: Instant, to: Instant): Int =
        Math.floorDiv(to.toEpochMilli() - from.toEpochMilli(), 60_000L).toInt()

    fun localDate(t: Instant): LocalDate = t.atZone(zone).toLocalDate()

    /** `+1` rule: the time is on a later Paris calendar day than "now" (now 23:49, time 00:07). */
    fun isNextDay(t: Instant, now: Instant?): Boolean {
        if (now == null) return false
        return localDate(t).isAfter(localDate(now))
    }

    /** Service day (Paris): times before 04:00 belong to the previous calendar day's service. */
    fun serviceDay(t: Instant): LocalDate {
        val z = t.atZone(zone)
        return if (z.hour < SERVICE_DAY_END_HOUR) z.toLocalDate().minusDays(1) else z.toLocalDate()
    }

    /** UTC offset in hours at that instant in Paris (1 in winter, 2 in summer). */
    fun utcOffsetHours(t: Instant): Int = zone.rules.getOffset(t).totalSeconds / 3600
}
