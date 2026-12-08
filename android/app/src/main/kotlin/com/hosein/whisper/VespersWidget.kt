package com.hosein.whisper

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.text.TextPaint
import android.text.TextUtils
import android.util.Size
import android.widget.RemoteViews
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.util.concurrent.Executors

/**
 * The home-screen widget: cover, title, artist, controls and the current queue.
 *
 * The Flutter side pushes the state over the "vespers/widget" channel ("update" for the song,
 * play state and queue). Button taps come back here as
 * broadcasts and are passed on to Flutter as "action" calls. If the app isn't running,
 * taps open the app instead.
 */
class VespersWidget : AppWidgetProvider() {

    companion object {
        const val PREFS = "vespers_widget"
        const val KEY_STATE = "state"

        const val ACTION_PLAY = "com.hosein.whisper.widget.PLAY"
        const val ACTION_NEXT = "com.hosein.whisper.widget.NEXT"
        const val ACTION_PREV = "com.hosein.whisper.widget.PREV"
        const val ACTION_LIKE = "com.hosein.whisper.widget.LIKE"
        const val ACTION_ITEM = "com.hosein.whisper.widget.ITEM"
        const val EXTRA_INDEX = "index"
        const val EXTRA_OPEN = "whisper_open"

        /** Set by MainActivity while the Flutter engine is alive. */
        @Volatile
        var channel: MethodChannel? = null

        private val main = Handler(Looper.getMainLooper())
        private val io = Executors.newSingleThreadExecutor()

        private var artAlbumId: Long = -1
        private var artBitmap: Bitmap? = null
        private var blackletter: Typeface? = null
        private var serif: Typeface? = null

        fun ids(ctx: Context): IntArray =
            AppWidgetManager.getInstance(ctx).getAppWidgetIds(ComponentName(ctx, VespersWidget::class.java))

        fun smallIds(ctx: Context): IntArray =
            AppWidgetManager.getInstance(ctx).getAppWidgetIds(ComponentName(ctx, WhisperSmallWidget::class.java))

        fun readState(ctx: Context): JSONObject? = try {
            ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY_STATE, null)?.let { JSONObject(it) }
        } catch (e: Exception) {
            null
        }

        /** Full update from Flutter: song, buttons and queue. */
        fun pushState(ctx: Context, json: String) {
            ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY_STATE, json).apply()
            io.execute {
                val state = try { JSONObject(json) } catch (e: Exception) { null }
                val mgr = AppWidgetManager.getInstance(ctx)
                for (id in smallIds(ctx)) mgr.updateAppWidget(id, buildSmall(ctx, state, id, mgr))
                val ids = ids(ctx)
                if (ids.isEmpty()) return@execute
                for (id in ids) mgr.updateAppWidget(id, build(ctx, state, id, mgr))
                @Suppress("DEPRECATION")
                mgr.notifyAppWidgetViewDataChanged(ids, R.id.queue_list)
            }
        }

        fun time(ms: Long): String {
            val s = (ms / 1000L).coerceAtLeast(0L)
            return if (s >= 3600) "%d:%02d:%02d".format(s / 3600, (s / 60) % 60, s % 60)
            else "%d:%02d".format(s / 60, s % 60)
        }

        fun roman(n: Int): String {
            if (n <= 0) return "·"
            val vals = intArrayOf(1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1)
            val syms = arrayOf("M", "CM", "D", "CD", "C", "XC", "L", "XL", "X", "IX", "V", "IV", "I")
            var x = n
            val b = StringBuilder()
            for (i in vals.indices) while (x >= vals[i]) { b.append(syms[i]); x -= vals[i] }
            return b.toString()
        }

        private fun pending(ctx: Context, action: String, code: Int): PendingIntent {
            val i = Intent(ctx, VespersWidget::class.java).setAction(action)
            return PendingIntent.getBroadcast(ctx, code, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }

        private fun openApp(ctx: Context, open: String?, code: Int): PendingIntent {
            val i = Intent(ctx, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            if (open != null) i.putExtra(EXTRA_OPEN, open)
            return PendingIntent.getActivity(ctx, code, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }

        private fun isLive(state: JSONObject?) = state != null && (channel != null || PlayerBridge.controller != null)

        /**
         * Cover, title, artist and previous / play-pause / next: the part both widgets share.
         * [usedDp] is the width taken by everything in the row except the title.
         */
        private fun fillCommon(
            ctx: Context, v: RemoteViews, state: JSONObject?, widgetId: Int, mgr: AppWidgetManager,
            usedDp: Int, titleSp: Float
        ) {
            val live = isLive(state)
            val title = state?.optString("title")?.takeIf { it.isNotEmpty() } ?: "Whisper"
            val artist = state?.optString("artist")?.takeIf { it.isNotEmpty() } ?: "Nothing playing"
            v.setTextViewText(R.id.artist, artist)

            // Title in blackletter, drawn as a picture because widgets can't use that font directly.
            val opts = mgr.getAppWidgetOptions(widgetId)
            val widthDp = opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0).takeIf { it > 0 } ?: 320
            val density = ctx.resources.displayMetrics.density
            val titleWidth = ((widthDp - usedDp) * density).toInt().coerceAtLeast(60)
            renderTitle(ctx, title, titleWidth, titleSp)?.let { v.setImageViewBitmap(R.id.title_img, it) }
            v.setContentDescription(R.id.title_img, title)

            // Cover
            val albumId = state?.optLong("albumId", -1L) ?: -1L
            val art = if (albumId >= 0L) cover(ctx, albumId) else null
            if (art != null) v.setImageViewBitmap(R.id.cover, art) else v.setImageViewResource(R.id.cover, R.mipmap.ic_launcher)

            val playing = state?.optBoolean("playing") ?: false
            v.setImageViewResource(R.id.btn_play, if (playing) R.drawable.wg_pause else R.drawable.wg_play)

            val open = openApp(ctx, null, 10)
            v.setOnClickPendingIntent(R.id.cover_box, openApp(ctx, "nowPlaying", 11))
            v.setOnClickPendingIntent(R.id.title_box, openApp(ctx, "nowPlaying", 11))
            v.setOnClickPendingIntent(R.id.btn_play, if (live) pending(ctx, ACTION_PLAY, 1) else open)
            v.setOnClickPendingIntent(R.id.btn_next, if (live) pending(ctx, ACTION_NEXT, 2) else open)
            v.setOnClickPendingIntent(R.id.btn_prev, if (live) pending(ctx, ACTION_PREV, 3) else open)
        }

        /** The small widget: cover, title, artist, previous / play-pause / next. */
        fun buildSmall(ctx: Context, state: JSONObject?, widgetId: Int, mgr: AppWidgetManager): RemoteViews {
            val v = RemoteViews(ctx.packageName, R.layout.vespers_widget_small)
            fillCommon(ctx, v, state, widgetId, mgr, usedDp = 8 + 24 + 62 + 12 + 34 + 52 + 34 + 4, titleSp = 21f)
            return v
        }

        fun build(ctx: Context, state: JSONObject?, widgetId: Int, mgr: AppWidgetManager): RemoteViews {
            val v = RemoteViews(ctx.packageName, R.layout.vespers_widget)
            val live = isLive(state)
            fillCommon(ctx, v, state, widgetId, mgr, usedDp = 8 + 26 + 64 + 14, titleSp = 24f)
            val open = openApp(ctx, null, 10)

            val liked = state?.optBoolean("liked") ?: false
            v.setImageViewResource(R.id.btn_like, if (liked) R.drawable.wg_heart_filled else R.drawable.wg_heart)

            val total = state?.optInt("total") ?: 0
            val number = state?.optInt("number") ?: 0
            v.setTextViewText(
                R.id.queue_label,
                if (total > 0) "CURRENT QUEUE · ${roman(number)} / ${roman(total)}" else "CURRENT QUEUE"
            )

            v.setOnClickPendingIntent(R.id.btn_add, openApp(ctx, "addToPlaylist", 12))
            v.setOnClickPendingIntent(R.id.btn_like, if (live) pending(ctx, ACTION_LIKE, 4) else open)

            // Queue list
            val svc = Intent(ctx, QueueWidgetService::class.java)
                .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId)
            svc.data = Uri.parse(svc.toUri(Intent.URI_INTENT_SCHEME))
            @Suppress("DEPRECATION")
            v.setRemoteAdapter(R.id.queue_list, svc)
            v.setEmptyView(R.id.queue_list, R.id.queue_empty)
            val itemTemplate = if (live) {
                val i = Intent(ctx, VespersWidget::class.java).setAction(ACTION_ITEM)
                val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                    (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0)
                PendingIntent.getBroadcast(ctx, 5, i, flags)
            } else open
            v.setPendingIntentTemplate(R.id.queue_list, itemTemplate)
            val current = state?.optInt("current", -1) ?: -1
            if (current >= 0) v.setScrollPosition(R.id.queue_list, (current - 1).coerceAtLeast(0))
            return v
        }

        private fun typeface(ctx: Context, file: String): Typeface? = try {
            Typeface.createFromAsset(ctx.assets, "flutter_assets/assets/fonts/$file")
        } catch (e: Exception) {
            null
        }

        /** Blackletter if it fits on one line, otherwise the serif font, shortened with "…". */
        private fun renderTitle(ctx: Context, title: String, widthPx: Int, sizeSp: Float): Bitmap? {
            val d = ctx.resources.displayMetrics.scaledDensity
            if (blackletter == null) blackletter = typeface(ctx, "UnifrakturMaguntia.ttf")
            if (serif == null) serif = typeface(ctx, "Cormorant-SemiBold.ttf")
            val paint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#F2ECE2")
                typeface = blackletter ?: Typeface.SERIF
                textSize = sizeSp * d
            }
            var text: CharSequence = title
            if (paint.measureText(title) > widthPx) {
                paint.typeface = serif ?: Typeface.SERIF
                paint.textSize = sizeSp * 0.8f * d
                text = TextUtils.ellipsize(title, paint, widthPx.toFloat(), TextUtils.TruncateAt.END)
            }
            val fm = paint.fontMetrics
            val w = paint.measureText(text, 0, text.length).toInt().coerceIn(1, widthPx)
            val h = (fm.descent - fm.ascent).toInt() + 2
            return try {
                val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
                Canvas(bmp).drawText(text, 0, text.length, 0f, -fm.ascent, paint)
                bmp
            } catch (e: Exception) {
                null
            }
        }

        private fun cover(ctx: Context, albumId: Long): Bitmap? {
            if (albumId == artAlbumId && artBitmap != null) return artBitmap
            val size = 192
            val bmp: Bitmap? = try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    val uri = ContentUris.withAppendedId(MediaStore.Audio.Albums.EXTERNAL_CONTENT_URI, albumId)
                    ctx.contentResolver.loadThumbnail(uri, Size(size, size), null)
                } else {
                    val uri = ContentUris.withAppendedId(Uri.parse("content://media/external/audio/albumart"), albumId)
                    ctx.contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it) }
                        ?.let { Bitmap.createScaledBitmap(it, size, size, true) }
                }
            } catch (e: Exception) {
                null
            }
            artAlbumId = albumId
            artBitmap = bmp
            return bmp
        }
    }

    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, appWidgetIds: IntArray) {
        val state = readState(ctx)
        for (id in appWidgetIds) mgr.updateAppWidget(id, build(ctx, state, id, mgr))
    }

    override fun onAppWidgetOptionsChanged(ctx: Context, mgr: AppWidgetManager, id: Int, newOptions: android.os.Bundle) {
        mgr.updateAppWidget(id, build(ctx, readState(ctx), id, mgr))
    }

    override fun onReceive(ctx: Context, intent: Intent) {
        super.onReceive(ctx, intent)
        val action = when (intent.action) {
            ACTION_PLAY -> "playPause"
            ACTION_NEXT -> "next"
            ACTION_PREV -> "previous"
            ACTION_LIKE -> "like"
            ACTION_ITEM -> "skipTo"
            else -> return
        }
        // Play / pause / next / previous / tapping a song go straight to the player.
        if (PlayerBridge.widgetAction(action, intent.getIntExtra(EXTRA_INDEX, -1))) return
        val ch = channel
        if (ch == null) {
            // The app was closed since the widget was drawn: redraw so taps open it.
            onUpdate(ctx, AppWidgetManager.getInstance(ctx), ids(ctx))
            val mgr = AppWidgetManager.getInstance(ctx)
            for (id in smallIds(ctx)) mgr.updateAppWidget(id, buildSmall(ctx, readState(ctx), id, mgr))
            try {
                ctx.startActivity(
                    Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                )
            } catch (e: Exception) {
            }
            return
        }
        val args = hashMapOf<String, Any>("action" to action)
        if (action == "skipTo") args["index"] = intent.getIntExtra(EXTRA_INDEX, -1)
        main.post { ch.invokeMethod("action", args) }
    }
}
