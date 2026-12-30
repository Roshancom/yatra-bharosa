package com.yatrabharosa.yatra_bharosa

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Runs after the phone restarts. If a trip was being recorded when it went
 * down, posts a notification that reopens the app to continue recording.
 *
 * Android 14+ does not allow a location foreground service to start from
 * BOOT_COMPLETED without background-location permission, which this app does
 * not request, so recording cannot restart on its own. Opening the app
 * resumes it in a new route segment (TripTrackingCoordinator.reconcile).
 *
 * The flag is written from Dart by ForegroundTrackingService through
 * flutter_foreground_task's saveData, which uses the legacy
 * shared_preferences file and key prefix read below.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED) return

        val prefs = context.getSharedPreferences(PREFS_FILE, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_ACTIVE, false)) return
        val title = prefs.getString(KEY_TITLE, null)

        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "Trip reminders",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply { description = "Reminds you to continue a trip after a restart." },
            )
        }

        val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?.apply { flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP }
            ?: return
        val pending = PendingIntent.getActivity(
            context,
            0,
            launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            android.app.Notification.Builder(context, CHANNEL_ID)
        } else {
            android.app.Notification.Builder(context)
        }
        val notification = builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Trip recording stopped by restart")
            .setContentText(
                if (title != null) "Tap to continue recording $title" else "Tap to continue recording your trip",
            )
            .setContentIntent(pending)
            .setAutoCancel(true)
            .build()
        // Without notification permission (Android 13+) this is silently dropped;
        // the trip still resumes the next time the app is opened.
        manager.notify(NOTIFICATION_ID, notification)
    }

    private companion object {
        const val PREFS_FILE = "FlutterSharedPreferences"
        const val PREFIX = "flutter.com.pravera.flutter_foreground_task.prefs."
        const val KEY_ACTIVE = PREFIX + "yb_tracking_active"
        const val KEY_TITLE = PREFIX + "yb_tracking_title"
        const val CHANNEL_ID = "trip_reminders"
        const val NOTIFICATION_ID = 4108
    }
}
