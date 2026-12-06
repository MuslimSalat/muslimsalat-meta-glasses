plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
}

// The Meta adapter: turns glasses-core's lens cards into Meta Wearables Device Access Toolkit calls (Display and Voice Invocations).
// Only the Beta (testers) build includes this module; store builds leave it out (design decision 3).
android {
    namespace = "com.muslimsalat.glasses.dat"
    compileSdk = 36
    defaultConfig {
        minSdk = 29 // the toolkit needs Android 10
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_21
        targetCompatibility = JavaVersion.VERSION_21
    }
    testOptions { unitTests.isReturnDefaultValues = true }
}
kotlin { jvmToolchain(21) }

val mwdat = "1.1.0"
dependencies {
    api(project(":glasses-core"))
    implementation("com.meta.wearable:mwdat-core:$mwdat")
    implementation("com.meta.wearable:mwdat-display:$mwdat")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.10.2")
    testImplementation("com.meta.wearable:mwdat-mockdevice:$mwdat")
    testImplementation(kotlin("test"))
    testImplementation("org.jetbrains.kotlinx:kotlinx-coroutines-test:1.10.2")
}
