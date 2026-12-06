plugins { kotlin("jvm") }

// The rules for the glasses (which sound, what to say, what each lens card shows), with no Android or Meta dependency.
// The Android app includes it; the Meta toolkit adapter is a separate module added later.
kotlin { jvmToolchain(21) }
dependencies { testImplementation(kotlin("test")) }
tasks.test { useJUnitPlatform() }
