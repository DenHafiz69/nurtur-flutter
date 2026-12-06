package com.nurtur.nurtur

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.nurtur.nurtur/platform"
        private const val TIMER_CHANNEL_ID = "nurtur_live_timers"
        private const val TIMER_NOTIFICATION_ID = 1001
        private const val WIDGET_PREFS = "nurtur_widget_snapshot"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ensureNotificationChannel()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateLiveTimer" -> {
                        val title = call.argument<String>("title") ?: "Nurtur timer"
                        val subtitle = call.argument<String>("subtitle") ?: ""
                        val startedAtMs = call.argument<Number>("startedAtEpochMs")?.toLong()
                            ?: System.currentTimeMillis()
                        postChronometerNotification(title, subtitle, startedAtMs)
                        result.success(null)
                    }
                    "clearLiveTimer" -> {
                        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        nm.cancel(TIMER_NOTIFICATION_ID)
                        result.success(null)
                    }
                    "updateWidgetSnapshot" -> {
                        val prefs = getSharedPreferences(WIDGET_PREFS, Context.MODE_PRIVATE)
                        prefs.edit()
                            .putString("nextSide", call.argument<String>("nextSide") ?: "Left")
                            .putString("lastFeedLabel", call.argument<String>("lastFeedLabel") ?: "")
                            .putString("lastWetLabel", call.argument<String>("lastWetLabel") ?: "")
                            .putString("sleepLabel", call.argument<String>("sleepLabel") ?: "")
                            .putLong(
                                "updatedAtEpochMs",
                                call.argument<Number>("updatedAtEpochMs")?.toLong() ?: 0L,
                            )
                            .apply()
                        result.success(null)
                    }
                    "scheduleFeedAlert", "cancelFeedAlert" -> {
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channel = NotificationChannel(
                TIMER_CHANNEL_ID,
                "Active Timers",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Ongoing nursing and sleep chronometer timers"
            }
            nm.createNotificationChannel(channel)
        }
    }

    private fun postChronometerNotification(title: String, subtitle: String, startedAtMs: Long) {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, TIMER_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(subtitle)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setWhen(startedAtMs)
            .setUsesChronometer(true)
        try {
            nm.notify(TIMER_NOTIFICATION_ID, builder.build())
        } catch (_: SecurityException) {
            // Notification permission not yet granted on Android 13+; non-fatal.
        }
    }
}
