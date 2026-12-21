package com.prismplural.prism

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.media.MediaMetadata
import android.media.session.MediaController
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.service.notification.NotificationListenerService
import androidx.core.app.NotificationManagerCompat
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

/**
 * The system binds this service once the person grants Prism notification
 * access. Prism never reads notifications: the binding only lets it see
 * which song other music apps report as playing (their media sessions).
 */
class MediaListenerService : NotificationListenerService() {
    override fun onListenerConnected() {
        super.onListenerConnected()
        ExternalMusic.start(applicationContext)
    }

    override fun onListenerDisconnected() {
        ExternalMusic.stop()
        super.onListenerDisconnected()
    }
}

/**
 * Times songs played by other apps, from their media sessions. Only time
 * spent playing counts. Finished songs wait in a small queue on the device
 * until Prism opens and records them, applying its own rules (minimum
 * length, who was fronting, private listening, chosen apps).
 */
object ExternalMusic {
    private const val PREFS = "prism_external_music"
    private const val KEY_ON = "on"
    private const val KEY_APPS = "apps"
    private const val KEY_QUEUE = "queue"
    private const val KEY_SEEN = "seen"
    private const val MIN_MS = 5_000L
    private const val MAX_QUEUE = 2000

    /** Ends a song paused for longer than this. */
    private const val STALE_PAUSE_MS = 30 * 60_000L

    @Volatile
    var channel: MethodChannel? = null

    private val main = Handler(Looper.getMainLooper())
    private var manager: MediaSessionManager? = null
    private var appContext: Context? = null
    private val callbacks = mutableMapOf<MediaController, MediaController.Callback>()
    private val current = mutableMapOf<String, Segment>()

    private class Segment(
        val pkg: String,
        val title: String,
        val artist: String,
        val album: String,
        val durationMs: Long,
        val start: Long,
    ) {
        var playedMs = 0L
        var playingSince: Long? = null
        var pausedAt: Long? = null

        fun played(now: Long) = playedMs + (playingSince?.let { now - it } ?: 0L)
    }

    private fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun granted(context: Context): Boolean =
        NotificationManagerCompat.getEnabledListenerPackages(context).contains(context.packageName)

    fun openSettings(context: Context) {
        val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(intent)
    }

    fun configure(context: Context, on: Boolean, apps: List<String>) {
        prefs(context).edit()
            .putBoolean(KEY_ON, on)
            .putString(KEY_APPS, JSONArray(apps).toString())
            .apply()
        if (on && granted(context)) start(context) else if (!on) stop()
    }

    private fun enabled(context: Context) = prefs(context).getBoolean(KEY_ON, false)

    private fun allowedApps(context: Context): Set<String> {
        val raw = prefs(context).getString(KEY_APPS, null) ?: return emptySet()
        val arr = JSONArray(raw)
        return (0 until arr.length()).map { arr.getString(it) }.toSet()
    }

    fun start(context: Context) {
        main.post {
            val ctx = context.applicationContext
            appContext = ctx
            if (!enabled(ctx) || manager != null) return@post
            val mgr = ctx.getSystemService(Context.MEDIA_SESSION_SERVICE) as? MediaSessionManager ?: return@post
            val component = ComponentName(ctx, MediaListenerService::class.java)
            try {
                mgr.addOnActiveSessionsChangedListener(sessionsChanged, component, main)
                manager = mgr
                watch(mgr.getActiveSessions(component))
            } catch (_: SecurityException) {
                manager = null // access was withdrawn
            }
        }
    }

    fun stop() {
        main.post {
            val now = System.currentTimeMillis()
            for (pkg in current.keys.toList()) close(pkg, now)
            manager?.removeOnActiveSessionsChangedListener(sessionsChanged)
            manager = null
            for ((c, cb) in callbacks) c.unregisterCallback(cb)
            callbacks.clear()
        }
    }

    private val sessionsChanged = MediaSessionManager.OnActiveSessionsChangedListener { list ->
        watch(list ?: emptyList())
    }

    private fun watch(controllers: List<MediaController>) {
        val ctx = appContext ?: return
        val now = System.currentTimeMillis()
        val wanted = controllers.filter { it.packageName != ctx.packageName }
        val wantedTokens = wanted.map { it.sessionToken }.toSet()
        for ((c, cb) in callbacks.toMap()) {
            if (c.sessionToken !in wantedTokens) {
                c.unregisterCallback(cb)
                callbacks.remove(c)
                close(c.packageName, now)
            }
        }
        for (c in wanted) {
            if (callbacks.keys.any { it.sessionToken == c.sessionToken }) continue
            val cb = object : MediaController.Callback() {
                override fun onMetadataChanged(metadata: MediaMetadata?) = update(c)
                override fun onPlaybackStateChanged(state: PlaybackState?) = update(c)
                override fun onSessionDestroyed() {
                    close(c.packageName, System.currentTimeMillis())
                }
            }
            c.registerCallback(cb, main)
            callbacks[c] = cb
            update(c)
        }
    }

    private fun update(c: MediaController) {
        val ctx = appContext ?: return
        val pkg = c.packageName
        rememberApp(ctx, pkg)
        val allowed = allowedApps(ctx)
        if (!enabled(ctx) || pkg !in allowed) {
            current.remove(pkg)
            return
        }
        val now = System.currentTimeMillis()
        val md = c.metadata
        val title = md?.getString(MediaMetadata.METADATA_KEY_TITLE)?.trim().orEmpty()
        val artist = (md?.getString(MediaMetadata.METADATA_KEY_ARTIST) ?: md?.getString(MediaMetadata.METADATA_KEY_ALBUM_ARTIST))?.trim().orEmpty()
        val album = md?.getString(MediaMetadata.METADATA_KEY_ALBUM)?.trim().orEmpty()
        val duration = md?.getLong(MediaMetadata.METADATA_KEY_DURATION) ?: 0L
        val state = c.playbackState?.state ?: PlaybackState.STATE_NONE
        val playing = state == PlaybackState.STATE_PLAYING

        var seg = current[pkg]
        if (seg != null && (seg.title != title || seg.artist != artist)) {
            close(pkg, now)
            seg = null
        }
        if (seg != null && seg.playingSince == null && seg.pausedAt != null && now - seg.pausedAt!! > STALE_PAUSE_MS) {
            close(pkg, now)
            seg = null
        }
        if (title.isEmpty()) return
        if (seg == null) {
            if (!playing) return
            seg = Segment(pkg, title, artist, album, duration, now)
            current[pkg] = seg
        }
        if (playing && seg.playingSince == null) {
            seg.playingSince = now
            seg.pausedAt = null
        } else if (!playing && seg.playingSince != null) {
            seg.playedMs += now - seg.playingSince!!
            seg.playingSince = null
            seg.pausedAt = now
        }
        if (state == PlaybackState.STATE_STOPPED || state == PlaybackState.STATE_NONE || state == PlaybackState.STATE_ERROR) {
            close(pkg, now)
        }
    }

    private fun close(pkg: String, now: Long) {
        val seg = current.remove(pkg) ?: return
        val ctx = appContext ?: return
        val played = seg.played(now)
        if (played < MIN_MS) return
        val item = JSONObject()
            .put("pkg", seg.pkg)
            .put("app", label(ctx, seg.pkg))
            .put("title", seg.title)
            .put("artist", seg.artist)
            .put("album", seg.album)
            .put("dur", seg.durationMs)
            .put("ms", played)
            .put("start", seg.start)
            .put("end", now)
        val live = channel
        if (live != null) {
            live.invokeMethod("listen", item.toString())
        } else {
            enqueue(ctx, item)
        }
    }

    private fun enqueue(context: Context, item: JSONObject) {
        val p = prefs(context)
        val arr = JSONArray(p.getString(KEY_QUEUE, "[]"))
        arr.put(item)
        val trimmed = if (arr.length() > MAX_QUEUE) JSONArray((arr.length() - MAX_QUEUE until arr.length()).map { arr.get(it) }) else arr
        p.edit().putString(KEY_QUEUE, trimmed.toString()).apply()
    }

    /** Listens waiting since Prism last opened; the queue is emptied. */
    fun drain(context: Context): String {
        val p = prefs(context)
        val raw = p.getString(KEY_QUEUE, "[]") ?: "[]"
        p.edit().putString(KEY_QUEUE, "[]").apply()
        return raw
    }

    private fun rememberApp(context: Context, pkg: String) {
        val p = prefs(context)
        val seen = JSONObject(p.getString(KEY_SEEN, "{}"))
        if (!seen.has(pkg)) {
            seen.put(pkg, label(context, pkg))
            p.edit().putString(KEY_SEEN, seen.toString()).apply()
        }
    }

    /** Apps that have reported playing something: package → name. */
    fun seenApps(context: Context): Map<String, String> {
        val seen = JSONObject(prefs(context).getString(KEY_SEEN, "{}"))
        return seen.keys().asSequence().associateWith { seen.getString(it) }
    }

    /** Which of [packages] are installed, with their names. */
    fun installed(context: Context, packages: List<String>): Map<String, String> =
        packages.mapNotNull { pkg ->
            try {
                context.packageManager.getApplicationInfo(pkg, 0)
                pkg to label(context, pkg)
            } catch (_: PackageManager.NameNotFoundException) {
                null
            }
        }.toMap()

    private fun label(context: Context, pkg: String): String = try {
        val pm = context.packageManager
        pm.getApplicationLabel(pm.getApplicationInfo(pkg, 0)).toString()
    } catch (_: Exception) {
        pkg
    }
}
