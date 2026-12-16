package com.puzzle4286.alarm_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.ColorStateList
import android.content.pm.ServiceInfo
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.TriggerEvent
import android.hardware.TriggerEventListener
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.media.ToneGenerator
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.widget.RemoteViews

/** How one ringing alarm behaves. */
data class RingConfig(
    val motionSeconds: Int,
    val ringtone: String,
    val vibrate: Boolean,
    val crescendo: Boolean,
    val label: String,
) {
    fun putInto(i: Intent): Intent = i
        .putExtra("motionSeconds", motionSeconds).putExtra("ringtone", ringtone)
        .putExtra("vibrate", vibrate).putExtra("crescendo", crescendo).putExtra("label", label)

    fun saveTo(e: SharedPreferences.Editor): SharedPreferences.Editor = e
        .putInt("motionSeconds", motionSeconds).putString("ringtone", ringtone)
        .putBoolean("vibrate", vibrate).putBoolean("crescendo", crescendo).putString("label", label)

    companion object {
        fun from(i: Intent) = RingConfig(
            i.getIntExtra("motionSeconds", 60), i.getStringExtra("ringtone") ?: "",
            i.getBooleanExtra("vibrate", true), i.getBooleanExtra("crescendo", false),
            i.getStringExtra("label") ?: "",
        )

        fun from(p: SharedPreferences) = RingConfig(
            p.getInt("motionSeconds", 60), p.getString("ringtone", "") ?: "",
            p.getBoolean("vibrate", true), p.getBoolean("crescendo", false), p.getString("label", "") ?: "",
        )
    }
}

/**
 * Foreground service that runs a ringing alarm in the background, like a
 * normal alarm clock (alarm volume, alarm vibration, pauses music, quiet
 * beeps during calls) except for how it ends:
 * still phone → rings and the countdown pauses; moving → silent and the
 * countdown runs. It stops when the countdown reaches zero.
 */
class RingService : Service(), SensorEventListener {
    companion object {
        private const val CHANNEL = "ringing.v2"
        private const val NOTIF_ID = 4711
        const val UI_PREFS = "ui"
        const val UI_ACCENT = "accent"
        private const val TICK_MS = 200L
        private const val PREFS = "ring"
        private const val CRESCENDO_MS = 30_000L
        private const val CALL_BEEP_EVERY_MS = 3_000L
        private val VIBRATION = longArrayOf(0, 600, 400)

        /** Set by MainActivity while Flutter listens; called on the main thread. */
        @Volatile var listener: ((Map<String, Any>) -> Unit)? = null
        @Volatile var lastState: Map<String, Any> = mapOf("active" to false)
            private set

        fun start(ctx: Context, config: RingConfig) {
            val i = config.putInto(Intent(ctx, RingService::class.java))
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) ctx.startForegroundService(i) else ctx.startService(i)
        }

        private val alarmAudio: AudioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
    }

    private enum class Output { SILENT, LOUD, IN_CALL }

    private lateinit var sensors: SensorManager
    private lateinit var audio: AudioManager
    private val handler = Handler(Looper.getMainLooper())
    private var tracker: MotionTracker? = null
    private var config: RingConfig? = null
    private var player: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var tone: ToneGenerator? = null
    private var focus: AudioFocusRequest? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var output = Output.SILENT
    private var loudMs = 0L
    private var lastBeep = 0L
    private var lastTickAt = 0L
    private var ticks = 0
    private var stationarySensor: Sensor? = null
    private var motionSensor: Sensor? = null

    private val stationaryListener = object : TriggerEventListener() {
        override fun onTrigger(e: TriggerEvent?) {
            tracker?.onHardware(MotionTracker.Hw.STATIONARY)
            stationarySensor?.let { sensors.requestTriggerSensor(this, it) }
        }
    }
    private val motionListener = object : TriggerEventListener() {
        override fun onTrigger(e: TriggerEvent?) {
            tracker?.onHardware(MotionTracker.Hw.MOVING)
            motionSensor?.let { sensors.requestTriggerSensor(this, it) }
        }
    }

    private val loop = object : Runnable {
        override fun run() {
            tick()
            if (tracker != null) handler.postDelayed(this, TICK_MS)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
        val fresh = intent?.hasExtra("motionSeconds") == true
        val cfg: RingConfig
        val target: Long
        val remaining: Long
        when {
            fresh -> {
                cfg = RingConfig.from(intent!!)
                target = cfg.motionSeconds * 1000L
                remaining = target
            }
            // Restarted by the system after being killed: resume where we were.
            prefs.contains("remainingMs") -> {
                cfg = RingConfig.from(prefs)
                target = prefs.getLong("targetMs", 0)
                remaining = prefs.getLong("remainingMs", 0)
            }
            else -> { stopSelf(); return START_NOT_STICKY }
        }

        startInForeground(buildNotification(cfg.label, target, remaining, moving = false))

        val existing = tracker
        if (existing == null) {
            config = cfg
            tracker = MotionTracker(target, remaining)
            begin()
        } else if (target > existing.remainingMs) {
            // Another alarm fired while one rings: keep the longer requirement.
            config = cfg
            tracker = MotionTracker(target, target).also { it.hw = existing.hw }
            player?.release()
            player = createPlayer(cfg.ringtone)
            output = Output.SILENT
            loudMs = 0
        }
        persist()
        return START_STICKY
    }

    private fun begin() {
        sensors = getSystemService(SENSOR_SERVICE) as SensorManager
        audio = getSystemService(AUDIO_SERVICE) as AudioManager
        sensors.getDefaultSensor(Sensor.TYPE_LINEAR_ACCELERATION)?.let {
            sensors.registerListener(this, it, SensorManager.SENSOR_DELAY_GAME)
        }
        sensors.getDefaultSensor(Sensor.TYPE_GYROSCOPE)?.let {
            sensors.registerListener(this, it, SensorManager.SENSOR_DELAY_GAME)
        }
        stationarySensor = sensors.getDefaultSensor(Sensor.TYPE_STATIONARY_DETECT)
            ?.also { sensors.requestTriggerSensor(stationaryListener, it) }
        motionSensor = sensors.getDefaultSensor(Sensor.TYPE_MOTION_DETECT)
            ?.also { sensors.requestTriggerSensor(motionListener, it) }

        wakeLock = (getSystemService(POWER_SERVICE) as PowerManager)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "UnsnoozeMe:ring")
            .apply { acquire(3 * 60 * 60 * 1000L) }

        vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (getSystemService(VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
        } else {
            @Suppress("DEPRECATION") getSystemService(VIBRATOR_SERVICE) as Vibrator
        }
        player = createPlayer(config!!.ringtone)
        requestFocus()
        lastTickAt = SystemClock.elapsedRealtime()
        handler.post(loop)
    }

    private fun tick() {
        val t = tracker ?: return
        val cfg = config ?: return
        val now = SystemClock.elapsedRealtime()
        val dt = (now - lastTickAt).coerceIn(0, 1000)
        lastTickAt = now
        t.tick(now)
        if (t.isComplete) { finish(); return }

        val want = when {
            t.isMoving -> Output.SILENT
            inCall() -> Output.IN_CALL
            else -> Output.LOUD
        }
        setOutput(want, cfg)
        if (output == Output.LOUD) {
            loudMs += dt
            val v = if (cfg.crescendo) (0.05f + 0.95f * loudMs / CRESCENDO_MS).coerceAtMost(1f) else 1f
            player?.setVolume(v, v)
        }
        if (output == Output.IN_CALL && now - lastBeep >= CALL_BEEP_EVERY_MS) {
            lastBeep = now
            if (tone == null) tone = runCatching { ToneGenerator(AudioManager.STREAM_VOICE_CALL, 60) }.getOrNull()
            tone?.startTone(ToneGenerator.TONE_PROP_BEEP2, 400)
        }

        val state = mapOf(
            "active" to true,
            "moving" to t.isMoving,
            "inCall" to (output == Output.IN_CALL),
            "label" to cfg.label,
            "remainingMs" to t.remainingMs,
            "targetMs" to t.targetMs,
            "accel" to t.meanAccel(),
            "gyro" to t.meanGyro(),
            "hw" to t.hw.name.lowercase(),
            "hasStationary" to (stationarySensor != null),
            "hasMotion" to (motionSensor != null),
        )
        lastState = state
        listener?.invoke(state)

        if (ticks++ % 5 == 0) {
            persist()
            notificationManager().notify(
                NOTIF_ID, buildNotification(cfg.label, t.targetMs, t.remainingMs, t.isMoving),
            )
        }
    }

    private fun inCall(): Boolean = when (audio.mode) {
        AudioManager.MODE_IN_CALL, AudioManager.MODE_IN_COMMUNICATION, AudioManager.MODE_RINGTONE -> true
        else -> false
    }

    private fun setOutput(want: Output, cfg: RingConfig) {
        if (want == output) return
        output = want
        when (want) {
            Output.LOUD -> {
                player?.start()
                if (cfg.vibrate) startVibration()
            }
            Output.SILENT, Output.IN_CALL -> {
                player?.takeIf { it.isPlaying }?.pause()
                vibrator?.cancel()
            }
        }
    }

    private fun startVibration() {
        val v = vibrator ?: return
        when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU -> v.vibrate(
                VibrationEffect.createWaveform(VIBRATION, 0),
                VibrationAttributes.createForUsage(VibrationAttributes.USAGE_ALARM),
            )
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.O ->
                @Suppress("DEPRECATION") v.vibrate(VibrationEffect.createWaveform(VIBRATION, 0), alarmAudio)
            else -> @Suppress("DEPRECATION") v.vibrate(VIBRATION, 0, alarmAudio)
        }
    }

    /** Pause other audio (music, videos) for as long as the alarm is active. */
    private fun requestFocus() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(alarmAudio)
                .setOnAudioFocusChangeListener { }
                .build()
                .also { audio.requestAudioFocus(it) }
        } else {
            @Suppress("DEPRECATION")
            audio.requestAudioFocus(null, AudioManager.STREAM_ALARM, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        }
    }

    private fun abandonFocus() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focus?.let { audio.abandonAudioFocusRequest(it) }
        } else {
            @Suppress("DEPRECATION") audio.abandonAudioFocus(null)
        }
        focus = null
    }

    private fun createPlayer(ringtone: String): MediaPlayer? {
        val uris = listOfNotNull(
            ringtone.takeIf { it.isNotEmpty() }?.let(Uri::parse),
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM),
            Settings.System.DEFAULT_RINGTONE_URI,
        )
        for (uri in uris) {
            try {
                return MediaPlayer().apply {
                    setAudioAttributes(alarmAudio)
                    setDataSource(this@RingService, uri)
                    isLooping = true
                    prepare()
                }
            } catch (_: Exception) {
                // Try the next source.
            }
        }
        return null
    }

    private fun finish() {
        release()
        getSharedPreferences(PREFS, MODE_PRIVATE).edit().clear().apply()
        lastState = mapOf("active" to false)
        listener?.invoke(lastState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION") stopForeground(true)
        }
        stopSelf()
    }

    /** Frees everything; leaves persisted state so a system restart resumes. */
    private fun release() {
        if (tracker == null) return
        tracker = null
        handler.removeCallbacks(loop)
        sensors.unregisterListener(this)
        stationarySensor?.let { sensors.cancelTriggerSensor(stationaryListener, it) }
        motionSensor?.let { sensors.cancelTriggerSensor(motionListener, it) }
        player?.release(); player = null
        tone?.release(); tone = null
        vibrator?.cancel()
        abandonFocus()
        wakeLock?.takeIf { it.isHeld }?.release()
    }

    override fun onDestroy() {
        release()
        super.onDestroy()
    }

    private fun persist() {
        val t = tracker ?: return
        val cfg = config ?: return
        cfg.saveTo(getSharedPreferences(PREFS, MODE_PRIVATE).edit())
            .putLong("targetMs", t.targetMs)
            .putLong("remainingMs", t.remainingMs)
            .apply()
    }

    override fun onSensorChanged(event: SensorEvent) {
        val t = tracker ?: return
        val now = SystemClock.elapsedRealtime()
        val v = event.values
        when (event.sensor.type) {
            Sensor.TYPE_LINEAR_ACCELERATION -> t.addAccel(now, v[0], v[1], v[2])
            Sensor.TYPE_GYROSCOPE -> t.addGyro(now, v[0], v[1], v[2])
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    // --- notification ---

    private fun notificationManager() = getSystemService(NOTIFICATION_SERVICE) as NotificationManager

    private fun startInForeground(n: Notification) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIF_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(NOTIF_ID, n)
        }
    }

    private fun buildNotification(label: String, targetMs: Long, remainingMs: Long, moving: Boolean): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(CHANNEL, "Ringing alarm", NotificationManager.IMPORTANCE_HIGH)
                .apply { setSound(null, null); enableVibration(false) }
            notificationManager().createNotificationChannel(ch)
            Notification.Builder(this, CHANNEL)
        } else {
            @Suppress("DEPRECATION") Notification.Builder(this)
        }
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE,
        )
        val title = "${label.ifBlank { "Alarm" }} · ${fmt(remainingMs)}"
        val text = if (moving) "Stop and the alarm will ring again." else "Move to silence the alarm."
        val done = if (targetMs <= 0) 0 else ((targetMs - remainingMs) * 1000 / targetMs).toInt()
        // The app's theme colour (sent by the Flutter side). The standard progress bar
        // ignores it on recent Android, so the body is a small custom layout whose bar
        // can be tinted directly.
        val accent = getSharedPreferences(UI_PREFS, MODE_PRIVATE).getInt(UI_ACCENT, 0)
        if (accent != 0) builder.setColor(accent)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val body = RemoteViews(packageName, R.layout.notification_ring).apply {
                setTextViewText(R.id.title, title)
                setTextViewText(R.id.text, text)
                setProgressBar(R.id.progress, 1000, done, false)
                if (accent != 0) {
                    setColorStateList(R.id.progress, "setProgressTintList", ColorStateList.valueOf(accent))
                    setColorStateList(
                        R.id.progress, "setProgressBackgroundTintList",
                        ColorStateList.valueOf((accent and 0x00FFFFFF) or 0x4D000000),
                    )
                }
            }
            builder.setStyle(Notification.DecoratedCustomViewStyle())
                .setCustomContentView(body)
                .setCustomBigContentView(body)
        } else {
            builder.setProgress(1000, done, false)
        }
        return builder
            .setSmallIcon(R.drawable.ic_stat_alarm)
            .setContentTitle(title)
            .setContentText(text)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(open)
            .build()
    }

    private fun fmt(ms: Long): String {
        val s = (ms + 999) / 1000
        return "%02d:%02d:%02d".format(s / 3600, s / 60 % 60, s % 60)
    }
}
