package com.puzzle4286.alarm_app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "alarm_app/alarms").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "list" -> result.success(AlarmStore.all(this).map { it.toMap() })
                    "add" -> {
                        val time = (call.argument<Number>("timeMillis")!!).toLong()
                        val secs = call.argument<Int>("motionSeconds")!!
                        result.success(AlarmScheduler.add(this, time, secs).toMap())
                    }
                    "cancel" -> {
                        AlarmScheduler.cancel(this, call.argument<Int>("id")!!)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: SecurityException) {
                result.error("permission", e.message, null)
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

    override fun onDestroy() {
        RingService.listener = null
        super.onDestroy()
    }
}
