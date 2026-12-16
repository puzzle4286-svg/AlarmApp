package com.puzzle4286.alarm_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.TriggerEvent
import android.hardware.TriggerEventListener
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.Settings

/**
 * Foreground service that runs a ringing alarm in the background.
 * Still phone → alarm sounds and the countdown pauses.
 * Moving phone → silent and the countdown decreases. Done at zero.
 */
class RingService : Service(), SensorEventListener {
    companion object {
        private const val EXTRA_MOTION_SECONDS = "motionSeconds"
        private const val CHANNEL = "ringing"
        private const val NOTIF_ID = 4711
        private const val TICK_MS = 200L
        private const val PREFS = "ring"

        /** Set by MainActivity while Flutter listens; called on the main thread. */
        @Volatile var listener: ((Map<String, Any>) -> Unit)? = null
        @Volatile var lastState: Map<String, Any> = mapOf("active" to false)
            private set

        fun start(ctx: Context, motionSeconds: Int) {
            val i = Intent(ctx, RingService::class.java).putExtra(EXTRA_MOTION_SECONDS, motionSeconds)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) ctx.startForegroundService(i) else ctx.startService(i)
        }
    }

    private lateinit var sensors: SensorManager
    private val handler = Handler(Looper.getMainLooper())
    private var tracker: MotionTracker? = null
    private var player: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var ringing = false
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
        val seconds = intent?.getIntExtra(EXTRA_MOTION_SECONDS, -1) ?: -1
        val (target, remaining) = when {
            seconds > 0 -> seconds * 1000L to seconds * 1000L
            // Restarted by the system after being killed: resume where we were.
            prefs.contains("remainingMs") -> prefs.getLong("targetMs", 0) to prefs.getLong("remainingMs", 0)
            else -> { stopSelf(); return START_NOT_STICKY }
        }

        startInForeground(buildNotification(target, remaining, moving = false))

        val existing = tracker
        if (existing == null) {
            tracker = MotionTracker(target, remaining)
            begin()
        } else if (target > existing.remainingMs) {
            // A second alarm fired while one is active: take the longer requirement.
            tracker = MotionTracker(target, target).also { it.hw = existing.hw }
        }
        persist()
        return START_STICKY
    }

    private fun begin() {
        sensors = getSystemService(SENSOR_SERVICE) as SensorManager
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
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "AlarmApp:ring")
            .apply { acquire(3 * 60 * 60 * 1000L) }

        vibrator = getSystemService(VIBRATOR_SERVICE) as Vibrator
        player = createPlayer()
        setRinging(true)
        handler.post(loop)
    }

    private fun tick() {
        val t = tracker ?: return
        t.tick(SystemClock.elapsedRealtime())
        if (t.isComplete) { finish(); return }

        setRinging(!t.isMoving)
        val state = mapOf(
            "active" to true,
            "moving" to t.isMoving,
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
            notificationManager().notify(NOTIF_ID, buildNotification(t.targetMs, t.remainingMs, t.isMoving))
        }
    }

    private fun setRinging(on: Boolean) {
        if (on == ringing) return
        ringing = on
        if (on) {
            player?.start()
            vibrator?.let {
                val pattern = longArrayOf(0, 600, 400)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    it.vibrate(VibrationEffect.createWaveform(pattern, 0))
                } else {
                    @Suppress("DEPRECATION") it.vibrate(pattern, 0)
                }
            }
        } else {
            player?.takeIf { it.isPlaying }?.pause()
            vibrator?.cancel()
        }
    }

    private fun createPlayer(): MediaPlayer? {
        val uris = listOfNotNull(
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM),
            Settings.System.DEFAULT_RINGTONE_URI,
        )
        for (uri in uris) {
            try {
                return MediaPlayer().apply {
                    setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build(),
                    )
                    setDataSource(this@RingService, uri)
                    isLooping = true
                    prepare()
                }
            } catch (_: Exception) {
                // try the next source
            }
        }
        return null
    }

    private fun finish() {
        cleanup()
        lastState = mapOf("active" to false)
        listener?.invoke(lastState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION") stopForeground(true)
        }
        stopSelf()
    }

    private fun cleanup() {
        if (tracker == null) return
        tracker = null
        handler.removeCallbacks(loop)
        sensors.unregisterListener(this)
        stationarySensor?.let { sensors.cancelTriggerSensor(stationaryListener, it) }
        motionSensor?.let { sensors.cancelTriggerSensor(motionListener, it) }
        player?.release(); player = null
        vibrator?.cancel()
        wakeLock?.takeIf { it.isHeld }?.release()
        getSharedPreferences(PREFS, MODE_PRIVATE).edit().clear().apply()
    }

    override fun onDestroy() {
        // Keep state in prefs so a system restart (START_STICKY) resumes ringing.
        val t = tracker
        if (t != null) {
            handler.removeCallbacks(loop)
            sensors.unregisterListener(this)
            player?.release(); player = null
            vibrator?.cancel()
            wakeLock?.takeIf { it.isHeld }?.release()
            tracker = null
        }
        super.onDestroy()
    }

    private fun persist() {
        val t = tracker ?: return
        getSharedPreferences(PREFS, MODE_PRIVATE).edit()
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

    private fun buildNotification(targetMs: Long, remainingMs: Long, moving: Boolean): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(CHANNEL, "Ringing alarm", NotificationManager.IMPORTANCE_DEFAULT)
                .apply { setSound(null, null); enableVibration(false) }
            notificationManager().createNotificationChannel(ch)
            Notification.Builder(this, CHANNEL)
        } else {
            @Suppress("DEPRECATION") Notification.Builder(this)
        }
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE,
        )
        val left = fmt(remainingMs)
        return builder
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(if (moving) "Keep moving · $left left" else "Alarm · move to silence it")
            .setContentText(if (moving) "Stop and the alarm rings again." else "$left of movement left. Timer is paused.")
            .setProgress(targetMs.toInt(), (targetMs - remainingMs).toInt(), false)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_ALARM)
            .setContentIntent(open)
            .build()
    }

    private fun fmt(ms: Long): String {
        val s = (ms + 999) / 1000
        return "%d:%02d".format(s / 60, s % 60)
    }
}
