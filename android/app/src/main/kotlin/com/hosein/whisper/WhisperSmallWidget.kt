package com.hosein.whisper

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Bundle

/** The small home-screen widget: cover, title, artist and previous / play-pause / next. */
class WhisperSmallWidget : AppWidgetProvider() {

    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, appWidgetIds: IntArray) {
        val state = VespersWidget.readState(ctx)
        for (id in appWidgetIds) mgr.updateAppWidget(id, VespersWidget.buildSmall(ctx, state, id, mgr))
    }

    override fun onAppWidgetOptionsChanged(ctx: Context, mgr: AppWidgetManager, id: Int, newOptions: Bundle) {
        mgr.updateAppWidget(id, VespersWidget.buildSmall(ctx, VespersWidget.readState(ctx), id, mgr))
    }
}
