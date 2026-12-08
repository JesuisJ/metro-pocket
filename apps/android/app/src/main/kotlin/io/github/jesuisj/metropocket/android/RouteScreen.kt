package io.github.jesuisj.metropocket.android

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import io.github.jesuisj.metropocket.core.HomeStatus
import io.github.jesuisj.metropocket.core.Journey
import io.github.jesuisj.metropocket.core.L10n
import io.github.jesuisj.metropocket.core.MochiState
import io.github.jesuisj.metropocket.core.Rules
import io.github.jesuisj.metropocket.core.TimelineRow
import java.time.Instant

@Composable
fun RouteScreen(status: HomeStatus, l: L10n, origin: String) {
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        val j = status.journey
        if (j != null) {
            RouteSummary(status, j, l, origin)
            Timeline(status, j, l, origin)
        } else {
            Card(Modifier.testTag("route-unknown")) {
                CardTitle(l.t("lastRide"))
                Txt(l.t("routeUnknown"), body(16))
                status.reason?.let { SmallNote(l.reason(it), 14, Modifier.padding(top = 6.dp)) }
            }
        }
    }
}

@Composable
private fun RouteSummary(status: HomeStatus, j: Journey, l: L10n, origin: String) {
    val gone = status.mochi == MochiState.MISSED
    val rec = Rules.recommendedDeparture(j)
    Card(Modifier.testTag("route-summary")) {
        CardTitle(l.t("lastRide"))
        OriginDestRow(origin, l.t("home"))
        StatRow(
            listOf(
                l.t("routeStart") to timeText(j.departure, status.now, 20),
                l.t("arrival") to timeText(j.arrival, status.now, 20),
                l.t("duration") to buildAnnotatedString { append("${j.durationMinutes} ${l.t("min")}") },
            ),
            gone,
        )
        val s = buildAnnotatedString {
            append("${l.transfers(j.transferCount)} · ${l.t("walking")} ${j.walkingMinutes} ${l.t("min")} · ${l.t("leaveBy")} ")
            append(timeText(rec, status.now, 14, FontWeight.Normal))
            append(" (${l.t("margin")})")
        }
        Txt(s, body(14, color = Palette.pixelSecondary), Modifier.testTag("route-totals"))
        if (status.showsPlusOneLegend) SmallNote(l.t("nextDay"), 14, Modifier.padding(top = 6.dp).testTag("next-day-note"))
        if (gone) AlertNote(l.t("routeMissed"), Modifier.padding(top = 8.dp))
    }
}

@Composable
private fun Timeline(status: HomeStatus, j: Journey, l: L10n, origin: String) {
    val rows = TimelineRow.build(j, l, origin)
    val gone = status.mochi == MochiState.MISSED
    Card(Modifier.testTag("route-timeline")) {
        Column(Modifier.alpha(if (gone) 0.85f else 1f)) {
            rows.forEachIndexed { i, row -> TimelineRowView(row, i == 0, status.now, gone) }
        }
        SmallNote(l.t("demoData"), modifier = Modifier.padding(top = 4.dp))
    }
}

@Composable
private fun TimelineRowView(row: TimelineRow, isFirst: Boolean, now: Instant?, struck: Boolean) {
    // "00:12+1" at 16 sp needs ~58 dp; grows with the system font scale.
    val timeWidth = (58 * LocalDensity.current.fontScale).dp
    Row(
        Modifier.fillMaxWidth().height(IntrinsicSize.Min).semantics(mergeDescendants = true) {}.testTag("timeline-row"),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Box(Modifier.width(timeWidth).padding(top = 8.dp)) {
            row.time?.let { Txt(timeText(it, now, 16), body(16).copy(textDecoration = if (struck) strike else null)) }
        }
        // Icon column with the vertical rail: dotted for walking/transfers, solid for rides.
        Box(Modifier.width(30.dp).fillMaxHeight(), contentAlignment = Alignment.TopCenter) {
            Canvas(Modifier.width(30.dp).fillMaxHeight()) {
                val top = if (isFirst) size.height / 2 else 0f
                val bottom = if (row.kind == TimelineRow.Kind.END) size.height / 2 else size.height
                val ride = row.kind == TimelineRow.Kind.RIDE
                drawLine(if (ride) Palette.pixelPrimary else Palette.pixelSecondary, Offset(size.width / 2, top), Offset(size.width / 2, bottom),
                    (if (ride) 4 else 3).dp.toPx(),
                    pathEffect = if (ride) null else PathEffect.dashPathEffect(floatArrayOf(3.dp.toPx(), 3.dp.toPx())))
            }
            val node = !row.isLeg
            Box(Modifier.padding(top = 7.dp).then(
                if (node) Modifier.roundedBox(Palette.lcd, 4.dp, Palette.pixelPrimary) else Modifier.roundedBox(Palette.paper, 0.dp),
            ).padding(3.dp)) { PixelIcon(row.icon, 18.dp) }
        }
        val transfer = row.kind == TimelineRow.Kind.TRANSFER
        Column(
            Modifier.weight(1f).padding(vertical = 5.dp)
                .then(if (transfer) Modifier.roundedBox(Palette.lcdHighlight, 8.dp).padding(8.dp) else Modifier.padding(top = 3.dp)),
            verticalArrangement = Arrangement.spacedBy(2.dp),
        ) {
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                if (row.kind == TimelineRow.Kind.RIDE) row.line?.let { LineChip(it) }
                Txt(row.title, body(if (row.isLeg) 15 else 16, if (row.isLeg) FontWeight.SemiBold else FontWeight.Bold))
            }
            row.subtitle?.let { sub ->
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                    Txt(sub, body(14, color = Palette.pixelSecondary), Modifier.widthIn(max = 260.dp))
                    if (row.chipInSubtitle) row.line?.let { LineChip(it) }
                }
            }
        }
    }
}
