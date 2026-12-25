package com.prismplural.prism

import android.app.Activity

/**
 * This build was made without the Discord Social SDK (it isn't
 * redistributable, so it's only added by CI when the developer provides it).
 * Everything reports unavailable; nothing is pretended.
 */
object DiscordSdk {
    val available: Boolean get() = false

    fun onCreate(activity: Activity) {}
    fun setForeground(foreground: Boolean) {}
    fun clear() {}
    fun publish(appId: Long, activity: Map<*, *>?, done: (DiscordSdkResult) -> Unit) = done(DiscordSdkResult.unavailable)
    fun authorize(appId: Long, done: (DiscordSdkResult?, DiscordSdkToken?) -> Unit) = done(DiscordSdkResult.unavailable, null)
    fun refresh(appId: Long, refreshToken: String, done: (DiscordSdkResult?, DiscordSdkToken?) -> Unit) = done(DiscordSdkResult.unavailable, null)
    fun useToken(appId: Long, token: String, done: (DiscordSdkResult) -> Unit) = done(DiscordSdkResult.unavailable)
    fun signOut(appId: Long, token: String?, done: () -> Unit) = done()
    fun shutdown() {}
}
