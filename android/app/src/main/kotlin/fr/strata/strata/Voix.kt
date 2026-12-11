package fr.strata.strata

import android.content.Context
import android.speech.tts.TextToSpeech
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

// US-52 : la synthèse vocale d'Android, pour « Écouter ». Elle ne démarre qu'au premier appel (une séance d'un cours
// de langue, ou sa fiche) ; les appels reçus pendant son démarrage attendent qu'elle soit prête.
class Voix(private val contexte: Context) : MethodChannel.MethodCallHandler {
    private var synthese: TextToSpeech? = null
    private var prete: Boolean? = null
    private val enAttente = mutableListOf<() -> Unit>()

    override fun onMethodCall(appel: MethodCall, resultat: MethodChannel.Result) {
        when (appel.method) {
            "disponible" -> quandPrete { resultat.success(choisir(appel.argument<String>("langue")!!)) }
            "lire" -> quandPrete {
                val lit = choisir(appel.argument<String>("langue")!!) &&
                    synthese!!.speak(appel.argument<String>("texte")!!, TextToSpeech.QUEUE_FLUSH, null, "strata") ==
                    TextToSpeech.SUCCESS
                resultat.success(lit)
            }
            "arreter" -> {
                synthese?.stop()
                resultat.success(true)
            }
            else -> resultat.notImplemented()
        }
    }

    private fun quandPrete(action: () -> Unit) {
        if (prete != null) return action()
        enAttente += action
        if (synthese != null) return
        synthese = TextToSpeech(contexte.applicationContext) { etat ->
            prete = etat == TextToSpeech.SUCCESS
            enAttente.forEach { it() }
            enAttente.clear()
        }
    }

    /** Choisit une voix de la langue installée sur le téléphone, donc sans connexion ; faux s'il n'y en a pas. */
    private fun choisir(langue: String): Boolean {
        val s = synthese ?: return false
        if (prete != true) return false
        return try {
            val voulue = Locale(langue, PAYS[langue] ?: "")
            val code = voulue.isO3Language
            // La voix du téléphone pour cette langue, réglée par l'utilisateur, si elle marche sans connexion.
            if (s.setLanguage(voulue) >= TextToSpeech.LANG_AVAILABLE) {
                val v = s.voice
                if (v == null || !v.isNetworkConnectionRequired) return true
            }
            val voix = s.voices.orEmpty()
                .filter {
                    it.locale.isO3Language == code && !it.isNetworkConnectionRequired &&
                        TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features.orEmpty()
                }
                .maxByOrNull { it.quality } ?: return false
            s.setVoice(voix) == TextToSpeech.SUCCESS
        } catch (e: Exception) {
            false
        }
    }

    fun fermer() {
        synthese?.shutdown()
        synthese = null
        prete = null
        enAttente.clear()
    }

    private companion object {
        // Le pays de l'accent, quand le téléphone propose plusieurs voix d'une même langue.
        val PAYS = mapOf("en" to "GB", "es" to "ES", "de" to "DE", "it" to "IT")
    }
}
