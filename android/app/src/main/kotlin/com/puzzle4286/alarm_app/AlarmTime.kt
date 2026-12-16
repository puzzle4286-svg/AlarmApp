package com.puzzle4286.alarm_app

import java.util.Calendar
import java.util.TimeZone

/** Pure next-trigger maths (unit-tested in AlarmTimeTest). */
object AlarmTime {
    /** Bit for a [Calendar.DAY_OF_WEEK]: Monday = bit 0 … Sunday = bit 6. */
    fun dayBit(calendarDayOfWeek: Int): Int = 1 shl ((calendarDayOfWeek + 5) % 7)

    /**
     * Next time after [nowMillis] at [hour]:[minute] on one of [days]
     * (bitmask, Monday = bit 0; 0 = once, i.e. the next such time on any day).
     */
    fun next(
        nowMillis: Long,
        hour: Int,
        minute: Int,
        days: Int,
        tz: TimeZone = TimeZone.getDefault(),
    ): Long {
        val c = Calendar.getInstance(tz)
        c.timeInMillis = nowMillis
        c.set(Calendar.SECOND, 0)
        c.set(Calendar.MILLISECOND, 0)
        for (i in 0..7) {
            if (i > 0) c.add(Calendar.DAY_OF_YEAR, 1)
            // Re-set each day so DST changes keep the wall-clock time.
            c.set(Calendar.HOUR_OF_DAY, hour)
            c.set(Calendar.MINUTE, minute)
            val matches = days == 0 || (days and dayBit(c.get(Calendar.DAY_OF_WEEK))) != 0
            if (matches && c.timeInMillis > nowMillis) return c.timeInMillis
        }
        error("no matching day in a week: days=$days")
    }
}
