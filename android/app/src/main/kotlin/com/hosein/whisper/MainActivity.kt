package com.hosein.whisper

import android.content.ContentUris
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.util.Size
import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

/**
 * The Flutter engine is kept alive after the screen closes (like the old audio_service setup),
 * so play counting, the widget and the notification heart keep working in the background.
 * The "vespers/media" channel reads songs and album art straight from Android's MediaStore,
 * so the app needs no extra music-query plugin.
 */
class MainActivity : FlutterActivity() {

    companion object {
        private const val ENGINE = "whisper_engine"
    }

    override fun provideFlutterEngine(context: Context): FlutterEngine {
        val cache = FlutterEngineCache.getInstance()
        cache.get(ENGINE)?.let { return it }
        val engine = FlutterEngine(context.applicationContext)
        engine.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
        cache.put(ENGINE, engine)
        return engine
    }

    override fun shouldDestroyEngineWithHost(): Boolean = false


    private val io = Executors.newFixedThreadPool(3)
    private val main = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vespers/media")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // The app sends the signature of the list it already has; when nothing on
                    // the phone changed, the (large) list is not sent again.
                    "songs" -> {
                        val known = call.argument<String>("signature")
                        io.execute {
                            try {
                                val list = querySongs()
                                val signature = "1/${list.size}/${list.hashCode()}"
                                val reply = hashMapOf<String, Any?>(
                                    "signature" to signature,
                                    "songs" to if (signature == known) null else list
                                )
                                main.post { result.success(reply) }
                            } catch (e: Exception) {
                                main.post { result.error("query_failed", e.message, null) }
                            }
                        }
                    }
                    "art" -> {
                        val albumId = (call.argument<Number>("albumId") ?: 0).toLong()
                        val size = (call.argument<Number>("size") ?: 512).toInt()
                        io.execute {
                            val bytes = try { loadArt(albumId, size) } catch (e: Exception) { null }
                            main.post { result.success(bytes) }
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // Home-screen widget: Flutter sends the state, the widget sends button taps back.
        val widget = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "vespers/widget")
        widget.setMethodCallHandler { call, result ->
            when (call.method) {
                "update" -> {
                    VespersWidget.pushState(applicationContext, call.arguments as String)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        VespersWidget.channel = widget

        // Playback (Media3 service, see PlaybackService / PlayerBridge)
        val player = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "whisper/player")
        player.setMethodCallHandler { call, result ->
            PlayerBridge.handle(applicationContext, call.method, call.arguments as? Map<*, *>, result)
        }
        PlayerBridge.channel = player
        PlayerBridge.connect(applicationContext)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        openFromWidget(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        openFromWidget(intent)
    }

    /** Tapping the cover/title or the add button on the widget opens a screen in the app. */
    private fun openFromWidget(intent: Intent?) {
        val open = intent?.getStringExtra(VespersWidget.EXTRA_OPEN) ?: return
        intent.removeExtra(VespersWidget.EXTRA_OPEN)
        main.postDelayed({
            VespersWidget.channel?.invokeMethod("action", hashMapOf("action" to open))
        }, 250)
    }

    private fun querySongs(): List<Map<String, Any?>> {
        val out = ArrayList<Map<String, Any?>>()
        val collection = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.ALBUM_ID,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.DATE_ADDED,
            MediaStore.Audio.Media.TRACK,
            MediaStore.Audio.Media.YEAR
        )
        val selection = "${MediaStore.Audio.Media.IS_MUSIC} != 0"
        val sort = "${MediaStore.Audio.Media.TITLE} COLLATE NOCASE ASC"
        contentResolver.query(collection, projection, selection, null, sort)?.use { c ->
            val idCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val titleCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val artistCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val albumCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val albumIdCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM_ID)
            val durCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val addedCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DATE_ADDED)
            val trackCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.TRACK)
            val yearCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.YEAR)
            while (c.moveToNext()) {
                val id = c.getLong(idCol)
                val duration = c.getLong(durCol)
                if (duration < 20000) continue // skip ringtones and short clips
                out.add(
                    mapOf(
                        "id" to id,
                        "title" to (c.getString(titleCol) ?: "Unknown"),
                        "artist" to (c.getString(artistCol) ?: "Unknown artist"),
                        "album" to (c.getString(albumCol) ?: ""),
                        "albumId" to c.getLong(albumIdCol),
                        "duration" to duration,
                        "dateAdded" to c.getLong(addedCol),
                        "track" to c.getInt(trackCol) % 1000,
                        "year" to c.getInt(yearCol)
                    )
                )
            }
        }
        return out
    }

    private fun loadArt(albumId: Long, size: Int): ByteArray? {
        val bitmap: Bitmap? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val uri = ContentUris.withAppendedId(MediaStore.Audio.Albums.EXTERNAL_CONTENT_URI, albumId)
            contentResolver.loadThumbnail(uri, Size(size, size), null)
        } else {
            val uri = ContentUris.withAppendedId(Uri.parse("content://media/external/audio/albumart"), albumId)
            contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it) }
        }
        if (bitmap == null) return null
        val stream = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.JPEG, 88, stream)
        bitmap.recycle() // free the decoded picture now; only the small JPEG is kept
        return stream.toByteArray()
    }
}
