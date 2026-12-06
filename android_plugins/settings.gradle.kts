// Plugins de Android de Crazy Attack (se compilan en GitHub Actions; ver build-apk.yml).
//  anuncios: anuncios con recompensa de AdMob + consentimiento (UMP). Propio.
//  cobros: Google Play Billing, copia del plugin oficial godot-google-play-billing 3.3.0 (MIT).
pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}
rootProject.name = "CrazyAttackPlugins"
include(":anuncios", ":cobros")
