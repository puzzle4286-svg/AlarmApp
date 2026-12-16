package com.puzzle4286.alarm_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import org.json.JSONArray
import org.json.JSONObject

data class StoredAlarm(val id: Int, val timeMillis: Long, val motionSeconds: Int) {
    fun toMap(): Map<String, Any> =
        mapOf("id" to id, "timeMillis" to timeMillis, "motionSeconds" to motionSeconds)
}

/** One-shot alarms persisted in SharedPreferences. */
object AlarmStore {
    private const val PREFS = "alarms"
    private const val KEY = "list"
    private const val KEY_NEXT_ID = "nextId"

    fun all(ctx: Context): List<StoredAlarm> {
        val raw = prefs(ctx).getString(KEY, "[]")!!
        val arr = JSONArray(raw)
        return (0 until arr.length()).map {
            val o = arr.getJSONObject(it)
            StoredAlarm(o.getInt("id"), o.getLong("timeMillis"), o.getInt("motionSeconds"))
        }.sortedBy { it.timeMillis }
    }

    fun get(ctx: Context, id: Int) = all(ctx).firstOrNull { it.id == id }

    fun add(ctx: Context, timeMillis: Long, motionSeconds: Int): StoredAlarm {
        val p = prefs(ctx)
        val id = p.getInt(KEY_NEXT_ID, 1)
        val alarm = StoredAlarm(id, timeMillis, motionSeconds)
        save(ctx, all(ctx) + alarm)
        p.edit().putInt(KEY_NEXT_ID, id + 1).apply()
        return alarm
    }

    fun remove(ctx: Context, id: Int) = save(ctx, all(ctx).filter { it.id != id })

    private fun save(ctx: Context, list: List<StoredAlarm>) {
        val arr = JSONArray()
        list.forEach {
            arr.put(JSONObject().put("id", it.id).put("timeMillis", it.timeMillis).put("motionSeconds", it.motionSeconds))
        }
        prefs(ctx).edit().putString(KEY, arr.toString()).apply()
    }

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}

object AlarmScheduler {
    const val ACTION_FIRE = "com.puzzle4286.alarm_app.FIRE"

    fun add(ctx: Context, timeMillis: Long, motionSeconds: Int): StoredAlarm {
        val alarm = AlarmStore.add(ctx, timeMillis, motionSeconds)
        schedule(ctx, alarm)
        return alarm
    }

    fun cancel(ctx: Context, id: Int) {
        am(ctx).cancel(firePI(ctx, id))
        AlarmStore.remove(ctx, id)
    }

    /** After reboot/update: re-arm future alarms, drop past ones. */
    fun rescheduleAll(ctx: Context) {
        val now = System.currentTimeMillis()
        AlarmStore.all(ctx).forEach {
            if (it.timeMillis > now) schedule(ctx, it) else AlarmStore.remove(ctx, it.id)
        }
    }

    private fun schedule(ctx: Context, a: StoredAlarm) {
        val show = PendingIntent.getActivity(
            ctx, 0, Intent(ctx, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE,
        )
        am(ctx).setAlarmClock(AlarmManager.AlarmClockInfo(a.timeMillis, show), firePI(ctx, a.id))
    }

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
                val alarm = AlarmStore.get(ctx, intent.getIntExtra("id", -1)) ?: return
                AlarmStore.remove(ctx, alarm.id)
                RingService.start(ctx, alarm.motionSeconds)
            }
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED ->
                AlarmScheduler.rescheduleAll(ctx)
        }
    }
}
