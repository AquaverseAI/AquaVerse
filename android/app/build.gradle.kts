import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Push notifications need the project's google-services.json. Without it the
// app still builds, and uses its own background check instead.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

// Release signing comes from android/key.properties, which is never committed.
val releaseKey =
    Properties().apply {
        rootProject.file("key.properties").takeIf { it.exists() }?.inputStream()?.use { load(it) }
    }

// `flutter build apk -P demo=true` installs next to the real app instead of
// replacing it.
val isDemo = providers.gradleProperty("demo").orNull == "true"

android {
    namespace = "com.aquaverse.aquaverse_farmer_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.aquaverse.aquaverse_farmer_app"
        // ML Kit GenAI (Gemini Nano) needs Android 8.
        minSdk = maxOf(26, flutter.minSdkVersion)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        if (isDemo) applicationIdSuffix = ".demo"
        // Only the demo app may talk to a server on the developer's computer.
        manifestPlaceholders["allowsHttp"] = isDemo.toString()
        manifestPlaceholders["appLabel"] = if (isDemo) "AquaVerse Demo" else "AquaVerse"
    }

    signingConfigs {
        if (!releaseKey.isEmpty) {
            create("release") {
                storeFile = rootProject.file(releaseKey.getProperty("storeFile"))
                storePassword = releaseKey.getProperty("storePassword")
                keyAlias = releaseKey.getProperty("keyAlias")
                keyPassword = releaseKey.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Only the demo app may carry the debug key; see the check below.
            signingConfig =
                when {
                    !releaseKey.isEmpty -> signingConfigs.getByName("release")
                    isDemo -> signingConfigs.getByName("debug")
                    else -> null
                }
        }
    }

    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }
}

// A release without the release key must fail, not come out signed by a key
// anyone has.
gradle.taskGraph.whenReady {
    val makesRelease = Regex("(assemble|bundle|package|sign)Release(Bundle)?")
    if (releaseKey.isEmpty && !isDemo &&
        allTasks.any { it.project == project && makesRelease.matches(it.name) }
    ) {
        throw GradleException(
            "A release build needs the release key: create android/key.properties " +
                "(see docs/MOBILE_APP_STATUS.md), or pass -P demo=true for a demo build.",
        )
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("com.google.mlkit:genai-prompt:1.0.0")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.10.2")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

