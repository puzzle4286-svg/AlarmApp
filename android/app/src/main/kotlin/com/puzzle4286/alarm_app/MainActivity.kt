package com.puzzle4286.alarm_app

import android.app.Activity
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.media.RingtoneManager
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val PICK_RINGTONE = 41
        private val ICON_ALIASES = mapOf(
            "flat" to ".LauncherFlat",
            "neon" to ".LauncherNeon",
            "grayscale" to ".LauncherGrayscale",
        )
    }

    private var pendingPick: MethodChannel.Result? = null
    private var pendingIcon: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "alarm_app/alarms").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "list" -> result.success(AlarmStore.all(this).map { it.toMap() })
                    "save" -> {
                        val alarm = StoredAlarm.fromMap(call.arguments as Map<*, *>)
                        result.success(AlarmScheduler.save(this, alarm).toMap())
                    }
                    "delete" -> {
                        AlarmScheduler.delete(this, call.argument<Int>("id")!!)
                        result.success(null)
                    }
                    "test" -> {
                        val m = call.arguments as Map<*, *>
                        AlarmScheduler.test(
                            this,
                            (m["inSeconds"] as Number).toInt(),
                            StoredAlarm.fromMap(m + mapOf("hour" to 0, "minute" to 0)).ringConfig(),
                        )
                        result.success(null)
                    }
                    "pickRingtone" -> pickRingtone(call.argument<String>("uri") ?: "", result)
                    "ringtoneTitle" -> result.success(ringtoneTitle(call.argument<String>("uri") ?: ""))
                    "alarmVolume" -> {
                        val am = getSystemService(AUDIO_SERVICE) as AudioManager
                        result.success(
                            am.getStreamVolume(AudioManager.STREAM_ALARM).toDouble() /
                                am.getStreamMaxVolume(AudioManager.STREAM_ALARM),
                        )
                    }
                    "setNotificationColor" -> {
                        getSharedPreferences(RingService.UI_PREFS, MODE_PRIVATE).edit()
                            .putInt(RingService.UI_ACCENT, (call.argument<Number>("argb")!!).toInt())
                            .apply()
                        result.success(null)
                    }
                    "setLauncherIcon" -> {
                        // Applied in onStop: swapping while visible can close the app.
                        pendingIcon = call.argument<String>("style")
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("native", e.message, null)
            }
        }

        EventChannel(messenger, "alarm_app/ring_state").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    RingService.listener = { state -> runOnUiThread { events.success(state) } }
                    events.success(RingService.lastState)
                }

                override fun onCancel(arguments: Any?) {
                    RingService.listener = null
                }
            },
        )
    }

    private fun pickRingtone(current: String, result: MethodChannel.Result) {
        pendingPick?.success(null)
        pendingPick = result
        val existing = if (current.isEmpty()) {
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
        } else {
            Uri.parse(current)
        }
        val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER)
            .putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_ALARM)
            .putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
            .putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
            .putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, existing)
            .putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "Alarm sound")
        @Suppress("DEPRECATION") startActivityForResult(intent, PICK_RINGTONE)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION") super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK_RINGTONE) return
        val result = pendingPick ?: return
        pendingPick = null
        if (resultCode != Activity.RESULT_OK) { result.success(null); return }
        @Suppress("DEPRECATION")
        val uri: Uri? = data?.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
        val isDefault = uri == null || uri == RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
        val value = if (isDefault) "" else uri.toString()
        result.success(mapOf("uri" to value, "title" to ringtoneTitle(value)))
    }

    private fun ringtoneTitle(uri: String): String {
        if (uri.isEmpty()) {
            // Name the phone's default alarm sound, as the stock Clock does.
            val name = runCatching {
                RingtoneManager.getActualDefaultRingtoneUri(this, RingtoneManager.TYPE_ALARM)
                    ?.let { RingtoneManager.getRingtone(this, it)?.getTitle(this) }
            }.getOrNull()
            return if (name.isNullOrBlank()) "Default" else "Default ($name)"
        }
        return runCatching { RingtoneManager.getRingtone(this, Uri.parse(uri))?.getTitle(this) }
            .getOrNull() ?: "Unknown sound"
    }

    override fun onStop() {
        super.onStop()
        val style = pendingIcon ?: return
        pendingIcon = null
        val target = ICON_ALIASES[style] ?: return
        // Enable the new alias first so the app always has a launcher entry.
        setAlias(target, true)
        ICON_ALIASES.values.filter { it != target }.forEach { setAlias(it, false) }
    }

    private fun setAlias(alias: String, enabled: Boolean) {
        packageManager.setComponentEnabledSetting(
            ComponentName(this, packageName + alias),
            if (enabled) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            else PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
            PackageManager.DONT_KILL_APP,
        )
    }

    override fun onDestroy() {
        RingService.listener = null
        super.onDestroy()
    }
}
