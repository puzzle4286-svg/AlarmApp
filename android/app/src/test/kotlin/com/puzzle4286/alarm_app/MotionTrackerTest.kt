package com.puzzle4286.alarm_app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class MotionTrackerTest {
    /** Simulates [from, to) ms with 50 ms sensor samples and 200 ms ticks. */
    private fun MotionTracker.run(from: Long, to: Long, accel: Float = 0f, gyro: Float = 0f) {
        var t = from
        while (t < to) {
            addAccel(t, accel, 0f, 0f)
            addGyro(t, gyro, 0f, 0f)
            if (t % 200 == 0L) tick(t)
            t += 50
        }
    }

    @Test fun continuousMotionCompletes() {
        val m = MotionTracker(10_000)
        m.run(0, 11_000, accel = 2f)
        assertTrue(m.isComplete)
    }

    @Test fun stillPhoneMakesNoProgress() {
        val m = MotionTracker(10_000)
        m.run(0, 5_000, accel = 0.05f, gyro = 0.02f)
        assertFalse(m.isMoving)
        assertEquals(10_000, m.remainingMs)
    }

    @Test fun stoppingPausesInsteadOfResetting() {
        val m = MotionTracker(600_000)
        m.run(0, 300_000, accel = 2f)            // move 5 min
        val afterMoving = m.remainingMs
        m.run(300_000, 360_000)                   // still 1 min
        assertFalse(m.isMoving)
        // Only the ~1 s averaging window bleeds into the pause.
        assertTrue(afterMoving - m.remainingMs <= 1_200)
        assertTrue(m.remainingMs in 298_000..302_000)
        m.run(360_000, 660_000, accel = 2f)      // move the rest
        assertTrue(m.isComplete)
    }

    @Test fun gyroAloneCountsAsMotion() {
        val m = MotionTracker(5_000)
        m.run(0, 6_000, gyro = 1.5f)
        assertTrue(m.isComplete)
    }

    @Test fun hardwareStationaryBlocksWeakMotion() {
        val m = MotionTracker(10_000)
        m.onHardware(MotionTracker.Hw.STATIONARY)
        m.run(0, 3_000, accel = 1.0f)
        assertFalse(m.isMoving)
        assertEquals(10_000, m.remainingMs)
    }

    @Test fun strongMotionClearsHardwareStationary() {
        val m = MotionTracker(10_000)
        m.onHardware(MotionTracker.Hw.STATIONARY)
        m.run(0, 3_000, accel = 3f)
        assertEquals(MotionTracker.Hw.MOVING, m.hw)
        assertTrue(m.isMoving)
    }

    @Test fun largeTickGapIsCapped() {
        val m = MotionTracker(60_000)
        m.addAccel(0, 2f, 0f, 0f); m.tick(0)
        m.addAccel(10_000, 2f, 0f, 0f); m.tick(10_000)
        assertEquals(59_000, m.remainingMs)
    }
}
