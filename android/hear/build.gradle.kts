// The accurate speech to text (libkorrasti_hear.so). Its own module because
// its ggml may not meet the one of libkorrasti_speech.so in one build.
plugins {
    id("com.android.library")
}

android {
    namespace = "com.marwanabdulhady.korrasti.hear"
    compileSdk = 36
    ndkVersion = "28.2.13676358"
    defaultConfig {
        minSdk = 24
        externalNativeBuild {
            cmake {
                abiFilters += listOf("arm64-v8a", "x86_64")
                arguments += listOf("-DCMAKE_BUILD_TYPE=Release", "-DANDROID_STL=c++_static")
                targets += "korrasti_hear"
            }
        }
    }
    externalNativeBuild {
        cmake {
            path = file("src/main/cpp/CMakeLists.txt")
            version = "3.22.1"
        }
    }
}
