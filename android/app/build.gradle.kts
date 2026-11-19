import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Local credentials for the existing Play upload key. Android Studio can also
// supply signing credentials through Generate Signed Bundle.
val uploadKeyFile = rootProject.file("key.properties")
val uploadKey = Properties()
if (uploadKeyFile.exists()) {
    uploadKeyFile.inputStream().use { uploadKey.load(it) }
}

android {
    namespace = "com.qobo1live.live"
    // flutter_facebook_auth (and several plugins) require compileSdk 36+ / NDK 27 for correct native linkage.
    compileSdk = maxOf(flutter.compileSdkVersion, 36)
    ndkVersion = "27.0.12077973"

    compileOptions {
        // Required by flutter_local_notifications (java.time APIs on older Android).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.qobo1live.live"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    signingConfigs {
        if (uploadKeyFile.exists()) {
            create("release") {
                storeFile = rootProject.file(requireNotNull(uploadKey.getProperty("storeFile")))
                storePassword = requireNotNull(uploadKey.getProperty("storePassword"))
                keyAlias = requireNotNull(uploadKey.getProperty("keyAlias"))
                keyPassword = requireNotNull(uploadKey.getProperty("keyPassword"))
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Enables desugared JDK APIs required by flutter_local_notifications.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
