package com.cardnest.cardnest

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.RectF
import android.graphics.Typeface
import android.os.Build
import android.os.Bundle
import org.json.JSONArray
import java.io.File
import java.io.FileOutputStream
import android.provider.Settings

data class DueAppEntry(
    val iconKey: String,
    val name: String,
    val priceText: String,
    val colorInt: Int
)

object LiveIslandNotificationHelper {
    const val CHANNEL_ID = "subly_live_island"
    const val CHANNEL_NAME = "续费灵动胶囊 · 实时提醒"
    const val CHANNEL_DESC = "续费当天在灵动岛或实时胶囊同屏显示所有待续费应用"
    const val LIVE_ISLAND_NOTIF_ID = 8800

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
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                }
                nm.createNotificationChannel(channel)
            }
        }
    }

    private fun iconsDir(context: Context): File {
        return File(context.filesDir, "live_icons").apply {
            if (!exists()) mkdirs()
        }
    }

    fun saveIconPng(context: Context, iconKey: String, bytes: ByteArray) {
        if (iconKey.isBlank() || bytes.isEmpty()) return
        val safeKey = iconKey.replace(Regex("[^a-zA-Z0-9_\\-]"), "_")
        try {
            val file = File(iconsDir(context), "$safeKey.png")
            FileOutputStream(file).use { it.write(bytes) }
        } catch (_: Exception) {
        }
    }

    private fun parseApps(appsJson: String): List<DueAppEntry> {
        val result = mutableListOf<DueAppEntry>()
        try {
            val arr = JSONArray(appsJson)
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                val iconKey = obj.optString("iconKey", "sub").trim()
                val name = obj.optString("name", "Subscription").trim()
                val priceText = obj.optString("priceText", "").trim()
                val colorInt = obj.optInt("colorInt", 0xFF007AFF.toInt())
                result.add(DueAppEntry(iconKey, name, priceText, colorInt))
            }
        } catch (_: Exception) {
        }
        return result
    }

    private fun roundBitmapCorners(src: Bitmap, sizePx: Int, cornerRadius: Float): Bitmap {
        val out = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(out)
        val scaled = if (src.width == sizePx && src.height == sizePx) {
            src
        } else {
            Bitmap.createScaledBitmap(src, sizePx, sizePx, true)
        }
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        val rect = RectF(0f, 0f, sizePx.toFloat(), sizePx.toFloat())
        canvas.drawRoundRect(rect, cornerRadius, cornerRadius, paint)
        paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
        canvas.drawBitmap(scaled, 0f, 0f, paint)
        if (scaled !== src) scaled.recycle()
        return out
    }

    internal fun loadOrFallbackIcon(context: Context, app: DueAppEntry, sizePx: Int): Bitmap {
        val safeKey = app.iconKey.replace(Regex("[^a-zA-Z0-9_\\-]"), "_")
        val file = File(iconsDir(context), "$safeKey.png")
        val cornerRadius = sizePx * 0.28f
        if (file.exists()) {
            val decoded = BitmapFactory.decodeFile(file.absolutePath)
            if (decoded != null) {
                val rounded = roundBitmapCorners(decoded, sizePx, cornerRadius)
                decoded.recycle()
                return rounded
            }
        }

        // Crisp monogram tile fallback when PNG isn't cached yet
        val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = app.colorInt
            style = Paint.Style.FILL
        }
        canvas.drawRoundRect(
            RectF(0f, 0f, sizePx.toFloat(), sizePx.toFloat()),
            cornerRadius,
            cornerRadius,
            bgPaint
        )
        val initial = app.name.firstOrNull()?.uppercaseChar()?.toString() ?: "S"
        val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            textSize = sizePx * 0.50f
            textAlign = Paint.Align.CENTER
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val fm = textPaint.fontMetrics
        val baseline = (sizePx / 2f) - ((fm.ascent + fm.descent) / 2f)
        canvas.drawText(initial, sizePx / 2f, baseline, textPaint)
        return bmp
    }

    private fun buildCompactIconGrid(context: Context, apps: List<DueAppEntry>): Bitmap {
        if (apps.size == 1) return loadOrFallbackIcon(context, apps.first(), 144)
        val bitmap = Bitmap.createBitmap(144, 144, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        apps.take(4).forEachIndexed { index, app ->
            val x = if (apps.size == 3 && index == 2) 38f else (index % 2) * 76f
            val y = if (apps.size == 2) 38f else (index / 2) * 76f
            canvas.drawBitmap(loadOrFallbackIcon(context, app, 68), x, y, null)
        }
        return bitmap
    }

    fun showLiveIsland(
        context: Context,
        appsJson: String,
        title: String,
        body: String,
        shortChipText: String,
        totalText: String
    ) {
        ensureChannel(context)
        val apps = parseApps(appsJson)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            LIVE_ISLAND_NOTIF_ID,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val dismissIntent = Intent(context, RenewalAlarmReceiver::class.java).apply {
            action = RenewalAlarmReceiver.ACTION_DISMISS_LIVE_ISLAND
        }
        val dismissPi = PendingIntent.getBroadcast(
            context,
            LIVE_ISLAND_NOTIF_ID + 1,
            dismissIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val compactBitmap = buildCompactIconGrid(context, apps)
        val details = apps.joinToString("\n") { "${it.name}   ${it.priceText}" }
        if (Settings.canDrawOverlays(context)) {
            DynamicIslandOverlayController.show(context, apps, totalText)
        } else {
            DynamicIslandOverlayController.dismiss(context)
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        val liveExtras = Bundle().apply {
            putBoolean("android.requestPromotedOngoing", true)
        }

        builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setLargeIcon(compactBitmap)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_EVENT)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(contentIntent)
            .addExtras(liveExtras)
            .setStyle(Notification.BigTextStyle().bigText(details.ifBlank { body }))
            .setDeleteIntent(dismissPi)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val dismissIcon = android.graphics.drawable.Icon.createWithResource(
                context,
                R.mipmap.ic_launcher
            )
            builder.addAction(
                Notification.Action.Builder(dismissIcon, "关闭", dismissPi).build()
            )
        }

        if (shortChipText.isNotBlank()) {
            runCatching {
                builder.javaClass
                    .methods.first { it.name == "setShortCriticalText" &&
                        it.parameterTypes.singleOrNull()?.isAssignableFrom(String::class.java) == true }
                    .invoke(builder, shortChipText)
            }
        }

        val notification = builder.build()
        try {
            nm.notify(LIVE_ISLAND_NOTIF_ID, notification)
        } catch (_: SecurityException) {
            // Overlay and notification permission are independent.
        }
    }

    fun cancelLiveIsland(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        DynamicIslandOverlayController.dismiss(context)
        nm.cancel(LIVE_ISLAND_NOTIF_ID)
    }
}
