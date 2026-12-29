package com.hosein.whisper

import android.content.ComponentName
import android.content.ContentUris
import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.session.MediaController
import androidx.media3.session.SessionToken
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executor

/**
 * Connects Flutter to the PlaybackService through a Media3 MediaController (what Lotus's
 * screens use too). Flutter sends commands on the "whisper/player" channel; every change in
 * the player is sent back to Flutter as a "state" call.
 */
@OptIn(UnstableApi::class)
object PlayerBridge {

    private val main = Handler(Looper.getMainLooper())
    private var connecting = false
    private val waiting = ArrayList<(MediaController) -> Unit>()

    /** The connection to the player, once ready. */
    @Volatile
    var controller: MediaController? = null
        private set

    /** Updated by MainActivity each time Flutter attaches. */
    var channel: MethodChannel? = null

    fun connect(ctx: Context) {
        if (controller != null || connecting) return
        connecting = true
        val app = ctx.applicationContext
        val token = SessionToken(app, ComponentName(app, PlaybackService::class.java))
        val future = MediaController.Builder(app, token).buildAsync()
        future.addListener({
            connecting = false
            val c = try { future.get() } catch (e: Exception) { null } ?: return@addListener
            controller = c
            c.addListener(object : Player.Listener {
                override fun onEvents(player: Player, events: Player.Events) {
                    if (events.containsAny(Player.EVENT_TIMELINE_CHANGED, Player.EVENT_SHUFFLE_MODE_ENABLED_CHANGED)) {
                        orderChanged = true
                    }
                    sendState()
                }
            })
            val queued = ArrayList(waiting)
            waiting.clear()
            for (job in queued) job(c)
            sendState()
        }, Executor { main.post(it) })
    }

    /** Runs [job] now if connected, otherwise as soon as the connection is ready. */
    private fun withController(ctx: Context, job: (MediaController) -> Unit) {
        val c = controller
        if (c != null) job(c) else {
            waiting.add(job)
            connect(ctx)
        }
    }

    /** The heart in the notification was tapped. */
    fun likeTapped() {
        main.post { channel?.invokeMethod("like", null) }
    }

    fun handle(ctx: Context, method: String, args: Map<*, *>?, result: MethodChannel.Result) {
        when (method) {
            // The tapped song comes alone, so it starts at once; "fillQueue" brings the others.
            "setQueue" -> withController(ctx) { c ->
                generation = (args?.get("generation") as? Number)?.toInt() ?: 0
                c.setMediaItems(mediaItems(args), 0, 0L)
                c.prepare()
                result.success(null)
            }
            "fillQueue" -> withController(ctx) { c ->
                // Ignored if another song was tapped in the meantime.
                if ((args?.get("generation") as? Number)?.toInt() == generation) {
                    val items = mediaItems(args)
                    val before = ((args?.get("before") as? Number)?.toInt() ?: 0).coerceIn(0, items.size)
                    // The songs after it first: Flutter counts from the tapped song until all are here.
                    if (before < items.size) c.addMediaItems(items.subList(before, items.size))
                    if (before > 0) c.addMediaItems(0, items.subList(0, before))
                }
                result.success(null)
            }
            "play" -> withController(ctx) { it.play(); result.success(null) }
            "pause" -> withController(ctx) { it.pause(); result.success(null) }
            "seek" -> withController(ctx) { c ->
                val pos = (args?.get("positionMs") as? Number)?.toLong() ?: 0L
                val index = (args?.get("index") as? Number)?.toInt()
                if (index != null && index >= 0 && index < c.mediaItemCount) c.seekTo(index, pos) else c.seekTo(pos)
                result.success(null)
            }
            "next" -> withController(ctx) { if (it.hasNextMediaItem()) it.seekToNextMediaItem(); result.success(null) }
            "previousItem" -> withController(ctx) { if (it.hasPreviousMediaItem()) it.seekToPreviousMediaItem(); result.success(null) }
            "setShuffle" -> withController(ctx) { it.shuffleModeEnabled = args?.get("on") == true; result.success(null) }
            "setRepeat" -> withController(ctx) {
                it.repeatMode = when ((args?.get("mode") as? Number)?.toInt()) {
                    1 -> Player.REPEAT_MODE_ONE
                    2 -> Player.REPEAT_MODE_ALL
                    else -> Player.REPEAT_MODE_OFF
                }
                result.success(null)
            }
            "setLiked" -> {
                PlaybackService.instance?.setLiked(args?.get("liked") == true)
                result.success(null)
            }
            "refresh" -> { orderChanged = true; sendState(); result.success(null) }
            else -> result.notImplemented()
        }
    }

    /** Widget buttons go straight to the player, so they work even while the app is closed. */
    fun widgetAction(action: String, index: Int): Boolean {
        val c = controller ?: return false
        if (c.mediaItemCount == 0) return false
        when (action) {
            "playPause" -> if (c.playWhenReady) c.pause() else c.play()
            "next" -> if (c.hasNextMediaItem()) c.seekToNextMediaItem()
            "previous" -> if (c.currentPosition > 3000 || !c.hasPreviousMediaItem()) c.seekTo(0) else c.seekToPreviousMediaItem()
            "skipTo" -> if (index in 0 until c.mediaItemCount) { c.seekTo(index, 0); c.play() }
            else -> return false
        }
        return true
    }

    /** Songs arrive as one list per field. */
    private fun mediaItems(args: Map<*, *>?): List<MediaItem> {
        val ids = args?.get("ids") as? LongArray
        if (args == null || ids == null) return emptyList()
        val albumIds = args["albumIds"] as? LongArray
        val titles = args["titles"] as? List<*>
        val artists = args["artists"] as? List<*>
        val albums = args["albums"] as? List<*>
        return ids.mapIndexed { i, id ->
            val meta = MediaMetadata.Builder()
                .setTitle(titles?.getOrNull(i) as? String)
                .setArtist(artists?.getOrNull(i) as? String)
                .setAlbumTitle(albums?.getOrNull(i) as? String)
                .setIsPlayable(true)
            val albumId = albumIds?.getOrNull(i) ?: -1L
            if (albumId >= 0) meta.setArtworkUri(Uri.parse("content://media/external/audio/albumart/$albumId"))
            MediaItem.Builder()
                .setMediaId(id.toString())
                .setUri(ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id))
                .setMediaMetadata(meta.build())
                .build()
        }
    }

    /** Song order as it will play (follows shuffle). */
    private fun order(c: Player): List<Int> {
        val t = c.currentTimeline
        if (t.isEmpty) return emptyList()
        val out = ArrayList<Int>(t.windowCount)
        var i = t.getFirstWindowIndex(c.shuffleModeEnabled)
        while (i != C.INDEX_UNSET && out.size < t.windowCount) {
            out.add(i)
            i = t.getNextWindowIndex(i, Player.REPEAT_MODE_OFF, c.shuffleModeEnabled)
        }
        return out
    }

    /** Which queue is loaded. Flutter ignores reports about an older one. */
    private var generation = 0

    /** The order only changes with the queue or shuffle, so it is sent only then. */
    private var orderChanged = true

    fun sendState() {
        val c = controller ?: return
        val ch = channel ?: return
        val count = c.mediaItemCount
        val state = hashMapOf<String, Any?>(
            "playing" to c.playWhenReady,
            "index" to if (count > 0) c.currentMediaItemIndex else null,
            "next" to c.nextMediaItemIndex.takeIf { it != C.INDEX_UNSET },
            "hasPrevious" to c.hasPreviousMediaItem(),
            "positionMs" to c.currentPosition,
            "durationMs" to c.duration.takeIf { it != C.TIME_UNSET },
            "shuffle" to c.shuffleModeEnabled,
            "repeat" to when (c.repeatMode) {
                Player.REPEAT_MODE_ONE -> 1
                Player.REPEAT_MODE_ALL -> 2
                else -> 0
            },
            "speed" to c.playbackParameters.speed.toDouble(),
            "ended" to (c.playbackState == Player.STATE_ENDED),
            "count" to count,
            "generation" to generation,
        )
        if (orderChanged) {
            orderChanged = false
            state["order"] = if (c.shuffleModeEnabled) order(c) else null // null: the queue's own order
        }
        ch.invokeMethod("state", state)
    }
}
