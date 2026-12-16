package com.puzzle4286.alarm_app

import kotlin.math.sqrt

/**
 * Pure motion logic (no Android imports, unit-tested in MotionTrackerTest).
 *
 * The phone counts as moving when the mean linear acceleration or angular
 * speed over [windowMs] exceeds its threshold, unless the hardware
 * stationary detector says otherwise. The countdown ([remainingMs]) only
 * decreases while moving; when still it pauses (never resets).
 */
class MotionTracker(
    val targetMs: Long,
    var remainingMs: Long = targetMs,
    private val accelThreshold: Double = 0.8,
    private val gyroThreshold: Double = 0.6,
    private val windowMs: Long = 1000,
    private val maxStepMs: Long = 1000,
) {
    enum class Hw { UNKNOWN, MOVING, STATIONARY }

    private val accel = ArrayDeque<Pair<Long, Double>>()
    private val gyro = ArrayDeque<Pair<Long, Double>>()
    private var lastTick: Long? = null

    var hw: Hw = Hw.UNKNOWN
    var isMoving: Boolean = false
        private set
    val isComplete: Boolean get() = remainingMs <= 0

    fun addAccel(t: Long, x: Float, y: Float, z: Float) = accel.addLast(t to mag(x, y, z))
    fun addGyro(t: Long, x: Float, y: Float, z: Float) = gyro.addLast(t to mag(x, y, z))
    fun onHardware(state: Hw) { hw = state }

    fun meanAccel(): Double = mean(accel)
    fun meanGyro(): Double = mean(gyro)

    fun tick(now: Long) {
        trim(accel, now)
        trim(gyro, now)
        val a = meanAccel()
        val g = meanGyro()

        // Hardware "stationary" blocks weak motion; strong motion clears it.
        if (hw == Hw.STATIONARY && (a > accelThreshold * 2 || g > gyroThreshold * 2)) {
            hw = Hw.MOVING
        }
        isMoving = (a > accelThreshold || g > gyroThreshold) && hw != Hw.STATIONARY

        val last = lastTick
        lastTick = now
        if (last == null || isComplete || !isMoving) return
        val step = (now - last).coerceIn(0, maxStepMs)
        remainingMs = (remainingMs - step).coerceAtLeast(0)
    }

    private fun mag(x: Float, y: Float, z: Float) = sqrt((x * x + y * y + z * z).toDouble())

    private fun trim(q: ArrayDeque<Pair<Long, Double>>, now: Long) {
        while (q.isNotEmpty() && q.first().first < now - windowMs) q.removeFirst()
    }

    private fun mean(q: ArrayDeque<Pair<Long, Double>>) =
        if (q.isEmpty()) 0.0 else q.sumOf { it.second } / q.size
}
