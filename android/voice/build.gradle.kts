// The coach's Egyptian voices, prepared by tool/build_voice.sh.
plugins {
    id("com.android.library")
    id("com.chaquo.python")
}

val made = rootProject.file("../build/coach-voice")
// Quick when they are already made. The first time it downloads 80 MB.
providers.exec { commandLine(file("tool/build_voice.sh").path) }.result.get()

android {
    namespace = "com.marwanabdulhady.korrasti.voice"
    compileSdk = 36
    ndkVersion = "28.2.13676358"
    defaultConfig {
        minSdk = 24
        consumerProguardFiles("consumer-rules.pro")
        ndk {
            // The phone test build leaves out the emulator's half, Python included.
            abiFilters += if (project.hasProperty("armOnly")) listOf("arm64-v8a") else listOf("arm64-v8a", "x86_64")
        }
        externalNativeBuild {
            cmake {
                arguments += listOf("-DCMAKE_BUILD_TYPE=Release", "-DVOICE_DIR=$made")
                targets += "espeak-ng-bin"
            }
        }
    }
    externalNativeBuild {
        cmake {
            path = file("src/main/cpp/CMakeLists.txt")
            version = "3.22.1"
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

extensions.configure<com.android.build.api.dsl.LibraryExtension> {
    sourceSets.getByName("main").assets.directories.add(made.resolve("assets").path)
}

chaquopy {
    defaultConfig {
        version = "3.12"
        buildPython("python3.12")
    }
    sourceSets.getByName("main").srcDir(made.resolve("python"))
}

dependencies {
    implementation("com.microsoft.onnxruntime:onnxruntime-android:1.22.0")
}
