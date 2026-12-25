package com.prismplural.prism

import android.app.Activity
import android.os.Handler
import android.os.Looper
import android.util.Log

/**
 * The Discord Social SDK, through prism_discord.cpp.
 *
 * All calls are on the main thread. The SDK's callbacks are delivered by
 * discordpp::RunCallbacks(), which runs from a main-thread Handler only
 * while something is waiting for an answer (every 50 ms), and once a second
 * while Prism is on screen with a client open. In the background, with
 * nothing pending, it stops completely: no service, no wake locks.
 */
object DiscordSdk {
    private const val TAG = "PrismDiscord"

    // Calls the SDK hasn't answered in time are reported as failed, never as done.
    private const val CALL_TIMEOUT_MS = 20_000L
    private const val AUTH_TIMEOUT_MS = 5 * 60_000L

    private val main = Handler(Looper.getMainLooper())
    private var loaded: Boolean? = null
    private val results = HashMap<Long, (DiscordSdkResult) -> Unit>()
    private val tokens = HashMap<Long, (DiscordSdkToken) -> Unit>()
    private var nextId = 1L
    private var foreground = true
    private var appId = 0L
    private var pumping = false

    /** discordpp::Client::Status (Disconnected=0 … Ready=3 …). */
    var status = 0
        private set

    val available: Boolean
        get() {
            loaded?.let { return it }
            val ok = try {
                System.loadLibrary("prism_discord")
                nativeBind()
                true
            } catch (t: Throwable) {
                // e.g. a phone ABI the SDK doesn't ship for.
                Log.w(TAG, "Discord Social SDK not loaded", t)
                false
            }
            loaded = ok
            return ok
        }

    /** The SDK's documented Android setup: from the main activity's onCreate. */
    fun onCreate(activity: Activity) {
        try {
            com.discord.socialsdk.DiscordSocialSdkInit.setEngineActivity(activity)
        } catch (t: Throwable) {
            Log.w(TAG, "setEngineActivity failed", t)
            loaded = false
        }
    }

    fun setForeground(value: Boolean) {
        foreground = value
        if (value && appId != 0L) pump()
    }

    private val tick = object : Runnable {
        override fun run() {
            if (appId == 0L) {
                pumping = false
                return
            }
            try {
                nativeRunCallbacks()
            } catch (t: Throwable) {
                Log.w(TAG, "RunCallbacks failed", t)
            }
            val delay = when {
                results.isNotEmpty() || tokens.isNotEmpty() -> 50L
                foreground -> 1000L
                else -> {
                    pumping = false
                    return
                }
            }
            main.postDelayed(this, delay)
        }
    }

    private fun pump() {
        if (pumping) {
            // Waiting on an answer: make sure the next tick is soon.
            if (results.isNotEmpty() || tokens.isNotEmpty()) {
                main.removeCallbacks(tick)
                main.postDelayed(tick, 50L)
            }
            return
        }
        pumping = true
        main.post(tick)
    }

    private fun ensure(id: Long) {
        if (appId == id) return
        if (appId != 0L) close()
        nativeSetApplicationId(id)
        appId = id
    }

    private fun waitFor(timeoutMs: Long, done: (DiscordSdkResult) -> Unit): Long {
        val id = nextId++
        results[id] = done
        main.postDelayed({ results.remove(id)?.also { tokens.remove(id) }?.invoke(DiscordSdkResult.timeout) }, timeoutMs)
        pump()
        return id
    }

    // Called from C++ (inside RunCallbacks, so on the main thread).
    @JvmStatic
    fun onResult(id: Long, ok: Boolean, type: Int, error: String?, retryable: Boolean, retryAfter: Float) {
        tokens.remove(id)
        results.remove(id)?.invoke(DiscordSdkResult(ok, type, error ?: "", retryable, retryAfter))
    }

    @JvmStatic
    fun onToken(id: Long, access: String?, refresh: String?, expiresIn: Int, scopes: String?) {
        results.remove(id)
        tokens.remove(id)?.invoke(DiscordSdkToken(access ?: "", refresh ?: "", expiresIn, scopes ?: ""))
    }

    @JvmStatic
    fun onStatus(value: Int, error: Int, detail: Int) {
        status = value
        Log.i(TAG, "Discord status $value (error $error, $detail)")
    }

    fun clear() {
        if (appId != 0L) nativeClearPresence()
    }

    fun publish(id: Long, activity: Map<*, *>?, done: (DiscordSdkResult) -> Unit) {
        if (activity == null) {
            // ClearRichPresence has no answer; nothing is showing afterwards.
            clear()
            pump()
            return done(DiscordSdkResult(true, 0, "", false, 0f))
        }
        ensure(id)
        val call = waitFor(CALL_TIMEOUT_MS, done)
        val a: Map<*, *> = activity
        fun s(k: String) = a[k] as? String
        nativeUpdatePresence(
            call,
            s("details") ?: "Fronting",
            s("state"),
            (a["startMs"] as? Number)?.toLong() ?: 0L,
            s("largeImage"),
            s("largeText"),
            s("buttonLabel"),
            s("buttonUrl"),
            (a["partySize"] as? Number)?.toInt() ?: 0,
        )
    }

    private fun withToken(timeoutMs: Long, done: (DiscordSdkResult?, DiscordSdkToken?) -> Unit): Long {
        var finished = false
        val call = waitFor(timeoutMs) { r ->
            if (!finished) {
                finished = true
                done(r, null)
            }
        }
        tokens[call] = { t ->
            if (!finished) {
                finished = true
                done(null, t)
            }
        }
        return call
    }

    fun authorize(id: Long, done: (DiscordSdkResult?, DiscordSdkToken?) -> Unit) {
        ensure(id)
        nativeAuthorize(withToken(AUTH_TIMEOUT_MS, done), id)
    }

    fun refresh(id: Long, refreshToken: String, done: (DiscordSdkResult?, DiscordSdkToken?) -> Unit) {
        ensure(id)
        nativeRefresh(withToken(CALL_TIMEOUT_MS, done), id, refreshToken)
    }

    fun useToken(id: Long, token: String, done: (DiscordSdkResult) -> Unit) {
        ensure(id)
        nativeUseToken(waitFor(CALL_TIMEOUT_MS, done), token)
    }

    fun signOut(id: Long, token: String?, done: () -> Unit) {
        if (id == 0L || token.isNullOrEmpty()) {
            shutdown()
            return done()
        }
        ensure(id)
        nativeRevoke(waitFor(CALL_TIMEOUT_MS) { _ ->
            shutdown()
            done()
        }, id, token)
    }

    private fun close() {
        nativeShutdown()
        appId = 0L
        val waiting = results.values.toList()
        results.clear()
        tokens.clear()
        waiting.forEach { it(DiscordSdkResult(false, 5, "closed", true, 0f)) }
    }

    fun shutdown() {
        if (appId != 0L) close()
    }

    @JvmStatic private external fun nativeBind()
    @JvmStatic private external fun nativeRunCallbacks()
    @JvmStatic private external fun nativeSetApplicationId(appId: Long)
    @JvmStatic private external fun nativeUpdatePresence(
        id: Long,
        details: String,
        state: String?,
        startMs: Long,
        largeImage: String?,
        largeText: String?,
        buttonLabel: String?,
        buttonUrl: String?,
        partySize: Int,
    )
    @JvmStatic private external fun nativeClearPresence()
    @JvmStatic private external fun nativeAuthorize(id: Long, appId: Long)
    @JvmStatic private external fun nativeRefresh(id: Long, appId: Long, refreshToken: String)
    @JvmStatic private external fun nativeUseToken(id: Long, token: String)
    @JvmStatic private external fun nativeRevoke(id: Long, appId: Long, token: String)
    @JvmStatic private external fun nativeShutdown()
}
