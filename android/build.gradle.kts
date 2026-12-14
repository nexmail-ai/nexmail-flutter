group = "ai.nexmail.flutter"
version = "0.1.0"

buildscript {
    repositories {
        google()
        mavenCentral()
    }
    dependencies { classpath("com.android.tools.build:gradle:8.11.1") }
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

plugins { id("com.android.library") }

android {
    namespace = "ai.nexmail.flutter"
    compileSdk = 36
    defaultConfig { minSdk = 24 }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }
}

dependencies { implementation("ai.nexmail:push:0.1.0") }
