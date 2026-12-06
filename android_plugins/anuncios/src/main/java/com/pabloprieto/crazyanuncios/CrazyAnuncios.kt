package com.pabloprieto.crazyanuncios

import android.util.Log
import com.google.android.gms.ads.AdError
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.FullScreenContentCallback
import com.google.android.gms.ads.LoadAdError
import com.google.android.gms.ads.MobileAds
import com.google.android.gms.ads.interstitial.InterstitialAd
import com.google.android.gms.ads.interstitial.InterstitialAdLoadCallback
import com.google.android.gms.ads.rewarded.RewardedAd
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback
import com.google.android.ump.ConsentInformation
import com.google.android.ump.ConsentRequestParameters
import com.google.android.ump.UserMessagingPlatform
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Anuncios con recompensa de AdMob para Crazy Attack (plugin v2 de Godot).
 *
 * Desde GDScript: Engine.get_singleton("CrazyAnuncios")
 *   iniciar(bloque, pruebas)  pide el consentimiento (UMP, obligatorio en la UE), arranca AdMob y carga uno
 *   esta_listo() -> bool      hay un anuncio cargado
 *   mostrar() -> bool         lo enseña (false si no había ninguno)
 *   cargar()                  vuelve a pedir uno (se hace solo tras cada anuncio)
 *   pide_privacidad() -> bool hay que ofrecer «Opciones de privacidad» en el juego
 *   privacidad()              abre ese formulario
 *   iniciar_intersticial(bloque)  anuncios normales a pantalla completa (entre misiones)
 *   intersticial_listo() -> bool, mostrar_intersticial() -> bool
 * Señales: listo, fallo_carga(msg), recompensa(tipo, cantidad), cerrado, fallo_mostrar(msg),
 *   inter_cerrado (también si no se pudo enseñar)
 */
class CrazyAnuncios(godot: Godot) : GodotPlugin(godot) {
    private val tag = "CrazyAnuncios"
    private var anuncio: RewardedAd? = null
    private var bloque: String = ""
    private var cargando = false
    private val iniciado = AtomicBoolean(false)
    private var consentimiento: ConsentInformation? = null
    private var inter: InterstitialAd? = null
    private var bloqueInter: String = ""
    private var cargandoInter = false

    override fun getPluginName() = "CrazyAnuncios"

    override fun getPluginSignals(): MutableSet<SignalInfo> = mutableSetOf(
        SignalInfo("listo"),
        SignalInfo("fallo_carga", String::class.java),
        SignalInfo("recompensa", String::class.java, Integer::class.java),
        SignalInfo("cerrado"),
        SignalInfo("fallo_mostrar", String::class.java),
        SignalInfo("inter_cerrado"),
    )

    @UsedByGodot
    fun iniciar(bloqueAnuncio: String, pruebas: Boolean) {
        bloque = bloqueAnuncio
        val act = activity ?: return
        runOnUiThread {
            val info = UserMessagingPlatform.getConsentInformation(act)
            consentimiento = info
            val params = ConsentRequestParameters.Builder().build()
            info.requestConsentInfoUpdate(act, params, {
                UserMessagingPlatform.loadAndShowConsentFormIfRequired(act) { err ->
                    if (err != null) Log.w(tag, "Formulario de consentimiento: ${err.message}")
                    if (info.canRequestAds() || pruebas) arrancar()
                }
            }, { err ->
                Log.w(tag, "Consentimiento sin actualizar: ${err.message}")
                // con los anuncios de prueba se sigue igual, para poder probar sin cuenta de AdMob
                if (info.canRequestAds() || pruebas) arrancar()
            })
            // si ya había consentimiento de otra vez, no hace falta esperar
            if (info.canRequestAds()) arrancar()
        }
    }

    private fun arrancar() {
        if (!iniciado.compareAndSet(false, true)) return
        val act = activity ?: return
        Thread {
            MobileAds.initialize(act) { runOnUiThread { cargar(); cargarInter() } }
        }.start()
    }

    @UsedByGodot
    fun cargar() {
        val act = activity ?: return
        runOnUiThread {
            if (!iniciado.get() || cargando || anuncio != null || bloque.isEmpty()) return@runOnUiThread
            cargando = true
            RewardedAd.load(act, bloque, AdRequest.Builder().build(), object : RewardedAdLoadCallback() {
                override fun onAdLoaded(ad: RewardedAd) {
                    cargando = false
                    anuncio = ad
                    emitSignal("listo")
                }

                override fun onAdFailedToLoad(error: LoadAdError) {
                    cargando = false
                    anuncio = null
                    emitSignal("fallo_carga", "${error.code}: ${error.message}")
                }
            })
        }
    }

    @UsedByGodot
    fun esta_listo(): Boolean = anuncio != null

    @UsedByGodot
    fun iniciar_intersticial(bloqueAnuncio: String) {
        bloqueInter = bloqueAnuncio
        cargarInter()
    }

    private fun cargarInter() {
        val act = activity ?: return
        runOnUiThread {
            if (!iniciado.get() || cargandoInter || inter != null || bloqueInter.isEmpty()) return@runOnUiThread
            cargandoInter = true
            InterstitialAd.load(act, bloqueInter, AdRequest.Builder().build(), object : InterstitialAdLoadCallback() {
                override fun onAdLoaded(ad: InterstitialAd) {
                    cargandoInter = false
                    inter = ad
                }

                override fun onAdFailedToLoad(error: LoadAdError) {
                    cargandoInter = false
                    inter = null
                    Log.w(tag, "Intersticial sin cargar: ${error.message}")
                }
            })
        }
    }

    @UsedByGodot
    fun intersticial_listo(): Boolean = inter != null

    @UsedByGodot
    fun mostrar_intersticial(): Boolean {
        val act = activity ?: return false
        val ad = inter ?: return false
        inter = null
        runOnUiThread {
            ad.fullScreenContentCallback = object : FullScreenContentCallback() {
                override fun onAdDismissedFullScreenContent() {
                    emitSignal("inter_cerrado")
                    cargarInter()
                }

                override fun onAdFailedToShowFullScreenContent(error: AdError) {
                    emitSignal("inter_cerrado")
                    cargarInter()
                }
            }
            ad.show(act)
        }
        return true
    }

    @UsedByGodot
    fun mostrar(): Boolean {
        val act = activity ?: return false
        val ad = anuncio ?: return false
        anuncio = null
        runOnUiThread {
            ad.fullScreenContentCallback = object : FullScreenContentCallback() {
                override fun onAdDismissedFullScreenContent() {
                    emitSignal("cerrado")
                    cargar()
                }

                override fun onAdFailedToShowFullScreenContent(error: AdError) {
                    emitSignal("fallo_mostrar", "${error.code}: ${error.message}")
                    cargar()
                }
            }
            ad.show(act) { item -> emitSignal("recompensa", item.type, item.amount) }
        }
        return true
    }

    @UsedByGodot
    fun pide_privacidad(): Boolean =
        consentimiento?.privacyOptionsRequirementStatus == ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED

    @UsedByGodot
    fun privacidad() {
        val act = activity ?: return
        runOnUiThread {
            UserMessagingPlatform.showPrivacyOptionsForm(act) { err ->
                if (err != null) Log.w(tag, "Opciones de privacidad: ${err.message}")
            }
        }
    }
}
