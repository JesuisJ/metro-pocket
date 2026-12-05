package io.github.jesuisj.metropocket.smoke

import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/** Environment check only: proves Kotlin + Compose compile, install and render on the emulator. */
class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { SmokeScreen() }
    }
}

private val Lcd = Color(0xFFB8C79B)
private val Ink = Color(0xFF293C27)

@Composable
fun SmokeScreen() {
    val blink by rememberInfiniteTransition(label = "blink").animateFloat(
        initialValue = 1f, targetValue = 0.2f,
        animationSpec = infiniteRepeatable(tween(600), RepeatMode.Reverse), label = "alpha",
    )
    Column(
        Modifier.fillMaxSize().background(Lcd).safeDrawingPadding().padding(24.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp, Alignment.CenterVertically),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        BasicText("Android environment OK", Modifier.testTag("title"),
            style = TextStyle(color = Ink, fontSize = 26.sp, fontWeight = FontWeight.Bold))
        BasicText("Kotlin ${KotlinVersion.CURRENT} · Jetpack Compose",
            style = TextStyle(color = Ink, fontSize = 18.sp))
        BasicText("API ${Build.VERSION.SDK_INT} · ${Build.SUPPORTED_ABIS.first()}", Modifier.testTag("device"),
            style = TextStyle(color = Ink, fontSize = 18.sp))
        Box(Modifier.size(28.dp).alpha(blink).background(Ink))
        BasicText("TASK 008-B smoke test · not the Métro Pocket app",
            style = TextStyle(color = Ink, fontSize = 13.sp))
    }
}
