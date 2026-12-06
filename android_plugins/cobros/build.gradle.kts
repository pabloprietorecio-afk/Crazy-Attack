// Copia del módulo del plugin oficial godot-google-play-billing 3.3.0 (licencia MIT, ver LICENSE),
// con la librería de Godot de nuestra versión. El AAR va a addons/GodotGooglePlayBilling/bin/.
plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
}

val pluginName = "GodotGooglePlayBilling"
val pluginPackageName = "org.godotengine.plugin.googleplaybilling"

android {
    namespace = pluginPackageName
    compileSdk = 36
    buildFeatures { buildConfig = true }
    defaultConfig {
        minSdk = 24
        manifestPlaceholders["godotPluginName"] = pluginName
        manifestPlaceholders["godotPluginPackageName"] = pluginPackageName
        buildConfigField("String", "GODOT_PLUGIN_NAME", "\"${pluginName}\"")
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
}

dependencies {
    compileOnly("org.godotengine:godot:4.7.2.stable")
    implementation("com.android.billingclient:billing-ktx:9.1.0")
}
