import java.util.Properties
import java.util.zip.ZipFile

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Discord Social SDK (optional). Discord distributes it to developers only,
// so it is never committed: CI downloads it into app/libs when the
// DISCORD_SDK_URL secret is set (docs/deploy/discord.md). Without it the app
// builds as before and Discord presence on Android reports "not in this build".
val discordSdkAar = file("libs/discord_partner_sdk.aar")
val hasDiscordSdk = discordSdkAar.exists()
// The ABIs the SDK ships native code for, so the bridge is built only for those.
val discordSdkAbis: List<String> =
    if (!hasDiscordSdk) emptyList()
    else ZipFile(discordSdkAar).use { zip ->
        zip.entries().toList().mapNotNull { e ->
            Regex("^(?:jni|prefab/modules/[^/]+/libs/android\\.)([^/]+)/").find(e.name)?.groupValues?.get(1)
        }.distinct().filter { it in listOf("arm64-v8a", "armeabi-v7a", "x86_64", "x86") }
    }
// A Discord application id built in (not secret). Needed for account
// linking, because Discord's sign-in returns to discord-<id>:/authorize/callback.
val discordAppId: String =
    (System.getenv("PRISM_DISCORD_APP_ID") ?: (project.findProperty("prismDiscordAppId") as String?) ?: "")
        .trim().takeIf { Regex("^\\d{15,22}$").matches(it) } ?: ""

android {
    namespace = "com.prismplural.prism"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    // Release signing reads from app/key.properties (never commit this file or the keystore).
    // One-time setup:
    //   1. Generate keystore:
    //        keytool -genkey -v -keystore upload-keystore.jks -storetype JKS \
    //          -keyalg RSA -keysize 2048 -validity 10000 -alias upload
    //   2. Move to app/upload-keystore.jks (it is .gitignored).
    //   3. Create app/key.properties:
    //        storePassword=<keystore password>
    //        keyPassword=<key password>
    //        keyAlias=upload
    //        storeFile=../upload-keystore.jks
    //   For CI: set KEY_STORE_PASSWORD, KEY_PASSWORD, KEY_ALIAS, KEY_STORE_FILE
    //   as environment variables and replace the properties lookup below.
    val keyPropertiesFile = rootProject.file("app/key.properties")
    val keyProperties = Properties()
    if (keyPropertiesFile.exists()) {
        keyProperties.load(keyPropertiesFile.inputStream())
    }

    signingConfigs {
        if (keyPropertiesFile.exists()) {
            create("release") {
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
                storeFile = file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
            }
        }
    }

    defaultConfig {
        applicationId = "com.prismplural.prism"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        buildConfigField("boolean", "DISCORD_SDK", hasDiscordSdk.toString())
        buildConfigField("String", "DISCORD_APP_ID", "\"$discordAppId\"")
        if (hasDiscordSdk) {
            externalNativeBuild {
                cmake {
                    arguments += listOf("-DANDROID_STL=c++_shared")
                    abiFilters += discordSdkAbis
                }
            }
        }
    }

    buildFeatures {
        buildConfig = true
        if (hasDiscordSdk) prefab = true
    }

    sourceSets.getByName("main") {
        java.srcDir(if (hasDiscordSdk) "src/discordSdk/kotlin" else "src/discordStub/kotlin")
    }

    if (hasDiscordSdk) {
        externalNativeBuild {
            cmake {
                path = file("src/discordSdk/cpp/CMakeLists.txt")
            }
        }
        packaging {
            jniLibs {
                pickFirsts += "**/libc++_shared.so"
            }
        }
    }

    buildTypes {
        debug {
            ndk {
                // Only compile for arm64 in debug builds — skips armeabi-v7a,
                // cutting Rust FFI + native plugin compilation time ~40%.
                // clear() + add() (not +=) ensures Flutter's Gradle plugin cannot
                // re-add other ABIs. Release builds have no filter (Play Store
                // needs all ABIs).
                abiFilters.clear()
                abiFilters.add("arm64-v8a")
            }
        }
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            ndk {
                // Keep function names for native Play Console symbolication.
                // FULL gives line numbers but is much larger and can exceed
                // Play's native symbols upload limit for Rust/Flutter builds.
                debugSymbolLevel = "SYMBOL_TABLE"
            }
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            // Use release signing when key.properties is configured; fall back to
            // debug keys so `flutter run --release` works locally before setup.
            val hasRelease = signingConfigs.names.contains("release")
            signingConfig = if (hasRelease) signingConfigs.getByName("release")
                            else signingConfigs.getByName("debug")
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // Flutter 3.41.5 generates GeneratedPluginRegistrant.java with integration_test
    // registered regardless of dev_dependency status, but only adds it as debugImplementation.
    // Add it explicitly so release compilation finds the class; R8 will strip unused test code.
    implementation(project(":integration_test"))
    // FileProvider for handing downloaded update APKs to the system installer.
    implementation("androidx.core:core:1.13.1")
    // Wear OS companion: share who's fronting with the watch.
    implementation("com.google.android.gms:play-services-wearable:19.0.0")
    // Discord presence (only when the SDK has been added; see above).
    if (hasDiscordSdk) {
        implementation(files("libs/discord_partner_sdk.aar"))
        implementation("androidx.browser:browser:1.8.0")
        implementation(project(":discord_auth"))
    }
}

flutter {
    source = "../.."
}
