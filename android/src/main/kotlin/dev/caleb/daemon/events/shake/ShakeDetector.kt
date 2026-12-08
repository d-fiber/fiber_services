package dev.caleb.daemon.events.shake

import kotlin.math.sqrt

internal class ShakeDetector(
    private val joltThreshold: Double = SHAKE_JOLT_THRESHOLD_G,
    private val minJolts: Int = SHAKE_MIN_JOLTS,
    private val windowMillis: Long = SHAKE_WINDOW_MILLIS,
    private val cooldownMillis: Long = SHAKE_COOLDOWN_MILLIS,
) {
    private val jolts = ArrayDeque<Long>()
    private var isAboveThreshold = false
    private var lastShakeMillis: Long? = null

    fun isShake(timestampMillis: Long, magnitudeG: Double): Boolean {
        val wasAboveThreshold = isAboveThreshold
        isAboveThreshold = magnitudeG > joltThreshold
        if (!isAboveThreshold || wasAboveThreshold) return false
        val lastShake = lastShakeMillis
        if (lastShake != null && timestampMillis - lastShake < cooldownMillis) return false
        while (jolts.isNotEmpty() && timestampMillis - jolts.first() > windowMillis) {
            jolts.removeFirst()
        }
        jolts.addLast(timestampMillis)
        if (jolts.size < minJolts) return false
        jolts.clear()
        lastShakeMillis = timestampMillis
        return true
    }

    fun reset() {
        jolts.clear()
        isAboveThreshold = false
        lastShakeMillis = null
    }
}

internal fun accelerationInG(x: Float, y: Float, z: Float): Double {
    val xs = x.toDouble()
    val ys = y.toDouble()
    val zs = z.toDouble()
    return sqrt(xs * xs + ys * ys + zs * zs) / STANDARD_GRAVITY
}

internal const val SHAKE_JOLT_THRESHOLD_G = 2.5
internal const val SHAKE_MIN_JOLTS = 2
internal const val SHAKE_WINDOW_MILLIS = 500L
internal const val SHAKE_COOLDOWN_MILLIS = 1000L
private const val STANDARD_GRAVITY = 9.81
