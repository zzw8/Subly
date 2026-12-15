package com.cardnest.cardnest

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context

class SublyCompactWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        SublyWidgetUpdater.updateCompact(context, appWidgetManager, appWidgetIds)
    }
}
