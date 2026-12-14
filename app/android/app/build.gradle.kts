plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "id.my.pccdepok.skor"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "id.my.pccdepok.skor"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Dua versi dari kode yang sama:
    // - skor: Skor PCC biasa (id lama, rilis "apk-terbaru").
    // - turnamen: Skor PCC + menu Turnamen, id sendiri supaya bisa dipasang berdampingan.
    flavorDimensions += "versi"
    productFlavors {
        create("skor") {
            dimension = "versi"
            manifestPlaceholders["appLabel"] = "Skor PCC"
        }
        create("turnamen") {
            dimension = "versi"
            applicationIdSuffix = ".turnamen"
            manifestPlaceholders["appLabel"] = "Skor PCC Turnamen"
        }
    }

    // Kunci rilis (upload key) dibaca dari variabel lingkungan yang diisi CI
    // dari GitHub Secrets. Tanpa kunci, build release memakai kunci debug.
    val releaseKeystore = System.getenv("ANDROID_KEYSTORE_PATH")?.let { file(it) }
    val hasReleaseKey = releaseKeystore?.exists() == true

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = releaseKeystore
                storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
                keyAlias = "upload"
                keyPassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (hasReleaseKey) "release" else "debug")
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
