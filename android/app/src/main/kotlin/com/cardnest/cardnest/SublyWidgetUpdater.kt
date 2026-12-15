package com.cardnest.cardnest

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject

object SublyWidgetUpdater {
    private const val PREFS_NAME = "subly_home_widgets"
    private const val KEY_PAYLOAD = "payload_json"

    fun saveAndRefreshAll(context: Context, data: Map<String, Any>) {
        val obj = JSONObject()
        for ((k, v) in data) {
            when (v) {
                is List<*> -> {
                    val arr = JSONArray()
                    for (entry in v) {
                        if (entry is Map<*, *>) {
                            val itemObj = JSONObject()
                            for ((ik, iv) in entry) {
                                if (ik != null) itemObj.put(ik.toString(), iv)
                            }
                            arr.put(itemObj)
                        }
                    }
                    obj.put(k, arr)
                }
                else -> obj.put(k, v)
            }
        }
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_PAYLOAD, obj.toString())
            .apply()

        refreshAllWidgets(context)
    }

    fun refreshAllWidgets(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val payload = loadPayload(context)

        val compactIds = manager.getAppWidgetIds(
            ComponentName(context, SublyCompactWidgetProvider::class.java)
        )
        updateCompact(context, manager, compactIds, payload)

        val mediumIds = manager.getAppWidgetIds(
            ComponentName(context, SublyMediumWidgetProvider::class.java)
        )
        updateMedium(context, manager, mediumIds, payload)

        val stripIds = manager.getAppWidgetIds(
            ComponentName(context, SublyStripWidgetProvider::class.java)
        )
        updateStrip(context, manager, stripIds, payload)
    }

    fun updateCompact(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        preloaded: JSONObject? = null
    ) {
        val payload = preloaded ?: loadPayload(context)
        for (id in appWidgetIds) {
            try {
                appWidgetManager.updateAppWidget(id, buildCompactViews(context, payload))
            } catch (_: Exception) {
            }
        }
    }

    fun updateMedium(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        preloaded: JSONObject? = null
    ) {
        val payload = preloaded ?: loadPayload(context)
        for (id in appWidgetIds) {
            try {
                appWidgetManager.updateAppWidget(id, buildMediumViews(context, payload))
            } catch (_: Exception) {
            }
        }
    }

    fun updateStrip(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        preloaded: JSONObject? = null
    ) {
        val payload = preloaded ?: loadPayload(context)
        for (id in appWidgetIds) {
            try {
                appWidgetManager.updateAppWidget(id, buildStripViews(context, payload))
            } catch (_: Exception) {
            }
        }
    }

    fun isPinSupported(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return AppWidgetManager.getInstance(context).isRequestPinAppWidgetSupported
    }

    fun requestPinWidget(context: Context, widgetType: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val manager = AppWidgetManager.getInstance(context)
        if (!manager.isRequestPinAppWidgetSupported) return false

        val cls = when (widgetType) {
            "medium" -> SublyMediumWidgetProvider::class.java
            "strip" -> SublyStripWidgetProvider::class.java
            else -> SublyCompactWidgetProvider::class.java
        }
        val provider = ComponentName(context, cls)
        return manager.requestPinAppWidget(provider, null, null)
    }

    private fun loadPayload(context: Context): JSONObject {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_PAYLOAD, null)
        if (raw.isNullOrEmpty()) return JSONObject()
        return try {
            JSONObject(raw)
        } catch (_: Exception) {
            JSONObject()
        }
    }

    private fun launchPendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return PendingIntent.getActivity(
            context,
            2026,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun buildCompactViews(context: Context, data: JSONObject): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_subly_compact)
        views.setOnClickPendingIntent(R.id.widget_root, launchPendingIntent(context))
        views.setTextViewText(R.id.w_title_monthly, data.optString("monthlyTitle", "月度摊销"))
        views.setTextViewText(R.id.w_monthly_amount, data.optString("monthlyAmount", "¥0.00"))
        views.setTextViewText(R.id.w_daily_text, data.optString("dailyText", "打开订记查看详情"))
        views.setTextViewText(R.id.w_count_pill, data.optString("countPill", "0 项"))
        views.setTextViewText(R.id.w_next_line, data.optString("nextLine", "订记 Subly"))
        return views
    }

    private fun buildMediumViews(context: Context, data: JSONObject): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_subly_medium)
        views.setOnClickPendingIntent(R.id.widget_root, launchPendingIntent(context))
        views.setTextViewText(R.id.w_title_monthly, data.optString("monthlyTitle", "月度摊销"))
        views.setTextViewText(R.id.w_monthly_amount, data.optString("monthlyAmount", "¥0.00"))
        views.setTextViewText(R.id.w_daily_text, data.optString("dailyText", "日均 ¥0.00"))
        views.setTextViewText(R.id.w_count_pill, data.optString("countPill", "0 项"))
        views.setTextViewText(R.id.w_upcoming_header, data.optString("upcomingHeader", "近期扣费"))
        views.setTextViewText(R.id.w_empty_hint, data.optString("emptyHint", "暂无近期扣费"))

        val items = data.optJSONArray("upcomingItems") ?: JSONArray()
        val rowIds = intArrayOf(R.id.w_row_1, R.id.w_row_2, R.id.w_row_3)
        val nameIds = intArrayOf(R.id.w_item_1_name, R.id.w_item_2_name, R.id.w_item_3_name)
        val aaIds = intArrayOf(R.id.w_item_1_aa, R.id.w_item_2_aa, R.id.w_item_3_aa)
        val dueIds = intArrayOf(R.id.w_item_1_due, R.id.w_item_2_due, R.id.w_item_3_due)
        val priceIds = intArrayOf(R.id.w_item_1_price, R.id.w_item_2_price, R.id.w_item_3_price)

        if (items.length() == 0) {
            views.setViewVisibility(R.id.w_empty_hint, View.VISIBLE)
            for (r in rowIds) views.setViewVisibility(r, View.GONE)
            return views
        }

        views.setViewVisibility(R.id.w_empty_hint, View.GONE)
        val urgentColor = ContextCompat.getColor(context, R.color.widget_urgent_text)
        val normalColor = ContextCompat.getColor(context, R.color.widget_text_secondary)

        for (i in 0 until 3) {
            if (i < items.length()) {
                val obj = items.optJSONObject(i) ?: JSONObject()
                views.setViewVisibility(rowIds[i], View.VISIBLE)
                views.setTextViewText(nameIds[i], obj.optString("name", ""))
                views.setTextViewText(dueIds[i], obj.optString("due", ""))
                views.setTextViewText(priceIds[i], obj.optString("price", ""))
                views.setTextColor(dueIds[i], if (obj.optBoolean("isUrgent", false)) urgentColor else normalColor)

                val aa = obj.optString("aaLabel", "")
                if (aa.isNotEmpty()) {
                    views.setViewVisibility(aaIds[i], View.VISIBLE)
                    views.setTextViewText(aaIds[i], "AA")
                } else {
                    views.setViewVisibility(aaIds[i], View.GONE)
                }
            } else {
                views.setViewVisibility(rowIds[i], View.GONE)
            }
        }
        return views
    }

    private fun buildStripViews(context: Context, data: JSONObject): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_subly_strip)
        views.setOnClickPendingIntent(R.id.widget_root, launchPendingIntent(context))
        views.setTextViewText(R.id.w_strip_label, data.optString("nextLabel", "下次扣费"))
        views.setTextViewText(R.id.w_strip_name, data.optString("nextName", "订记 Subly"))
        views.setTextViewText(R.id.w_strip_price, data.optString("nextPrice", data.optString("monthlyAmount", "¥0.00")))

        val due = data.optString("nextDue", "")
        if (due.isNotEmpty()) {
            val urgent = data.optBoolean("nextIsUrgent", false)
            if (urgent) {
                views.setViewVisibility(R.id.w_strip_due_normal, View.GONE)
                views.setViewVisibility(R.id.w_strip_due_urgent, View.VISIBLE)
                views.setTextViewText(R.id.w_strip_due_urgent, due)
            } else {
                views.setViewVisibility(R.id.w_strip_due_urgent, View.GONE)
                views.setViewVisibility(R.id.w_strip_due_normal, View.VISIBLE)
                views.setTextViewText(R.id.w_strip_due_normal, due)
            }
        } else {
            views.setViewVisibility(R.id.w_strip_due_normal, View.GONE)
            views.setViewVisibility(R.id.w_strip_due_urgent, View.GONE)
        }

        val aa = data.optString("nextAaLabel", "")
        if (aa.isNotEmpty()) {
            views.setViewVisibility(R.id.w_strip_aa, View.VISIBLE)
            views.setTextViewText(R.id.w_strip_aa, aa)
        } else {
            views.setViewVisibility(R.id.w_strip_aa, View.GONE)
        }

        val monthlyTitle = data.optString("monthlyTitle", "月度摊销")
        val monthlyAmount = data.optString("monthlyAmount", "¥0.00")
        views.setTextViewText(R.id.w_strip_monthly, "$monthlyTitle $monthlyAmount")
        return views
    }
}
