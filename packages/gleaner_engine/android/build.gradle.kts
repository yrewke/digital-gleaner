group = "com.irewak.gleaner_engine"
version = "1.0-SNAPSHOT"

buildscript {
    val kotlinVersion = "2.4.20"
    repositories {
        google()
        mavenCentral()
    }

    dependencies {
        classpath("com.android.tools.build:gradle:9.3.1")
        classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:$kotlinVersion")
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

plugins {
    id("com.android.library")
    id("com.chaquo.python") // version: app/android/settings.gradle.kts
}

android {
    namespace = "com.irewak.gleaner_engine"

    compileSdk = 36

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    sourceSets {
        getByName("main") {
            java.srcDirs("src/main/kotlin")
        }
    }

    defaultConfig {
        minSdk = 24
        // curl_cffi publishes Android wheels for arm64 only.
        ndk { abiFilters += "arm64-v8a" }
        externalNativeBuild { cmake { targets += "qjs_exe" } }
    }

    externalNativeBuild { cmake { path = file("src/main/cpp/CMakeLists.txt") } }
}

chaquopy {
    defaultConfig {
        // The build machine needs the same Python minor version.
        version = "3.13"
        pip {
            // curl_cffi asks for cffi 2.1.1 or newer, which has no Android wheel.
            // Chaquopy's 1.17.1 works (docs/DECISIONS-LOG.md, D-038), so
            // dependencies are off and every package is listed here.
            options("--no-deps")
            install("cffi==1.17.1")
            install("chaquopy-libffi==3.3")
            install("pycparser==3.12")
            install("curl_cffi==0.17.1") // yt-dlp accepts curl_cffi below 0.18 only
            install("certifi==2026.11.20")
            install("yt-dlp==2026.11.23") // ytDlpTag in lib/src/pins.dart
            install("yt-dlp-ejs==0.8.0") // the version that yt-dlp release pins
            install("requests==2.34.2")
            install("urllib3==2.8.1")
            install("idna==3.22")
            install("charset-normalizer==3.5.3")
        }
        pyc { src = false } // keep source lines in our own tracebacks
    }
    sourceSets.getByName("main") {
        srcDir("../python")
        srcDir("../third_party/tiktok-scraper")
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}
