package com.puzzle4286.alarm_app

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorManager
import android.hardware.TriggerEvent
import android.hardware.TriggerEventListener
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private lateinit var sensorManager: SensorManager
    private var stationarySensor: Sensor? = null
    private var motionSensor: Sensor? = null
    private var sink: EventChannel.EventSink? = null

    // Both sensors are one-shot: they fire once and must be re-armed.
    private val stationaryListener = object : TriggerEventListener() {
        override fun onTrigger(event: TriggerEvent?) {
            sink?.success("stationary")
            arm()
        }
    }
    private val motionListener = object : TriggerEventListener() {
        override fun onTrigger(event: TriggerEvent?) {
            sink?.success("motion")
            arm()
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        stationarySensor = sensorManager.getDefaultSensor(Sensor.TYPE_STATIONARY_DETECT)
        motionSensor = sensorManager.getDefaultSensor(Sensor.TYPE_MOTION_DETECT)

        val messenger = flutterEngine.dartExecutor.binaryMessenger

        EventChannel(messenger, "alarm_app/motion_events").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    sink = events
                    arm()
                }

                override fun onCancel(arguments: Any?) {
                    sink = null
                    disarm()
                }
            }
        )

        MethodChannel(messenger, "alarm_app/methods").setMethodCallHandler { call, result ->
            when (call.method) {
                "availability" -> result.success(
                    mapOf("stationary" to (stationarySensor != null), "motion" to (motionSensor != null))
                )
                "keepScreenOn" -> {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun arm() {
        if (sink == null) return
        stationarySensor?.let { sensorManager.requestTriggerSensor(stationaryListener, it) }
        motionSensor?.let { sensorManager.requestTriggerSensor(motionListener, it) }
    }

    private fun disarm() {
        stationarySensor?.let { sensorManager.cancelTriggerSensor(stationaryListener, it) }
        motionSensor?.let { sensorManager.cancelTriggerSensor(motionListener, it) }
    }

    override fun onDestroy() {
        disarm()
        super.onDestroy()
    }
}
