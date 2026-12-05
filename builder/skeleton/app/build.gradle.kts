plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

val appPkg = (project.findProperty("pkg") as String?) ?: "com.apkforge.generated"
val appLabel = (project.findProperty("label") as String?) ?: "Generated App"

android {
    namespace = appPkg
    compileSdk = 35
    defaultConfig {
        applicationId = appPkg
        minSdk = 24
        targetSdk = 35
        versionCode = 1
        versionName = "1.0"
        resValue("string", "app_name", appLabel)
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlin { jvmToolchain(17) }
    lint { abortOnError = false; checkReleaseBuilds = false }
}

dependencies {
    implementation("androidx.appcompat:appcompat:1.7.0")
    implementation("androidx.core:core-ktx:1.13.1")
}
