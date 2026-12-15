package com.cardnest.cardnest

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

class RenewalAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_DISMISS_LIVE_ISLAND) {
            LiveIslandNotificationHelper.cancelLiveIsland(context)
            return
        }
        val id = intent.getIntExtra(EXTRA_ID, 1000)
        val title = intent.getStringExtra(EXTRA_TITLE) ?: "订阅续费提醒"
        val body = intent.getStringExtra(EXTRA_BODY) ?: ""
        val isLiveIsland = intent.getBooleanExtra(EXTRA_IS_LIVE_ISLAND, false)
        if (isLiveIsland) {
            val appsJson = intent.getStringExtra(EXTRA_APPS_JSON) ?: "[]"
            val shortChip = intent.getStringExtra(EXTRA_SHORT_CHIP) ?: "今日续费"
            val totalText = intent.getStringExtra(EXTRA_TOTAL_TEXT) ?: ""
            LiveIslandNotificationHelper.showLiveIsland(
                context = context,
                appsJson = appsJson,
                title = title,
                body = body,
                shortChipText = shortChip,
                totalText = totalText
            )
            return
        }
        showNotification(context, id, title, body)
    }

    companion object {
        const val ACTION_DISMISS_LIVE_ISLAND = "com.cardnest.cardnest.ACTION_DISMISS_LIVE_ISLAND"
        const val CHANNEL_ID = "cardnest_renewals"
        const val CHANNEL_NAME = "订阅续费提醒"
        const val CHANNEL_DESC = "提前提醒即将到期的订阅扣费与试用期结束"
        const val EXTRA_ID = "id"
        const val EXTRA_TITLE = "title"
        const val EXTRA_BODY = "body"
        const val EXTRA_IS_LIVE_ISLAND = "isLiveIsland"
        const val EXTRA_APPS_JSON = "appsJson"
        const val EXTRA_SHORT_CHIP = "shortChip"
        const val EXTRA_TOTAL_TEXT = "totalText"

        fun ensureChannel(context: Context) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                if (nm.getNotificationChannel(CHANNEL_ID) == null) {
                    val channel = NotificationChannel(
                        CHANNEL_ID,
                        CHANNEL_NAME,
                        NotificationManager.IMPORTANCE_HIGH
                    ).apply {
                        description = CHANNEL_DESC
                    }
                    nm.createNotificationChannel(channel)
                }
            }
        }

        fun showNotification(context: Context, id: Int, title: String, body: String) {
            ensureChannel(context)
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val contentIntent = PendingIntent.getActivity(
                context,
                id,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }

            val notification = builder
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(Notification.BigTextStyle().bigText(body))
                .setAutoCancel(true)
                .setContentIntent(contentIntent)
                .build()

            nm.notify(id, notification)
        }
    }
}
