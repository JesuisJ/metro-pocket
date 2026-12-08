package io.github.jesuisj.metropocket.android

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import io.github.jesuisj.metropocket.core.Countdown
import io.github.jesuisj.metropocket.core.HomeStatus
import io.github.jesuisj.metropocket.core.Journey
import io.github.jesuisj.metropocket.core.L10n
import io.github.jesuisj.metropocket.core.MochiSprite
import io.github.jesuisj.metropocket.core.MochiState
import io.github.jesuisj.metropocket.core.Rules
import kotlin.math.floor
import kotlin.math.roundToInt

/** Mochi with its 2-frame animation (period from the shared tokens). Static first frame when animations are off. */
@Composable
fun MochiView(state: MochiState, label: String, modifier: Modifier = Modifier, animated: Boolean = true) {
    val enabled = animated && !reduceMotion()
    val step = rememberStep((state.framePeriod * 500).toLong(), enabled)
    val frame = if (enabled) step % 2 else 0
    PixelCanvas(
        MochiSprite.frames(state)[frame], MochiSprite.VB_MIN_X, MochiSprite.VB_MIN_Y, MochiSprite.VB_WIDTH, MochiSprite.VB_HEIGHT,
        // Prototype: on the LCD the body is lcd-hi with lcd-2 shading, outline pixel primary.
        mapOf(MochiSprite.Ink.OUTLINE to Palette.pixelPrimary, MochiSprite.Ink.SHADE to Palette.lcdSecondary,
            MochiSprite.Ink.FILL to Palette.lcdHighlight),
        modifier.aspectRatio(MochiSprite.VB_WIDTH.toFloat() / MochiSprite.VB_HEIGHT)
            .semantics { contentDescription = label }.testTag("mochi-${state.raw}"),
    )
}

/** Speech bubble with a pixel border and a tail on the left (row layout of the phone LCD). */
@Composable
fun Bubble(text: String) {
    val fonts = rememberFonts()
    Box(Modifier.padding(start = 8.dp)) {
        Canvas(Modifier.size(8.dp, 12.dp).align(Alignment.CenterStart).offset(x = (-8).dp, y = (-3).dp)) {
            drawPath(triangle(size.width, size.height, left = true), Palette.pixelPrimary)
        }
        Txt(text, pixelStyle(fonts, 16),
            Modifier.roundedBox(Palette.lcdHighlight, 8.dp, Palette.pixelPrimary).padding(horizontal = 8.dp, vertical = 4.dp)
                .semantics { liveRegion = LiveRegionMode.Polite }.testTag("mochi-bubble"))
    }
}

/** Cream device → dark bezel → green LCD with Mochi, bubble, countdown and "Leave by" (phone row style). */
@Composable
fun LCDDevice(status: HomeStatus, l: L10n, animated: Boolean) {
    val fonts = rememberFonts()
    val cd = Countdown.of(status, l)
    Column(
        Modifier.fillMaxWidth().roundedBox(Palette.shell, Radius.device, Palette.shellDark).padding(8.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Box(Modifier.fillMaxWidth().roundedBox(Palette.shellInk, Radius.bezel).padding(8.dp)) {
            Box(Modifier.fillMaxWidth().roundedBox(Palette.lcd, Radius.lcd).padding(start = 10.dp, end = 10.dp, top = 24.dp, bottom = 10.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    MochiView(status.mochi, "Mochi : ${l.bubble(status.mochi)}", Modifier.width(112.dp), animated)
                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Bubble(l.bubble(status.mochi))
                        Txt(cd.label, body(13, FontWeight.SemiBold), Modifier.padding(top = 2.dp).testTag("countdown-label"))
                        Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(6.dp),
                            modifier = Modifier.semantics(mergeDescendants = true) {}.testTag("countdown")) {
                            Txt(cd.big, digitStyle(fonts, 40), maxLines = 1)
                            if (cd.unit.isNotEmpty()) Txt(cd.unit, body(16, FontWeight.Bold))
                        }
                        LeaveBy(status, l)
                    }
                }
                Txt(l.t("demo"), body(10, FontWeight.Bold, Palette.lcd).copy(letterSpacing = 1.sp),
                    Modifier.align(Alignment.TopEnd).offset(x = 2.dp, y = (-19).dp)
                        .roundedBox(Palette.pixelPrimary, 3.dp).padding(horizontal = 5.dp, vertical = 3.dp)
                        .semantics { contentDescription = l.t("demoData") }.testTag("lcd-demo"))
            }
        }
        Countdown.detail(status, l)?.let { AlertNote(it, Modifier.padding(horizontal = 2.dp)) }
        if (status.isStale) status.dataAgeMinutes?.let {
            AlertNote(l.t("stale", mapOf("n" to "$it")), Modifier.padding(horizontal = 2.dp).testTag("stale-note"))
        }
    }
}

@Composable
private fun LeaveBy(status: HomeStatus, l: L10n) {
    val rec = status.recommendedDeparture
    if (rec != null && status.mochi != MochiState.MISSED) {
        val s = buildAnnotatedString {
            pushStyle(body(14).toSpanStyle()); append(l.t("leaveBy") + " "); pop()
            append(timeText(rec, status.now, 16))
            pushStyle(body(12).toSpanStyle()); append(" · " + l.t("margin")); pop()
        }
        Txt(s, body(14), Modifier.testTag("leave-by"))
    } else {
        Txt(" ", body(14))
    }
}

@Composable
private fun StatCell(label: String, value: androidx.compose.ui.text.AnnotatedString, struck: Boolean, modifier: Modifier) {
    Column(modifier.semantics(mergeDescendants = true) {}) {
        Txt(label, body(12, color = Palette.pixelSecondary))
        Txt(value, body(20, FontWeight.Bold).copy(textDecoration = if (struck) strike else null,
            color = Palette.pixelPrimary.copy(alpha = if (struck) 0.75f else 1f)))
    }
}

@Composable
fun StatRow(cells: List<Pair<String, androidx.compose.ui.text.AnnotatedString>>, struck: Boolean) {
    Row(Modifier.fillMaxWidth().padding(bottom = 10.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        cells.forEach { (label, value) -> StatCell(label, value, struck, Modifier.weight(1f)) }
    }
}

@Composable
private fun LineChips(j: Journey, struck: Boolean) {
    Row(Modifier.padding(bottom = 8.dp), horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
        j.transitLegs.forEachIndexed { i, leg ->
            if (i > 0) Txt("›", body(14), Modifier.semantics { hideFromAccessibility() })
            LineChip(leg.line ?: leg.mode.json)
        }
    }
}

/** "Dernier trajet / Last ride home": route start, last boarding, arrival (+1 legend). */
@Composable
fun LastRideCard(status: HomeStatus, l: L10n, origin: String, onSeeRoute: () -> Unit) {
    val gone = status.mochi == MochiState.MISSED
    Card(Modifier.testTag("card-last-ride")) {
        CardTitle(l.t("lastRide"))
        OriginDestRow(origin, l.t("home"))
        val j = status.journey
        if (j != null) {
            LineChips(j, gone)
            val cells = buildList {
                add(l.t("routeStart") to timeText(j.departure, status.now, 20))
                j.lastBoarding?.let { add(l.t("lastBoard", mapOf("l" to (it.line ?: ""))) to timeText(it.departure, status.now, 20)) }
                add(l.t("arrival") to timeText(j.arrival, status.now, 20))
            }
            StatRow(cells, gone)
            if (status.showsPlusOneLegend) SmallNote(l.t("plusOne"), modifier = Modifier.padding(bottom = 8.dp))
        } else {
            SmallNote(l.t("noData"), 14, Modifier.padding(bottom = 10.dp))
        }
        PrimaryButton(l.t("seeRoute"), "see-route", onClick = onSeeRoute)
    }
}

/** "Prochain passage / Next departure" with the separate 2-min catch margin and the SIMULATED track. */
@Composable
fun NextDepartureCard(status: HomeStatus, l: L10n, animated: Boolean) {
    Card(Modifier.testTag("card-next")) {
        CardTitle(l.t("nextTitle"))
        val d = status.nextDepartures
        if (d != null) {
            Row(Modifier.padding(bottom = 8.dp), horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                LineChip(d.line)
                Txt(d.stop, body(16, FontWeight.SemiBold), Modifier.weight(1f, fill = false))
                Txt("→", body(16, FontWeight.SemiBold, Palette.pixelSecondary), Modifier.semantics { hideFromAccessibility() })
                Txt(d.direction, body(16, FontWeight.SemiBold), Modifier.weight(1f, fill = false))
            }
        }
        val n = status.upcoming.firstOrNull()
        when {
            !status.isKnown -> SmallNote(l.t("noData"), 14)
            n != null && d != null -> {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                    Txt(l.t("inMin", mapOf("n" to "${n.inMinutes}")), body(24, FontWeight.ExtraBold), Modifier.testTag("next-in"))
                    CatchBadge(n.catchStatus, l)
                }
                Row(Modifier.padding(vertical = 6.dp), horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                    PixelIcon("walk", 20.dp)
                    Txt(l.t("walkTo", mapOf("n" to "${d.walkMinutes}")), body(14))
                }
                if (d.track != null && d.trackStopIndex != null) TrackView(d.track!!, d.trackStopIndex!!, n.inMinutes, l, animated)
                status.upcoming.getOrNull(1)?.let { n2 ->
                    val s = buildAnnotatedString {
                        append(l.t("then") + " ")
                        append(timeText(n2.time, status.now, 14, FontWeight.Normal))
                        append(" (" + l.t("inMin", mapOf("n" to "${n2.inMinutes}")) + ")")
                    }
                    Txt(s, body(14, color = Palette.pixelSecondary), Modifier.padding(top = 6.dp))
                }
                SmallNote(l.t("catchRule", mapOf("m" to "${Rules.CATCH_MARGIN_MINUTES}")), modifier = Modifier.padding(top = 4.dp))
            }
            else -> {
                SmallNote(l.t("serviceEnded"), 14)
                if (d?.track != null && d.trackStopIndex != null) TrackView(d.track!!, d.trackStopIndex!!, null, l, false)
            }
        }
    }
}

/** Pixel track. The train position is SIMULATED (Mock only) and always labelled as such. */
@Composable
fun TrackView(stops: List<String>, stopIndex: Int, inMinutes: Int?, l: L10n, animated: Boolean) {
    fun pos(i: Double) = 0.10 + i * 0.266 * (3.0 / maxOf(1, stops.size - 1))
    val enabled = animated && !reduceMotion() && inMinutes != null
    // 2 min between stops (mock assumption), 24 steps over 6 s like the prototype.
    val step = rememberStep(250, enabled)
    Column(Modifier.padding(top = 8.dp)) {
        BoxWithConstraints(
            Modifier.fillMaxWidth().height(54.dp).clip(RoundedCornerShape(10.dp)).background(Palette.lcd)
                .semantics(mergeDescendants = true) { contentDescription = l.t("simPos") }.testTag("track"),
        ) {
            val w = constraints.maxWidth.toFloat()
            Canvas(Modifier.fillMaxWidth().height(54.dp)) {
                val y = 23.5.dp.toPx()
                drawLine(Palette.pixelPrimary, Offset(size.width * 0.06f, y), Offset(size.width * 0.94f, y), 3.dp.toPx(),
                    pathEffect = PathEffect.dashPathEffect(floatArrayOf(3.dp.toPx(), 3.dp.toPx())))
                stops.indices.forEach { i ->
                    val cx = (size.width * pos(i.toDouble())).toFloat()
                    val s = 12.dp.toPx(); val top = 30.dp.toPx() - 12.dp.toPx()
                    val tl = Offset(cx - s / 2, top)
                    if (i == stopIndex) drawRect(Palette.pixelPrimary, tl, Size(s, s))
                    else {
                        drawRect(Palette.lcd, tl, Size(s, s))
                        val b = 3.dp.toPx()
                        drawRect(Palette.pixelPrimary, Offset(tl.x + b / 2, tl.y + b / 2), Size(s - b, s - b), style = Stroke(b))
                    }
                }
            }
            // Stop names centred under each square.
            Layout(content = {
                stops.forEachIndexed { i, name ->
                    Txt(name, body(10, if (i == stopIndex) FontWeight.Bold else FontWeight.Normal).copy(textAlign = TextAlign.Center), maxLines = 1)
                }
            }) { measurables, c ->
                val ps = measurables.map { it.measure(c.copy(minWidth = 0)) }
                layout(c.maxWidth, c.maxHeight) {
                    ps.forEachIndexed { i, p -> p.place((w * pos(i.toDouble())).roundToInt() - p.width / 2, 33.dp.roundToPx()) }
                }
            }
            if (inMinutes != null) {
                val from = maxOf(0.0, stopIndex - inMinutes / 2.0)
                val to = stopIndex.toDouble()
                val phase = if (enabled) (step % 24) / 24.0 else 1.0
                val x = w * pos(from + (to - from) * floor(phase * 24) / 24)
                Box(Modifier.offset { androidx.compose.ui.unit.IntOffset(x.roundToInt() - 9.dp.roundToPx(), 3.dp.roundToPx()) }
                    .background(Palette.lcd).testTag("train")) { PixelIcon("metro", 18.dp) }
            }
        }
        SmallNote(l.t("simPos"), modifier = Modifier.padding(top = 4.dp))
    }
}
