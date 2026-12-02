import java.util.Properties
plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.tunnaduong.seeli"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.tunnaduong.seeli"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26
        targetSdk = 37
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

// SEELI: sign with the key in secrets/key.properties when it exists (see scripts/setup_native.sh).
val seeliKeyFile = rootProject.file("../secrets/key.properties")
if (seeliKeyFile.exists()) {
    val seeliKey = Properties().apply { seeliKeyFile.inputStream().use { load(it) } }
    android {
        signingConfigs {
            create("seeli") {
                storeFile = seeliKeyFile.parentFile.resolve(seeliKey.getProperty("storeFile"))
                storePassword = seeliKey.getProperty("storePassword")
                keyAlias = seeliKey.getProperty("keyAlias")
                keyPassword = seeliKey.getProperty("keyPassword")
            }
        }
        buildTypes {
            getByName("debug") { signingConfig = signingConfigs.getByName("seeli") }
            getByName("release") { signingConfig = signingConfigs.getByName("seeli") }
        }
    }
}
