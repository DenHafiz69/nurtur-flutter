package com.nurtur.nurtur

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.os.PowerManager

/**
 * Fires a high-priority local notification + vibration when the configured
 * nursing feed-side alert duration elapses, even when the screen is off or
 * the app is backgrounded.
 */
class FeedAlertReceiver : BroadcastReceiver() {
    companion object {
        const val ALERT_CHANNEL_ID = "nurtur_feed_alerts"
        const val ALERT_NOTIFICATION_ID = 1002
        const val EXTRA_MINUTES = "minutes"
        const val EXTRA_SIDE = "side"

        fun ensureAlertChannel(context: Context) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                val audioAttrs = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION_EVENT)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
                val channel = NotificationChannel(
                    ALERT_CHANNEL_ID,
                    "Feed Side Alerts",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = "Alerts when it is time to switch nursing sides"
                    enableVibration(true)
                    vibrationPattern = longArrayOf(0L, 400L, 200L, 400L)
                    setSound(soundUri, audioAttrs)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                }
                nm.createNotificationChannel(channel)
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val powerManager = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        val wakeLock = powerManager.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "nurtur:feed_alert_wake_lock",
        )
        wakeLock.acquire(10_000L)
        try {
            ensureAlertChannel(context)

            val minutes = intent.getIntExtra(EXTRA_MINUTES, 10)
            val side = intent.getStringExtra(EXTRA_SIDE) ?: "Left"
            val nextSide = if (side.equals("Left", ignoreCase = true)) "Right" else "Left"

            val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
                ?: Intent(context, MainActivity::class.java)
            launchIntent.addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP,
            )
            val contentPendingIntent = PendingIntent.getActivity(
                context,
                ALERT_NOTIFICATION_ID,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, ALERT_CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
                    .setDefaults(Notification.DEFAULT_ALL)
                    .setPriority(Notification.PRIORITY_HIGH)
            }

            builder
                .setSmallIcon(R.drawable.ic_stat_nurtur)
                .setColor(0xFFB94A3F.toInt())
                .setContentTitle("Time to switch sides")
                .setContentText("You've nursed on $side for $minutes min. Switch to $nextSide when ready.")
                .setCategory(Notification.CATEGORY_ALARM)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setAutoCancel(true)
                .setContentIntent(contentPendingIntent)

            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            try {
                nm.notify(ALERT_NOTIFICATION_ID, builder.build())
            } catch (_: SecurityException) {
                // Notification permission not granted on Android 13+.
            }
        } finally {
            if (wakeLock.isHeld) {
                wakeLock.release()
            }
        }
    }
}
