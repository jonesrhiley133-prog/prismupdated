import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
}

// The watch app must share the phone app's application id and signing key,
// or the two can't talk over the Wear OS data layer.
android {
    namespace = "com.prismplural.prism.wear"
    compileSdk = 36

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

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
                storeFile = rootProject.file("app/" + keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
            }
        }
    }

    defaultConfig {
        applicationId = "com.prismplural.prism"
        minSdk = 30
        targetSdk = 34
        // Always rises, so a newer watch build installs over an older one.
        versionCode = (System.currentTimeMillis() / 60000L).toInt()
        versionName = "0.99.0"
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            val hasRelease = signingConfigs.names.contains("release")
            signingConfig = if (hasRelease) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
        }
    }
}

dependencies {
    implementation("com.google.android.gms:play-services-wearable:19.0.0")
    implementation("androidx.wear.watchface:watchface-complications-data-source:1.2.1")
    implementation("androidx.core:core:1.13.1")
}
