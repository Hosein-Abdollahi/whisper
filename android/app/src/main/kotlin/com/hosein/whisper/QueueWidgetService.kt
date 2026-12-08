package com.hosein.whisper

import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import org.json.JSONArray

/** Feeds the scrolling "current queue" list inside the home-screen widget. */
class QueueWidgetService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory = Factory(applicationContext)

    private class Row(val title: String, val artist: String, val durationMs: Long, val index: Int, val number: Int)

    private class Factory(val ctx: Context) : RemoteViewsFactory {
        private var rows: List<Row> = emptyList()
        private var current = -1

        override fun onCreate() {}
        override fun onDestroy() {}

        override fun onDataSetChanged() {
            val state = VespersWidget.readState(ctx)
            val arr: JSONArray = state?.optJSONArray("queue") ?: JSONArray()
            val out = ArrayList<Row>(arr.length())
            for (i in 0 until arr.length()) {
                val o = arr.optJSONObject(i) ?: continue
                out.add(Row(o.optString("t"), o.optString("a"), o.optLong("d"), o.optInt("i"), o.optInt("n")))
            }
            rows = out
            current = state?.optInt("current", -1) ?: -1
        }

        override fun getCount() = rows.size
        override fun getViewTypeCount() = 2
        override fun getItemId(position: Int) = position.toLong()
        override fun hasStableIds() = false
        override fun getLoadingView(): RemoteViews? = null

        override fun getViewAt(position: Int): RemoteViews {
            val r = rows.getOrNull(position)
                ?: return RemoteViews(ctx.packageName, R.layout.vespers_widget_row)
            val now = position == current
            val v = RemoteViews(ctx.packageName, if (now) R.layout.vespers_widget_row_current else R.layout.vespers_widget_row)
            v.setTextViewText(R.id.row_title, r.title)
            v.setTextViewText(R.id.row_artist, r.artist)
            v.setTextViewText(R.id.row_dur, VespersWidget.time(r.durationMs))
            if (!now) {
                v.setTextViewText(R.id.row_num, VespersWidget.roman(r.number))
                // Songs already played are dimmed.
                val played = current >= 0 && position < current
                v.setTextColor(R.id.row_title, if (played) 0xFF8A7F84.toInt() else 0xFFEADFD0.toInt())
                val sub = if (played) 0xFF6D6267.toInt() else 0xFFA99CA0.toInt()
                v.setTextColor(R.id.row_artist, sub)
                v.setTextColor(R.id.row_num, sub)
                v.setTextColor(R.id.row_dur, sub)
            }
            v.setOnClickFillInIntent(R.id.row_root, Intent().putExtra(VespersWidget.EXTRA_INDEX, r.index))
            return v
        }
    }
}
