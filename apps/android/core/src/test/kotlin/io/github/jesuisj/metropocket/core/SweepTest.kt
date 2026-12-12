package io.github.jesuisj.metropocket.core

import java.io.File
import java.time.ZoneOffset
import java.time.format.DateTimeFormatter
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test

/**
 * TASK 011-B: dense sweep (every fixture, every minute from −60 to +90 around its "now") compared line by line
 * with shared/expected/sweep.txt, produced by the independent Python reference (scripts/reference-sweep.py).
 * The same file is checked by the Swift, C and C# cores.
 */
class SweepTest {
    private val utc = DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm'Z'").withZone(ZoneOffset.UTC)

    private fun text(): String {
        val b = StringBuilder()
        for (name in MockTransitDataProvider.fixtureNames) {
            val s = Repo.fixture(name)
            val now = s.now ?: continue
            for (m in -60..90) {
                val t = now.plusSeconds(m * 60L)
                val st = HomeStatusEngine.compute(s, t, t)
                fun tag(d: java.time.Instant) = ServiceTime.hm(d) + if (st.isNextDay(d)) "+1" else ""
                val up = st.upcoming.firstOrNull()
                val next = up?.let { "${ServiceTime.hm(it.time)}/${it.inMinutes}/${it.catchStatus.raw}/${if (it.isLastBoarding) "last" else ""}" } ?: "-"
                b.append(listOf(
                    name, utc.format(t), ServiceTime.hm(t), st.mochi.raw, st.reason?.raw ?: "-",
                    st.remainingMinutes?.toString() ?: "-", st.recommendedDeparture?.let(::tag) ?: "-",
                    st.routeStart?.let(ServiceTime::hm) ?: "-", st.arrival?.let(::tag) ?: "-", next,
                    if (st.showsPlusOneLegend) "legend" else "", ServiceTime.serviceDay(t).toString(),
                ).joinToString("|")).append('\n')
            }
        }
        return b.toString()
    }

    @Test fun sweepMatchesIndependentReference() {
        val mine = text()
        System.getenv("MP_SWEEP_OUT")?.let { File(it).writeText(mine, Charsets.UTF_8) }
        val a = mine.split("\n")
        val e = Repo.text("shared/expected/sweep.txt").split("\n")
        val diffs = a.zip(e).withIndex().filter { (_, p) -> p.first != p.second }
        if (diffs.isNotEmpty()) {
            fail("${diffs.size} lines differ from shared/expected/sweep.txt:\n" +
                diffs.take(10).joinToString("\n") { (i, p) -> "line ${i + 1}\n  kotlin:    ${p.first}\n  reference: ${p.second}" })
        }
        assertEquals("line count", e.size, a.size)
        assertTrue(a.size > 1300)
    }
}
