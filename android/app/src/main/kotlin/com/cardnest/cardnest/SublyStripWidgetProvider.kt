package com.cardnest.cardnest

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context

class SublyStripWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        SublyWidgetUpdater.updateStrip(context, appWidgetManager, appWidgetIds)
    }
}
