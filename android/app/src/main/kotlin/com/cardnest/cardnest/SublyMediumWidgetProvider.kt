package com.cardnest.cardnest

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context

class SublyMediumWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        SublyWidgetUpdater.updateMedium(context, appWidgetManager, appWidgetIds)
    }
}
