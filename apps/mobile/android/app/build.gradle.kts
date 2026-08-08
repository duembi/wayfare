plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.duembidev.routes"
    // Sabit değerler — CLAUDE.md §3. Play Store 31 Ağu 2026'dan itibaren yeni
    // app/güncellemede API 36 zorunlu kılıyor; flutter.compileSdkVersion'a güvenmiyoruz.
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.duembidev.routes"
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // Faz 0: debug key ile imzalanıyor. Gerçek release signing config'i
            // Faz 1 store hazırlığında eklenecek (docs/backlog.md).
            signingConfig = signingConfigs.getByName("debug")
        }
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
