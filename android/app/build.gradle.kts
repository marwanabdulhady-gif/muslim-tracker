// Base64 by its own name: inside android { } a bare "java" is Gradle's java extension, not the package
import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.marwanabdulhady.korrasti"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Required by flutter_local_notifications (scheduled reminders).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Permanent once published on Google Play: never change it after that.
        applicationId = "com.marwanabdulhady.korrasti"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // Where invite links live: ونس's own invite page (lib/logic/door_link.dart),
        // or what --dart-define=INVITE_HOST=… says. Given empty, a name that can
        // never exist, so no web link is claimed.
        val defines = (project.findProperty("dart-defines") as String?)?.split(",").orEmpty()
            .map { String(Base64.getDecoder().decode(it)) }
        val given = defines.firstOrNull { it.startsWith("INVITE_HOST=") }?.substringAfter("=")
        manifestPlaceholders["inviteHost"] = when { given == null -> "wanas-connect.vercel.app"; given.isBlank() -> "invite.invalid"; else -> given }
        externalNativeBuild {
            cmake {
                // The phones the offline coach runs on too.
                abiFilters += listOf("arm64-v8a", "x86_64")
                arguments += listOf("-DCMAKE_BUILD_TYPE=Release", "-DANDROID_STL=c++_static")
                targets += "korrasti_speech"
            }
        }
    }

    // Speech to text (libkorrasti_speech.so).
    externalNativeBuild {
        cmake {
            path = file("src/main/cpp/CMakeLists.txt")
            version = "3.22.1"
        }
    }

    // One fixed release key (kept by CI) so every new APK installs over
    // the old one. Without it (local builds) the debug key is used.
    val keystorePath = System.getenv("ANDROID_KEYSTORE_PATH")
    signingConfigs {
        if (keystorePath != null && file(keystorePath).exists()) {
            create("release") {
                storeFile = file(keystorePath)
                storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("ANDROID_KEY_ALIAS")
                keyPassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
            }
        }
    }

    // The libraries that run the offline coach are large. Compressed, they
    // keep the download small; Android unpacks them when it installs the app.
    packaging {
        jniLibs {
            useLegacyPackaging = true
            // The coach's voices don't run on 32-bit phones.
            excludes += "lib/armeabi-v7a/libonnxruntime*.so"
            // The phone test build leaves out the emulator's half of the libraries.
            if (project.hasProperty("armOnly")) excludes += "lib/x86_64/**"
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
            // R8 strips unused Kotlin/Java; shrinkResources drops orphan res/.
            // Saves a few MB and keeps the offline-coach native libs as the
            // dominant cost. Test on a real device after the first change.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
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
    implementation(project(":hear"))
    implementation(project(":voice"))
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
