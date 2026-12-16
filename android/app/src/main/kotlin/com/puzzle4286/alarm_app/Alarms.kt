package com.puzzle4286.alarm_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import org.json.JSONArray
import org.json.JSONObject

/** One alarm. [days]: bitmask, Monday = bit 0; 0 = rings once. [ringtone]: URI, "" = default. */
data class StoredAlarm(
    val id: Int,
    val hour: Int,
    val minute: Int,
    val days: Int,
    val enabled: Boolean,
    val label: String,
    val ringtone: String,
    val vibrate: Boolean,
    val crescendo: Boolean,
    val motionSeconds: Int,
) {
    fun nextMillis(now: Long = System.currentTimeMillis()) = AlarmTime.next(now, hour, minute, days)

    fun ringConfig() = RingConfig(motionSeconds, ringtone, vibrate, crescendo, label)

    fun toJson(): JSONObject = JSONObject()
        .put("id", id).put("hour", hour).put("minute", minute).put("days", days)
        .put("enabled", enabled).put("label", label).put("ringtone", ringtone)
        .put("vibrate", vibrate).put("crescendo", crescendo).put("motionSeconds", motionSeconds)

    fun toMap(): Map<String, Any?> = mapOf(
        "id" to id, "hour" to hour, "minute" to minute, "days" to days,
        "enabled" to enabled, "label" to label, "ringtone" to ringtone,
        "vibrate" to vibrate, "crescendo" to crescendo, "motionSeconds" to motionSeconds,
        "nextMillis" to if (enabled) nextMillis() else null,
    )

    companion object {
        fun fromJson(o: JSONObject) = StoredAlarm(
            id = o.getInt("id"),
            hour = o.getInt("hour"),
            minute = o.getInt("minute"),
            days = o.optInt("days", 0),
            enabled = o.optBoolean("enabled", true),
            label = o.optString("label", ""),
            ringtone = o.optString("ringtone", ""),
            vibrate = o.optBoolean("vibrate", true),
            crescendo = o.optBoolean("crescendo", false),
            motionSeconds = o.optInt("motionSeconds", 60),
        )

        fun fromMap(m: Map<*, *>) = StoredAlarm(
            id = (m["id"] as? Number)?.toInt() ?: 0,
            hour = (m["hour"] as Number).toInt(),
            minute = (m["minute"] as Number).toInt(),
            days = (m["days"] as? Number)?.toInt() ?: 0,
            enabled = m["enabled"] as? Boolean ?: true,
            label = m["label"] as? String ?: "",
            ringtone = m["ringtone"] as? String ?: "",
            vibrate = m["vibrate"] as? Boolean ?: true,
            crescendo = m["crescendo"] as? Boolean ?: false,
            motionSeconds = (m["motionSeconds"] as? Number)?.toInt() ?: 60,
        )
    }
}

/** Alarms persisted as JSON in SharedPreferences. */
object AlarmStore {
    private const val PREFS = "alarms"
    private const val KEY = "list.v2"
    private const val KEY_NEXT_ID = "nextId"

    fun all(ctx: Context): List<StoredAlarm> {
        val arr = JSONArray(prefs(ctx).getString(KEY, "[]")!!)
        return (0 until arr.length()).mapNotNull {
            runCatching { StoredAlarm.fromJson(arr.getJSONObject(it)) }.getOrNull()
        }.sortedWith(compareBy({ it.hour }, { it.minute }))
    }

    fun get(ctx: Context, id: Int) = all(ctx).firstOrNull { it.id == id }

    /** Inserts (id 0 → new id) or replaces; returns the stored alarm. */
    fun put(ctx: Context, alarm: StoredAlarm): StoredAlarm {
        val p = prefs(ctx)
        val stored = if (alarm.id > 0) alarm else {
            val id = p.getInt(KEY_NEXT_ID, 1)
            p.edit().putInt(KEY_NEXT_ID, id + 1).apply()
            alarm.copy(id = id)
        }
        save(ctx, all(ctx).filter { it.id != stored.id } + stored)
        return stored
    }

    fun remove(ctx: Context, id: Int) = save(ctx, all(ctx).filter { it.id != id })

    private fun save(ctx: Context, list: List<StoredAlarm>) {
        val arr = JSONArray()
        list.forEach { arr.put(it.toJson()) }
        prefs(ctx).edit().putString(KEY, arr.toString()).apply()
    }

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}

object AlarmScheduler {
    const val ACTION_FIRE = "com.puzzle4286.alarm_app.FIRE"
    const val ACTION_TEST = "com.puzzle4286.alarm_app.TEST"
    private const val TEST_REQUEST = -1

    fun save(ctx: Context, alarm: StoredAlarm): StoredAlarm {
        val stored = AlarmStore.put(ctx, alarm)
        am(ctx).cancel(firePI(ctx, stored.id))
        if (stored.enabled) schedule(ctx, stored)
        return stored
    }

    fun delete(ctx: Context, id: Int) {
        am(ctx).cancel(firePI(ctx, id))
        AlarmStore.remove(ctx, id)
    }

    /** After reboot, update or time change: re-arm every enabled alarm. */
    fun rescheduleAll(ctx: Context) {
        AlarmStore.all(ctx).filter { it.enabled }.forEach { schedule(ctx, it) }
    }

    /** A fired alarm: one-shot alarms switch off, repeating ones re-arm. */
    fun onFired(ctx: Context, id: Int): StoredAlarm? {
        val alarm = AlarmStore.get(ctx, id)?.takeIf { it.enabled } ?: return null
        if (alarm.days == 0) AlarmStore.put(ctx, alarm.copy(enabled = false)) else schedule(ctx, alarm)
        return alarm
    }

    /** Rings in [seconds] with [config], without storing an alarm. */
    fun test(ctx: Context, seconds: Int, config: RingConfig) {
        val intent = Intent(ctx, AlarmReceiver::class.java).setAction(ACTION_TEST)
        config.putInto(intent)
        val pi = PendingIntent.getBroadcast(
            ctx, TEST_REQUEST, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        am(ctx).setAlarmClock(
            AlarmManager.AlarmClockInfo(System.currentTimeMillis() + seconds * 1000L, showPI(ctx)), pi,
        )
    }

    private fun schedule(ctx: Context, a: StoredAlarm) {
        am(ctx).setAlarmClock(AlarmManager.AlarmClockInfo(a.nextMillis(), showPI(ctx)), firePI(ctx, a.id))
    }

    private fun showPI(ctx: Context) = PendingIntent.getActivity(
        ctx, 0, Intent(ctx, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE,
    )

    private fun firePI(ctx: Context, id: Int): PendingIntent = PendingIntent.getBroadcast(
        ctx,
        id,
        Intent(ctx, AlarmReceiver::class.java).setAction(ACTION_FIRE).putExtra("id", id),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun am(ctx: Context) = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
}

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        when (intent.action) {
            AlarmScheduler.ACTION_FIRE -> {
                val alarm = AlarmScheduler.onFired(ctx, intent.getIntExtra("id", -1)) ?: return
                RingService.start(ctx, alarm.ringConfig())
            }
            AlarmScheduler.ACTION_TEST -> RingService.start(ctx, RingConfig.from(intent))
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED -> AlarmScheduler.rescheduleAll(ctx)
        }
    }
}
