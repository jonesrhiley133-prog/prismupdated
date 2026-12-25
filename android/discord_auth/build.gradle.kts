// Manifest-only library: Discord's sign-in return link (and nothing else).
// Included by settings.gradle.kts only when the Discord Social SDK is present.
plugins {
    id("com.android.library")
}

val discordAppId: String =
    (System.getenv("PRISM_DISCORD_APP_ID") ?: (project.findProperty("prismDiscordAppId") as String?) ?: "")
        .trim().takeIf { Regex("^\\d{15,22}$").matches(it) } ?: ""

android {
    namespace = "com.prismplural.prism.discordauth"
    compileSdk = 36
    defaultConfig {
        minSdk = 26
        manifestPlaceholders["discordAppId"] = discordAppId.ifEmpty { "0" }
        manifestPlaceholders["discordAuthEnabled"] = discordAppId.isNotEmpty().toString()
    }
}
