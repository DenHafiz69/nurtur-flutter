package com.nurtur.nurtur

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.nurtur.nurtur/platform"
        private const val TIMER_CHANNEL_ID = "nurtur_live_timers"
        private const val TIMER_NOTIFICATION_ID = 1001
        private const val FEED_ALERT_REQUEST_CODE = 2001
        private const val REQ_POST_NOTIFICATIONS = 3001
        private const val WIDGET_PREFS = "nurtur_widget_snapshot"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ensureNotificationChannel()
        FeedAlertReceiver.ensureAlertChannel(this)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateLiveTimer" -> {
                        val title = call.argument<String>("title") ?: "Nurtur timer"
                        val subtitle = call.argument<String>("subtitle") ?: ""
                        val startedAtMs = call.argument<Number>("startedAtEpochMs")?.toLong()
                            ?: System.currentTimeMillis()
                        ensureNotificationPermission()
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
                    "scheduleFeedAlert" -> {
                        val fireAtMs = call.argument<Number>("fireAtEpochMs")?.toLong() ?: 0L
                        val minutes = call.argument<Number>("minutes")?.toInt() ?: 10
                        val side = call.argument<String>("side") ?: "Left"
                        ensureNotificationPermission()
                        scheduleFeedAlertAlarm(fireAtMs, minutes, side)
                        result.success(null)
                    }
                    "cancelFeedAlert" -> {
                        cancelFeedAlertAlarm()
                        result.success(null)
                    }
                    "getAlertPermissionStatus" -> {
                        result.success(
                            mapOf(
                                "notificationsGranted" to hasNotificationPermission(),
                                "exactAlarmsGranted" to canScheduleExactAlarms(),
                            ),
                        )
                    }
                    "requestAlertPermissions" -> {
                        if (!hasNotificationPermission()) {
                            ensureNotificationPermission()
                        } else if (!canScheduleExactAlarms() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                                data = Uri.parse("package:$packageName")
                            }
                            try {
                                startActivity(intent)
                            } catch (_: Exception) {
                                // Some ROMs may not expose this settings screen.
                            }
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasNotificationPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    private fun ensureNotificationPermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && !hasNotificationPermission()) {
            requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                REQ_POST_NOTIFICATIONS,
            )
        }
    }

    private fun canScheduleExactAlarms(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
            alarmManager.canScheduleExactAlarms()
        } else {
            true
        }
    }

    private fun buildFeedAlertPendingIntent(minutes: Int, side: String): PendingIntent {
        val intent = Intent(this, FeedAlertReceiver::class.java).apply {
            putExtra(FeedAlertReceiver.EXTRA_MINUTES, minutes)
            putExtra(FeedAlertReceiver.EXTRA_SIDE, side)
        }
        return PendingIntent.getBroadcast(
            this,
            FEED_ALERT_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun scheduleFeedAlertAlarm(fireAtMs: Long, minutes: Int, side: String) {
        cancelFeedAlertAlarm()
        if (fireAtMs <= System.currentTimeMillis() || minutes <= 0) {
            return
        }
        FeedAlertReceiver.ensureAlertChannel(this)

        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pendingIntent = buildFeedAlertPendingIntent(minutes, side)

        val launchIntent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        val showIntent = PendingIntent.getActivity(
            this,
            FEED_ALERT_REQUEST_CODE + 1,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                if (alarmManager.canScheduleExactAlarms()) {
                    // setAlarmClock wakes the device reliably even in Doze mode with screen off.
                    alarmManager.setAlarmClock(
                        AlarmManager.AlarmClockInfo(fireAtMs, showIntent),
                        pendingIntent,
                    )
                } else {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        fireAtMs,
                        pendingIntent,
                    )
                }
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setAlarmClock(
                    AlarmManager.AlarmClockInfo(fireAtMs, showIntent),
                    pendingIntent,
                )
            } else {
                alarmManager.setExact(
                    AlarmManager.RTC_WAKEUP,
                    fireAtMs,
                    pendingIntent,
                )
            }
        } catch (_: SecurityException) {
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                fireAtMs,
                pendingIntent,
            )
        }
    }

    private fun cancelFeedAlertAlarm() {
        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pendingIntent = buildFeedAlertPendingIntent(0, "")
        alarmManager.cancel(pendingIntent)
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(FeedAlertReceiver.ALERT_NOTIFICATION_ID)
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
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
            ?: Intent(this, MainActivity::class.java)
        launchIntent.addFlags(
            Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP,
        )
        val contentPendingIntent = PendingIntent.getActivity(
            this,
            TIMER_NOTIFICATION_ID,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, TIMER_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        builder
            .setSmallIcon(R.drawable.ic_stat_nurtur)
            .setColor(0xFFB94A3F.toInt())
            .setContentTitle(title)
            .setContentText(subtitle)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setWhen(startedAtMs)
            .setUsesChronometer(true)
            .setContentIntent(contentPendingIntent)
        try {
            nm.notify(TIMER_NOTIFICATION_ID, builder.build())
        } catch (_: SecurityException) {
            // Notification permission not yet granted on Android 13+; non-fatal.
        }
    }
}
