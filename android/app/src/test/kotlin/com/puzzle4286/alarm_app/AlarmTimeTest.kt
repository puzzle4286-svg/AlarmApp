package com.puzzle4286.alarm_app

import org.junit.Assert.assertEquals
import org.junit.Test
import java.util.Calendar
import java.util.TimeZone

class AlarmTimeTest {
    private val tz = TimeZone.getTimeZone("Europe/Berlin")

    private fun at(y: Int, mo: Int, d: Int, h: Int, mi: Int): Long =
        Calendar.getInstance(tz).apply { clear(); set(y, mo - 1, d, h, mi) }.timeInMillis

    private val mon = 1 shl 0
    private val wed = 1 shl 2
    private val sat = 1 shl 5
    private val sun = 1 shl 6

    // 2026-12-16 is a Wednesday.

    @Test fun onceLaterToday() =
        assertEquals(at(2026, 12, 16, 9, 0), AlarmTime.next(at(2026, 12, 16, 8, 0), 9, 0, 0, tz))

    @Test fun onceRollsToTomorrow() =
        assertEquals(at(2026, 12, 17, 7, 30), AlarmTime.next(at(2026, 12, 16, 8, 0), 7, 30, 0, tz))

    @Test fun exactNowIsNotNow() =
        assertEquals(at(2026, 12, 17, 8, 0), AlarmTime.next(at(2026, 12, 16, 8, 0), 8, 0, 0, tz))

    @Test fun repeatingPicksNextMatchingDay() =
        assertEquals(at(2026, 12, 19, 7, 0), AlarmTime.next(at(2026, 12, 16, 8, 0), 7, 0, sat or sun, tz))

    @Test fun repeatingTodayIfStillAhead() =
        assertEquals(at(2026, 12, 16, 9, 0), AlarmTime.next(at(2026, 12, 16, 8, 0), 9, 0, wed, tz))

    @Test fun repeatingSameDayNextWeekIfPassed() =
        assertEquals(at(2026, 12, 23, 7, 0), AlarmTime.next(at(2026, 12, 16, 8, 0), 7, 0, wed, tz))

    @Test fun mondayBitMapsToMonday() =
        assertEquals(at(2026, 12, 21, 6, 0), AlarmTime.next(at(2026, 12, 16, 8, 0), 6, 0, mon, tz))

    @Test fun keepsWallClockAcrossDst() =
        // DST starts 2027-03-28 in Berlin; Saturday 27th 08:00 → Sunday 28th 07:00 local.
        assertEquals(at(2027, 3, 28, 7, 0), AlarmTime.next(at(2027, 3, 27, 8, 0), 7, 0, 0, tz))
}
