// Plugin propio: anuncios con recompensa de AdMob y formulario de consentimiento (UMP).
// El AAR va a addons/crazy_anuncios/bin/; las dependencias las añade addons/crazy_anuncios/export_plugin.gd.
plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "com.pabloprieto.crazyanuncios"
    compileSdk = 36
    defaultConfig { minSdk = 24 }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
}

dependencies {
    compileOnly("org.godotengine:godot:4.7.2.stable")
    // las mismas versiones que pide export_plugin.gd (si se cambian, cambiarlas allí también)
    implementation("com.google.android.gms:play-services-ads:25.5.0")
    implementation("com.google.android.ump:user-messaging-platform:4.0.0")
}
