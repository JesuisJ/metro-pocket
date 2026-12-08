package io.github.jesuisj.metropocket.android

import android.provider.Settings
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.ui.draw.clip
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.animation.core.withInfiniteAnimationFrameMillis
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.BaselineShift
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import io.github.jesuisj.metropocket.core.AnimationClock
import io.github.jesuisj.metropocket.core.CatchStatus
import io.github.jesuisj.metropocket.core.L10n
import io.github.jesuisj.metropocket.core.MochiSprite
import io.github.jesuisj.metropocket.core.PixelIcons
import io.github.jesuisj.metropocket.core.ServiceTime
import kotlinx.coroutines.delay
import java.time.Instant
import kotlin.math.floor

/** System "Remove animations" (animator scale 0) → static first frame, like iOS "Reduce motion". */
@Composable
fun reduceMotion(): Boolean {
    val ctx = LocalContext.current
    return remember(ctx) {
        Settings.Global.getFloat(ctx.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
    }
}

/**
 * Wall-clock driven step counter: step = floor(now / stepMs). Uses an infinite-animation frame first,
 * so UI tests (which cancel infinite animations) always see a still image.
 */
@Composable
fun rememberStep(stepMs: Long, enabled: Boolean): Int {
    var step by remember { mutableIntStateOf(0) }
    LaunchedEffect(stepMs, enabled) {
        if (!enabled) { step = 0; return@LaunchedEffect }
        while (true) {
            withInfiniteAnimationFrameMillis { }
            val now = System.currentTimeMillis()
            step = AnimationClock.step(now, stepMs)
            delay(stepMs - now % stepMs)
        }
    }
    return step
}

/** Pixel cells drawn as squares snapped to whole device pixels (crisp edges, no blurry scaling). */
@Composable
fun PixelCanvas(
    cells: List<MochiSprite.Cell>, originX: Int, originY: Int, gridW: Int, gridH: Int,
    colors: Map<MochiSprite.Ink, Color>, modifier: Modifier = Modifier,
) {
    Canvas(modifier) {
        val raw = minOf(size.width / gridW, size.height / gridH)
        val cell = maxOf(1f, floor(raw))
        val ox = floor((size.width - cell * gridW) / 2)
        val oy = floor((size.height - cell * gridH) / 2)
        for (ink in listOf(MochiSprite.Ink.FILL, MochiSprite.Ink.SHADE, MochiSprite.Ink.OUTLINE)) {
            val col = colors[ink] ?: continue
            for (c in cells) if (c.ink == ink) {
                drawRect(col, Offset(ox + (c.x - originX) * cell, oy + (c.y - originY) * cell), Size(cell, cell))
            }
        }
    }
}

/** 7×7 pixel icon. Decorative: hidden from TalkBack (the text next to it carries the meaning). */
@Composable
fun PixelIcon(name: String, size: Dp = 20.dp, color: Color = Palette.pixelPrimary, modifier: Modifier = Modifier) {
    val cells = remember(name) { PixelIcons.cells(name) }
    PixelCanvas(cells, 0, 0, 7, 7, mapOf(MochiSprite.Ink.OUTLINE to color),
        modifier.size(size).semantics { hideFromAccessibility() })
}

@Composable
fun Txt(text: String, style: TextStyle, modifier: Modifier = Modifier, maxLines: Int = Int.MAX_VALUE) =
    BasicText(text, modifier, style, maxLines = maxLines)

@Composable
fun Txt(text: AnnotatedString, style: TextStyle, modifier: Modifier = Modifier) = BasicText(text, modifier, style)

/** "HH:mm" with a superscript "+1" when the time is on the next day relative to `now`. */
fun timeText(t: Instant, now: Instant?, size: Int, weight: FontWeight = FontWeight.Bold): AnnotatedString =
    buildAnnotatedString {
        withStyle(SpanStyle(fontSize = size.sp, fontWeight = weight)) { append(ServiceTime.hm(t)) }
        if (ServiceTime.isNextDay(t, now)) {
            withStyle(SpanStyle(fontSize = maxOf(9f, (size * 0.55f)).sp, fontWeight = FontWeight.Bold,
                baselineShift = BaselineShift(0.6f))) { append("+1") }
        }
    }

fun Modifier.roundedBox(bg: Color, radius: Dp, stroke: Color? = null, strokeWidth: Dp = 2.dp): Modifier {
    val shape = RoundedCornerShape(radius)
    val m = this.background(bg, shape)
    return if (stroke != null) m.border(strokeWidth, stroke, shape) else m
}

/** Dashed rounded outline (unavailable button, catch "Tight", walking legs). */
fun Modifier.dashedBorder(color: Color, radius: Dp, width: Dp = 2.dp, on: Float = 5f, off: Float = 4f) = drawBehind {
    val w = width.toPx()
    drawRoundRect(color, Offset(w / 2, w / 2), Size(size.width - w, size.height - w), CornerRadius(radius.toPx()),
        style = Stroke(w, pathEffect = PathEffect.dashPathEffect(floatArrayOf(on * density, off * density))))
}

@Composable
fun Card(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    Column(
        modifier.fillMaxWidth().roundedBox(Palette.paper, Radius.card, Palette.shellDark).padding(12.dp),
        content = content,
    )
}

@Composable
fun CardTitle(text: String) {
    val fonts = rememberFonts()
    Txt(text, pixelStyle(fonts, 17), Modifier.padding(bottom = 6.dp).semantics { heading() })
}

@Composable
fun SmallNote(text: String, size: Int = 12, modifier: Modifier = Modifier) =
    Txt(text, body(size, color = Palette.pixelSecondary), modifier)

/** DEMO chip. Always visible for Mock data. */
@Composable
fun DemoChip(l: L10n, size: Int = 12) {
    Txt(l.t("demo"), body(size, FontWeight.Bold, Palette.lcd).copy(letterSpacing = 1.sp),
        Modifier.roundedBox(Palette.pixelPrimary, 50.dp).padding(horizontal = 8.dp, vertical = 5.dp)
            .semantics { contentDescription = l.t("demoData") }.testTag("demo-badge"))
}

/** Line chip: M6 dark on LCD green, RER on pixel secondary with paper text. */
@Composable
fun LineChip(line: String, size: Int = 13) {
    val rer = line.uppercase().startsWith("RER")
    Txt(line, body(size, FontWeight.Bold, if (rer) Palette.paper else Palette.lcd), maxLines = 1,
        modifier = Modifier.roundedBox(if (rer) Palette.pixelSecondary else Palette.pixelPrimary, 6.dp)
            .padding(horizontal = 7.dp, vertical = 4.dp))
}

/** Catch badge: shape + text, never colour alone. */
@Composable
fun CatchBadge(status: CatchStatus, l: L10n) {
    val bg = when (status) {
        CatchStatus.CATCHABLE -> Palette.lcd
        CatchStatus.TIGHT -> Palette.lcdHighlight
        CatchStatus.TOO_LATE -> Palette.paper
    }
    val fg = if (status == CatchStatus.TOO_LATE) Palette.alert else Palette.pixelPrimary
    val shape = RoundedCornerShape(50)
    val outline = if (status == CatchStatus.TIGHT) Modifier.dashedBorder(fg, 50.dp, on = 4f, off = 3f)
    else Modifier.border(2.dp, fg, shape)
    Txt(l.catchLabel(status), body(12, FontWeight.Bold, fg), maxLines = 1,
        modifier = Modifier.background(bg, shape).then(outline).padding(horizontal = 8.dp, vertical = 3.dp).testTag("catch-badge"))
}

/** Note under the LCD (alert left border, paper background). */
@Composable
fun AlertNote(text: String, modifier: Modifier = Modifier) {
    Row(modifier.fillMaxWidth().height(IntrinsicSize.Min).clip(RoundedCornerShape(6.dp)).background(Palette.paper)) {
        Box(Modifier.width(4.dp).fillMaxHeight().background(Palette.alert))
        Txt(text, body(14), Modifier.padding(start = 10.dp, end = 10.dp, top = 6.dp, bottom = 6.dp).testTag("alert-note"))
    }
}

@Composable
fun PrimaryButton(text: String, tag: String, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Box(
        modifier.fillMaxWidth().heightIn(min = MinTouch).roundedBox(Palette.pixelPrimary, Radius.button)
            .clickable(role = Role.Button, onClick = onClick).padding(horizontal = 14.dp).testTag(tag),
        contentAlignment = Alignment.Center,
    ) { Txt(text, body(15, FontWeight.Bold, Palette.lcd)) }
}

@Composable
fun GhostButton(text: String, tag: String, onClick: () -> Unit) {
    Box(
        Modifier.heightIn(min = MinTouch).roundedBox(Color.Transparent, Radius.button, Palette.pixelPrimary)
            .clickable(role = Role.Button, onClick = onClick).padding(horizontal = 14.dp).testTag(tag),
        contentAlignment = Alignment.Center,
    ) { Txt(text, body(15, FontWeight.Bold)) }
}

/** Square icon button (gear) with a 48 dp touch target. */
@Composable
fun IconButton(icon: String, label: String, tag: String, onClick: () -> Unit) {
    Box(
        Modifier.size(MinTouch).roundedBox(Palette.paper, 12.dp, Palette.shellDark)
            .clickable(role = Role.Button, onClickLabel = label, onClick = onClick)
            .semantics { contentDescription = label }.testTag(tag),
        contentAlignment = Alignment.Center,
    ) { PixelIcon(icon, 20.dp) }
}

/** Origin → Home row. */
@Composable
fun OriginDestRow(origin: String, dest: String) {
    Row(Modifier.padding(bottom = 8.dp), horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
        PixelIcon("pin", 18.dp)
        Txt(origin, body(16, FontWeight.SemiBold), Modifier.weight(1f, fill = false))
        Txt("→", body(16, FontWeight.SemiBold, Palette.pixelSecondary), Modifier.semantics { hideFromAccessibility() })
        Txt(dest, body(16, FontWeight.SemiBold))
    }
}

val strike = TextDecoration.LineThrough

/** Triangle for the speech-bubble tail. */
fun triangle(w: Float, h: Float, left: Boolean): Path = Path().apply {
    if (left) { moveTo(w, 0f); lineTo(0f, h / 2); lineTo(w, h) } else { moveTo(0f, h); lineTo(w / 2, 0f); lineTo(w, h) }
    close()
}
