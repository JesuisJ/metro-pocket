package io.github.jesuisj.metropocket.core

/**
 * Wall-clock animation steps. `epochMs / stepMs` does not fit in an Int (≈ 7×10⁹ for 250 ms steps),
 * so the step is reduced modulo a period that is a multiple of every cycle we use (2 frames, 24 train steps).
 * Always ≥ 0. (A plain `.toInt()` overflowed to a negative frame index and crashed the first Android build.)
 */
object AnimationClock {
    private const val PERIOD = 24L * 1000L

    fun step(epochMs: Long, stepMs: Long): Int {
        require(stepMs > 0)
        return Math.floorMod(Math.floorDiv(epochMs, stepMs), PERIOD).toInt()
    }

    /** Frame (0 or 1) of a 2-frame Mochi animation with the given full period in seconds. */
    fun mochiFrame(epochMs: Long, framePeriodSeconds: Double): Int =
        step(epochMs, (framePeriodSeconds * 500).toLong()) % 2
}
