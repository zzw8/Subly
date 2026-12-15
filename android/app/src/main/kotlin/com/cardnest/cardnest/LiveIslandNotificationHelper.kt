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
import kotlin.math.ceil
import kotlin.math.min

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
    const val ACTION_DISMISS_LIVE_ISLAND = "com.cardnest.cardnest.ACTION_DISMISS_LIVE_ISLAND"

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

    private fun loadOrFallbackIcon(context: Context, app: DueAppEntry, sizePx: Int): Bitmap {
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

    private fun buildCompactIconGrid(context: Context, apps: List<DueAppEntry>, sizePx: Int = 144): Bitmap {
        val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#14161D")
            style = Paint.Style.FILL
        }
        canvas.drawRoundRect(
            RectF(0f, 0f, sizePx.toFloat(), sizePx.toFloat()),
            sizePx * 0.24f,
            sizePx * 0.24f,
            bgPaint
        )

        if (apps.isEmpty()) return bmp

        val n = apps.size
        val (cols, iconSize, gap) = when {
            n == 1 -> Triple(1, 116, 0)
            n == 2 -> Triple(2, 58, 8)
            n in 3..4 -> Triple(2, 56, 6)
            n in 5..6 -> Triple(3, 38, 5)
            n in 7..9 -> Triple(3, 38, 4)
            else -> Triple(4, 29, 3)
        }
        val visible = if (n > 16) apps.take(15) else apps.take(16)
        val rows = ceil(visible.size.toDouble() / cols).toInt().coerceAtLeast(1)
        val totalH = rows * iconSize + (rows - 1) * gap
        val startY = (sizePx - totalH) / 2f

        for (r in 0 until rows) {
            val rowStart = r * cols
            val rowEnd = min(rowStart + cols, visible.size)
            val rowCount = rowEnd - rowStart
            val rowW = rowCount * iconSize + (rowCount - 1) * gap
            val startX = (sizePx - rowW) / 2f
            val y = startY + r * (iconSize + gap)

            for (c in 0 until rowCount) {
                val idx = rowStart + c
                val x = startX + c * (iconSize + gap)
                val iconBmp = loadOrFallbackIcon(context, visible[idx], iconSize)
                canvas.drawBitmap(iconBmp, x, y, null)
                iconBmp.recycle()
            }
        }

        if (n > 16) {
            // Draw "+N" badge in the 16th slot
            val slotX = (sizePx - (4 * iconSize + 3 * gap)) / 2f + 3 * (iconSize + gap)
            val slotY = startY + 3 * (iconSize + gap)
            val badgePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#2E3342")
            }
            canvas.drawRoundRect(
                RectF(slotX, slotY, slotX + iconSize, slotY + iconSize),
                iconSize * 0.28f,
                iconSize * 0.28f,
                badgePaint
            )
            val txtPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.WHITE
                textSize = iconSize * 0.42f
                textAlign = Paint.Align.CENTER
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            }
            val fm = txtPaint.fontMetrics
            canvas.drawText(
                "+${n - 15}",
                slotX + iconSize / 2f,
                slotY + iconSize / 2f - (fm.ascent + fm.descent) / 2f,
                txtPaint
            )
        }
        return bmp
    }

    private fun buildExpandedIslandBitmap(
        context: Context,
        apps: List<DueAppEntry>,
        totalText: String,
        widthPx: Int = 960,
        heightPx: Int = 300
    ): Bitmap {
        val bmp = Bitmap.createBitmap(widthPx, heightPx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)

        val cardRect = RectF(8f, 8f, widthPx - 8f, heightPx - 8f)
        val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#12141A")
            style = Paint.Style.FILL
        }
        canvas.drawRoundRect(cardRect, 48f, 48f, bgPaint)

        val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#2A2E3B")
            style = Paint.Style.STROKE
            strokeWidth = 2.5f
        }
        canvas.drawRoundRect(cardRect, 48f, 48f, strokePaint)

        // Header bar inside pill
        val dotPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#34C759")
        }
        canvas.drawCircle(52f, 56f, 8f, dotPaint)

        val headerPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#E5E7EB")
            textSize = 28f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        canvas.drawText("今日待续费 · ${apps.size} 项应用", 74f, 66f, headerPaint)

        if (totalText.isNotBlank()) {
            val totalPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#FFFFFF")
                textSize = 27f
                textAlign = Paint.Align.RIGHT
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            }
            val pillW = totalPaint.measureText(totalText) + 40f
            val pillRect = RectF(widthPx - 40f - pillW, 30f, widthPx - 40f, 78f)
            val pillBg = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#232836")
            }
            canvas.drawRoundRect(pillRect, 22f, 22f, pillBg)
            canvas.drawText(totalText, widthPx - 60f, 64f, totalPaint)
        }

        if (apps.isEmpty()) return bmp

        // Dock area: y = 94 .. 278 (height ~ 184)
        val dockApps = apps.take(24)
        val n = dockApps.size
        val (cols, iconSize, hGap, vGap, showLabel) = when {
            n == 1 -> Tuple5(1, 96, 20, 0, true)
            n in 2..3 -> Tuple5(n, 82, 46, 0, true)
            n in 4..5 -> Tuple5(n, 68, 30, 0, true)
            n in 6..8 -> Tuple5(n, 56, 20, 0, true)
            n in 9..12 -> Tuple5(6, 48, 22, 18, false)
            else -> Tuple5(8, 38, 16, 14, false)
        }

        val rows = ceil(dockApps.size.toDouble() / cols).toInt().coerceAtLeast(1)
        val labelExtra = if (showLabel) 28 else 0
        val rowUnitH = iconSize + labelExtra
        val totalGridH = rows * rowUnitH + (rows - 1) * vGap
        val dockTop = 94f + ((heightPx - 20f - 94f) - totalGridH) / 2f

        val labelPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#A1A8B8")
            textSize = if (n <= 5) 20f else 17f
            textAlign = Paint.Align.CENTER
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.NORMAL)
        }

        for (r in 0 until rows) {
            val rowStart = r * cols
            val rowEnd = min(rowStart + cols, dockApps.size)
            val rowCount = rowEnd - rowStart
            val slotW = if (n == 1) 360 else (iconSize + hGap)
            val rowW = if (n == 1) iconSize else (rowCount * iconSize + (rowCount - 1) * hGap)
            val startX = if (n == 1) 120f else (widthPx - rowW) / 2f
            val y = dockTop + r * (rowUnitH + vGap)

            for (c in 0 until rowCount) {
                val app = dockApps[rowStart + c]
                val x = if (n == 1) startX else startX + c * slotW
                val iconBmp = loadOrFallbackIcon(context, app, iconSize)
                canvas.drawBitmap(iconBmp, x, y, null)
                iconBmp.recycle()

                if (n == 1) {
                    val titlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                        color = Color.WHITE
                        textSize = 32f
                        typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                    }
                    val pricePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                        color = Color.parseColor("#34C759")
                        textSize = 26f
                        typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                    }
                    canvas.drawText(app.name, x + iconSize + 28f, y + 40f, titlePaint)
                    if (app.priceText.isNotBlank()) {
                        canvas.drawText(app.priceText, x + iconSize + 28f, y + 80f, pricePaint)
                    }
                } else if (showLabel) {
                    val maxChars = if (n <= 4) 10 else 6
                    val shortName = if (app.name.length > maxChars) {
                        app.name.take(maxChars - 1) + "…"
                    } else {
                        app.name
                    }
                    canvas.drawText(
                        shortName,
                        x + iconSize / 2f,
                        y + iconSize + 24f,
                        labelPaint
                    )
                }
            }
        }
        return bmp
    }

    private data class Tuple5<A, B, C, D, E>(
        val first: A,
        val second: B,
        val third: C,
        val fourth: D,
        val fifth: E
    )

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
            action = ACTION_DISMISS_LIVE_ISLAND
        }
        val dismissPi = PendingIntent.getBroadcast(
            context,
            LIVE_ISLAND_NOTIF_ID + 1,
            dismissIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val compactBitmap = buildCompactIconGrid(context, apps)
        val expandedBitmap = buildExpandedIslandBitmap(context, apps, totalText)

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
            .setStyle(
                Notification.BigPictureStyle()
                    .bigPicture(expandedBitmap)
                    .bigLargeIcon(null as Bitmap?)
                    .setSummaryText(body)
            )

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val dismissIcon = android.graphics.drawable.Icon.createWithResource(
                context,
                R.mipmap.ic_launcher
            )
            builder.addAction(
                Notification.Action.Builder(dismissIcon, "关闭胶囊", dismissPi).build()
            )
        }

        if (shortChipText.isNotBlank()) {
            runCatching {
                builder.javaClass
                    .getMethod("setShortCriticalText", CharSequence::class.java)
                    .invoke(builder, shortChipText)
            }
        }

        val notification = builder.build()
        nm.notify(LIVE_ISLAND_NOTIF_ID, notification)
    }

    fun cancelLiveIsland(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(LIVE_ISLAND_NOTIF_ID)
    }
}
