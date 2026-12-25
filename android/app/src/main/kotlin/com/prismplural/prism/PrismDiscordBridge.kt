package com.prismplural.prism

import android.content.Context
import android.content.pm.PackageManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** What the Discord Social SDK said about a call. [type] is discordpp::ErrorType
 *  (None=0, NetworkError=1, HTTPError=2, ClientNotReady=3, Disabled=4,
 *  ClientDestroyed=5, ValidationError=6, Aborted=7, AuthorizationFailed=8,
 *  RPCError=9), or -1 when it never answered. */
class DiscordSdkResult(
    val ok: Boolean,
    val type: Int,
    val error: String,
    val retryable: Boolean,
    val retryAfter: Float,
) {
    companion object {
        val timeout = DiscordSdkResult(false, -1, "timeout", true, 0f)
        val unavailable = DiscordSdkResult(false, -2, "sdk_missing", false, 0f)
    }
}

class DiscordSdkToken(val access: String, val refresh: String, val expiresIn: Int, val scopes: String)

/**
 * PrismDiscordBridge: Prism's native Discord module on Android
 * (channel com.prismplural.prism/discord). Presence goes through the Discord
 * Social SDK ([DiscordSdk]); when this build doesn't include the SDK every
 * capability reports "sdk_missing" and nothing is pretended.
 */
class PrismDiscordBridge(private val context: Context) {

    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result -> handle(call, result) }
    }

    private fun appId(call: MethodCall): Long = (call.argument<String>("appId") ?: "").trim().toLongOrNull() ?: 0L

    private fun discordInstalled(): Boolean = try {
        context.packageManager.getPackageInfo("com.discord", 0)
        true
    } catch (_: PackageManager.NameNotFoundException) {
        false
    } catch (_: Exception) {
        false
    }

    private fun cap(state: String, note: String? = null): Map<String, Any?> = mapOf("state" to state, "note" to note)

    fun capabilities(): Map<String, Any?> {
        if (!BuildConfig.DISCORD_SDK || !DiscordSdk.available) {
            val no = cap("unavailable", "sdk_missing")
            return mapOf(
                "route" to "none",
                "authentication" to no,
                "publishing" to no,
                "background" to no,
                "images" to no,
                "multipleFronters" to no,
            )
        }
        val canLink = BuildConfig.DISCORD_APP_ID.isNotEmpty()
        val hasApp = discordInstalled()
        return mapOf(
            "route" to "android_sdk",
            "authentication" to if (canLink) cap("untested") else cap("unavailable", "needs_builtin_id"),
            "publishing" to when {
                hasApp -> cap("untested")
                canLink -> cap("untested", "discord_app_required")
                else -> cap("unavailable", "discord_app_required")
            },
            // No service keeps Discord alive: updates go out while Prism runs.
            "background" to cap("limited", "foreground_only"),
            "images" to cap("untested", "sdk_url_images"),
            "multipleFronters" to cap("untested"),
        )
    }

    private fun publishReply(r: DiscordSdkResult): Map<String, Any?> {
        if (r.ok) return mapOf("ok" to true)
        val (code, retry) = when (r.type) {
            -2 -> "sdk_missing" to false
            -1, 3, 9 -> "not_running" to true // Discord app closed / not signed in / no answer
            1, 2 -> "network" to true
            4 -> "sdk_disabled" to false
            6 -> "rejected" to false
            8 -> "auth" to false
            else -> "error" to true
        }
        return mapOf("ok" to false, "error" to code, "retryable" to retry, "retryAfter" to r.retryAfter.toDouble(), "detail" to r.error)
    }

    private fun authError(r: DiscordSdkResult?, refreshing: Boolean): String = when (r?.type) {
        null, -1 -> "timeout"
        -2 -> "sdk_missing"
        7 -> "cancelled"
        1 -> "network"
        8 -> if (refreshing) "revoked" else "denied"
        else -> if (refreshing) "revoked" else "error"
    }

    private fun token(t: DiscordSdkToken): Map<String, Any?> =
        mapOf("accessToken" to t.access, "refreshToken" to t.refresh, "expiresIn" to t.expiresIn, "scopes" to t.scopes)

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "capabilities" -> result.success(capabilities())
            "publish" -> {
                val id = appId(call)
                val activity = call.argument<Map<*, *>>("activity")
                if (!DiscordSdk.available) return result.success(publishReply(DiscordSdkResult.unavailable))
                if (id == 0L) {
                    // Clearing with nothing set up is already done.
                    if (activity == null) {
                        DiscordSdk.clear()
                        return result.success(mapOf("ok" to true))
                    }
                    return result.success(mapOf("ok" to false, "error" to "rejected", "retryable" to false))
                }
                DiscordSdk.publish(id, activity) { r -> result.success(publishReply(r)) }
            }
            "authorize" -> {
                val id = appId(call)
                if (!DiscordSdk.available) return result.error("sdk_missing", null, null)
                // Discord's sign-in returns to discord-<id>:/authorize/callback,
                // which the manifest can only list for the built-in id.
                if (BuildConfig.DISCORD_APP_ID.isEmpty() || id.toString() != BuildConfig.DISCORD_APP_ID) {
                    return result.error("needs_builtin_id", null, null)
                }
                DiscordSdk.authorize(id) { r, t ->
                    if (t != null) result.success(token(t)) else result.error(authError(r, false), r?.error, null)
                }
            }
            "refresh" -> {
                val id = appId(call)
                val refresh = call.argument<String>("refreshToken") ?: ""
                if (!DiscordSdk.available) return result.error("sdk_missing", null, null)
                if (id == 0L || refresh.isEmpty()) return result.error("revoked", null, null)
                DiscordSdk.refresh(id, refresh) { r, t ->
                    if (t != null) result.success(token(t)) else result.error(authError(r, true), r?.error, null)
                }
            }
            "useToken" -> {
                val id = appId(call)
                val access = call.argument<String>("accessToken") ?: ""
                if (!DiscordSdk.available) return result.error("sdk_missing", null, null)
                if (id == 0L || access.isEmpty()) return result.error("auth", null, null)
                DiscordSdk.useToken(id, access) { r ->
                    when {
                        r.ok -> result.success(null)
                        r.type == 1 || r.type == -1 -> result.error("network", r.error, null)
                        else -> result.error("auth", r.error, null)
                    }
                }
            }
            "signOut" -> {
                if (!DiscordSdk.available) return result.success(null)
                DiscordSdk.signOut(appId(call), call.argument<String>("accessToken")) { result.success(null) }
            }
            "shutdown" -> {
                DiscordSdk.shutdown()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    companion object {
        const val CHANNEL = "com.prismplural.prism/discord"
    }
}
