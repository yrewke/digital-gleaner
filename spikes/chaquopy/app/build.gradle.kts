plugins {
    id("com.android.application")
    id("com.chaquo.python")
}

// -Ppy=3.13 -Pcffi=1.17.1 builds the comparison variant that uses Chaquopy's own cffi.
val py = providers.gradleProperty("py").getOrElse("3.14")
val cffi = providers.gradleProperty("cffi").getOrElse("2.1.1")

android {
    namespace = "com.irewak.gleaner_spike.chaquopy"
    compileSdk = 36
    defaultConfig {
        applicationId = "com.irewak.gleaner_spike.chaquopy"
        minSdk = 24
        targetSdk = 34
        versionCode = 1
        versionName = "spike-py$py-cffi$cffi"
        ndk { abiFilters += "arm64-v8a" }
    }
}

chaquopy {
    defaultConfig {
        version = py
        pip {
            // --no-deps: curl_cffi pins cffi>=2.1.1, which the comparison variant must bypass.
            // Every package is therefore listed here by hand.
            options("--no-deps", "--find-links", rootProject.file("wheels").path)
            install("cffi==$cffi")
            if (cffi == "1.17.1") install("chaquopy-libffi") // our cffi wheel has libffi inside
            install("pycparser")
            install("curl_cffi==0.17.1") // yt-dlp accepts curl_cffi below 0.18 only
            install("certifi")
            install("yt-dlp") // newest release at build time
            install("yt-dlp-ejs")
            install("requests")
            install("urllib3")
            install("idna")
            install("charset-normalizer")
        }
        // Our own code keeps its source lines in tracebacks.
        pyc { src = false }
    }
    sourceSets.getByName("main") { srcDir("../third_party/tiktok-scraper") }
}
