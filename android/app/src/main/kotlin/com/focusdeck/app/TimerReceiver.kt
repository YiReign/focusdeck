package com.focusdeck.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.RingtoneManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator

@Suppress("DEPRECATION")
class TimerReceiver : BroadcastReceiver() {
    companion object {
        private const val CHANNEL = "study_timers"
        private const val FLAGS = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_ONE_SHOT
        private val stages = listOf("focus", "rest")
        var foreground = false

        private fun intent(context: Context, stage: String) =
            Intent(context, TimerReceiver::class.java).setAction(stage)

        private fun pending(context: Context, stage: String): PendingIntent? =
            PendingIntent.getBroadcast(
                context, 0, intent(context, stage), FLAGS or PendingIntent.FLAG_NO_CREATE
            )

        fun cancel(context: Context) {
            for (stage in stages) pending(context, stage)?.cancel()
        }

        fun schedule(context: Context, args: Map<*, *>) {
            cancel(context)
            val alarms = context.getSystemService(AlarmManager::class.java) ?: return
            for (stage in stages) {
                val at = (args[stage] as? Number)?.toLong() ?: continue
                if (at <= System.currentTimeMillis()) continue
                val event = intent(context, stage)
                    .putExtra("message", args["${stage}Message"] as String)
                    .putExtra("restEnd", (args["rest"] as Number).toLong())
                val alarm = PendingIntent.getBroadcast(context, 0, event, FLAGS)
                // Never send the student to the special alarm access screen.
                if (Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()) {
                    try {
                        alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, alarm)
                        continue
                    } catch (_: SecurityException) {
                        // Access may have changed since the check.
                    }
                }
                alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, alarm)
            }
        }

        fun elapsed(context: Context, stage: String) {
            val event = pending(context, stage)
            if (!foreground) {
                // If Dart is still awake, deliver an inexact alarm on time.
                // Both paths consume the same one-shot pending intent.
                try {
                    event?.send()
                } catch (_: PendingIntent.CanceledException) {
                    // AlarmManager already delivered it.
                }
                return
            }
            event?.cancel()
            val vibrator = context.getSystemService(Vibrator::class.java)
            if (Build.VERSION.SDK_INT >= 26) {
                vibrator?.vibrate(VibrationEffect.createOneShot(400, VibrationEffect.DEFAULT_AMPLITUDE))
            } else {
                vibrator?.vibrate(400)
            }
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            RingtoneManager.getRingtone(context.applicationContext, uri)?.play()
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (foreground) return
        if (intent.action == "focus" &&
            System.currentTimeMillis() >= intent.getLongExtra("restEnd", 0L)
        ) return
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        if (!manager.areNotificationsEnabled()) return
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, "FocusDeck", NotificationManager.IMPORTANCE_HIGH)
                    .apply { enableVibration(true) }
            )
            Notification.Builder(context, CHANNEL)
        } else {
            Notification.Builder(context)
                .setPriority(Notification.PRIORITY_HIGH)
                .setDefaults(Notification.DEFAULT_ALL)
        }
        val open = Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val notification = builder
            .setSmallIcon(R.drawable.ic_timer)
            .setContentTitle("FocusDeck")
            .setContentText(intent.getStringExtra("message"))
            .setContentIntent(PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE))
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_ALARM)
            .build()
        try {
            manager.notify(710, notification)
        } catch (_: SecurityException) {
            // Notifications were disabled while the alarm was firing.
        }
    }
}
