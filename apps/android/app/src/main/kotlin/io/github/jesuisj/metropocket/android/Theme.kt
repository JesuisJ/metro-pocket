package io.github.jesuisj.metropocket.android

import android.content.res.AssetManager
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import io.github.jesuisj.metropocket.core.DesignTokens

/** Concept D colour tokens (values come from core DesignTokens, checked against shared/design-tokens/tokens.json). */
object Palette {
    private fun c(name: String) = Color(0xFF000000 or DesignTokens.colors.getValue(name))
    val shell = c("shell")
    val shellDark = c("shellDark")
    val shellInk = c("shellInk")
    val lcd = c("lcd")
    val lcdSecondary = c("lcdSecondary")
    val lcdHighlight = c("lcdHighlight")
    val pixelSecondary = c("pixelSecondary")
    val pixelPrimary = c("pixelPrimary")
    val paper = c("paper")
    val alert = c("alert")
    /** Settings text field background (prototype: #FFF). */
    val field = Color.White
}

object Radius {
    val card = DesignTokens.radius.getValue("card").dp
    val device = DesignTokens.radius.getValue("device").dp
    val bezel = DesignTokens.radius.getValue("bezel").dp
    val lcd = DesignTokens.radius.getValue("lcd").dp
    val button = DesignTokens.radius.getValue("button").dp
}

/** Android touch targets: 48 dp (Material accessibility guideline; the Concept D minimum is 44). */
val MinTouch = 48.dp

/**
 * Bundled OFL pixel fonts, read from the assets generated from design/assets/fonts (same files as macOS / iOS).
 * Pixel fonts only for the logo, countdown, bubbles and card titles; every small label uses the system font
 * (DESIGN.md typography rule).
 */
class AppFonts(private val assets: AssetManager) {
    /** Pixelify Sans is a variable font: weight 600 like the prototype (700 for the logo). */
    private fun pixelify(w: Int) = Font(
        "fonts/PixelifySans-wght.ttf", assets, FontWeight(w),
        variationSettings = FontVariation.Settings(FontVariation.weight(w)),
    )

    val pixel600 = FontFamily(pixelify(600))
    val pixel700 = FontFamily(pixelify(700))
    val digit = FontFamily(Font("fonts/PressStart2P-Regular.ttf", assets))
}

@Composable
fun rememberFonts(): AppFonts {
    val assets = LocalContext.current.assets
    return remember(assets) { AppFonts(assets) }
}

/** Ligatures off: Pixelify Sans turns "fi" into one glyph that reads like "A" (same fix as the prototype). */
const val NO_LIGATURES = "liga 0, clig 0, dlig 0"

/** Pixel font sizes are fixed design sizes: they do not follow the system font scale (like iOS). */
@Composable
fun fixedSp(v: Int): TextUnit = (v / LocalDensity.current.fontScale).sp

/** Maximum system font scale applied to body text (same cap as iOS Dynamic Type: 1.35×). */
const val MAX_FONT_SCALE = 1.35f

/** System font text style; sizes in sp follow the (capped) system font scale. Digits are tabular. */
fun body(size: Int, weight: FontWeight = FontWeight.Normal, color: Color = Palette.pixelPrimary) =
    TextStyle(fontSize = size.sp, fontWeight = weight, color = color, fontFeatureSettings = "tnum")

@Composable
fun pixelStyle(fonts: AppFonts, size: Int, bold: Boolean = false, color: Color = Palette.pixelPrimary) =
    TextStyle(
        fontFamily = if (bold) fonts.pixel700 else fonts.pixel600,
        fontSize = fixedSp(size), color = color, fontFeatureSettings = NO_LIGATURES,
    )

@Composable
fun digitStyle(fonts: AppFonts, size: Int, color: Color = Palette.pixelPrimary) =
    TextStyle(fontFamily = fonts.digit, fontSize = fixedSp(size), color = color)
