package fr.strata.strata

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.speech.tts.TextToSpeech
import android.speech.tts.Voice
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

// US-52, US-69 : la synthèse vocale d'Android, pour « Écouter ». Elle ne démarre qu'au premier appel (une séance d'un
// cours de langue, ou sa fiche) ; les appels reçus pendant son démarrage attendent qu'elle soit prête. Chaque moteur
// (Samsung, Google) a sa synthèse ; « null » désigne celui que l'utilisateur a choisi dans Android.
class Voix(private val contexte: Context) : MethodChannel.MethodCallHandler {
    private class Synthese {
        var tts: TextToSpeech? = null
        var prete: Boolean? = null
        val enAttente = mutableListOf<() -> Unit>()
    }

    private val syntheses = mutableMapOf<String?, Synthese>()

    override fun onMethodCall(appel: MethodCall, resultat: MethodChannel.Result) {
        when (appel.method) {
            "disponible" -> quandPrete(null) { resultat.success(choisir(it, appel.argument<String>("langue")!!)) }
            "lister" -> lister(appel.argument<String>("langue")!!) { resultat.success(it) }
            "lire" -> lire(
                appel.argument<String>("texte")!!,
                appel.argument<String>("langue")!!,
                appel.argument<String>("voix"),
                appel.argument<Boolean>("lente") ?: false,
            ) { resultat.success(it) }
            "arreter" -> {
                syntheses.values.forEach { it.tts?.stop() }
                resultat.success(true)
            }
            else -> resultat.notImplemented()
        }
    }

    /** Fait [action] avec la synthèse du [moteur], une fois démarrée ; avec null si elle ne démarre pas. */
    private fun quandPrete(moteur: String?, action: (TextToSpeech?) -> Unit) {
        val s = syntheses.getOrPut(moteur) { Synthese() }
        val faire = { action(if (s.prete == true) s.tts else null) }
        if (s.prete != null) return faire()
        s.enAttente += faire
        if (s.enAttente.size > 1) return
        val fini = TextToSpeech.OnInitListener { etat ->
            s.prete = etat == TextToSpeech.SUCCESS
            val attendus = s.enAttente.toList()
            s.enAttente.clear()
            attendus.forEach { it() }
        }
        val app = contexte.applicationContext
        s.tts = if (moteur == null) TextToSpeech(app, fini) else TextToSpeech(app, fini, moteur)
    }

    /** Lit avec la [voix] choisie (« moteur|nom ») ; si elle n'est plus là, avec celle du téléphone (US-69 CA-4). */
    private fun lire(texte: String, langue: String, voix: String?, lente: Boolean, fini: (Boolean) -> Unit) {
        fun parler(s: TextToSpeech): Boolean {
            syntheses.values.forEach { if (it.tts !== s) it.tts?.stop() }
            s.setSpeechRate(vitesseAndroid() * if (lente) LENTE else 1f)
            return s.speak(texte, TextToSpeech.QUEUE_FLUSH, null, "strata") == TextToSpeech.SUCCESS
        }
        fun avecCelleDuTelephone() = quandPrete(null) { s -> fini(choisir(s, langue) && parler(s!!)) }
        val (moteur, nom) = voix?.split("|", limit = 2)?.takeIf { it.size == 2 } ?: return avecCelleDuTelephone()
        quandPrete(moteur) { s ->
            val trouvee = voixDe(s, langue).firstOrNull { it.name == nom }
            if (trouvee != null && s!!.setVoice(trouvee) == TextToSpeech.SUCCESS && parler(s)) fini(true)
            else avecCelleDuTelephone()
        }
    }

    /** La vitesse réglée dans Android : 1 au départ. */
    private fun vitesseAndroid(): Float =
        Settings.Secure.getInt(contexte.contentResolver, Settings.Secure.TTS_DEFAULT_RATE, 100) / 100f

    /** Les voix de la langue, de tous les moteurs du téléphone ; un moteur qui ne répond pas est laissé de côté. */
    private fun lister(langue: String, fini: (List<Map<String, Any>>) -> Unit) = quandPrete(null) { defaut ->
        val moteurs = defaut?.engines.orEmpty().map { it.name }
        val trouvees = mutableListOf<Map<String, Any>>()
        var restent = moteurs.size
        var rendu = false
        fun rendre() {
            if (rendu) return
            rendu = true
            fini(trouvees.toList())
        }
        if (moteurs.isEmpty()) return@quandPrete rendre()
        Handler(Looper.getMainLooper()).postDelayed({ rendre() }, ATTENTE_MS)
        for (moteur in moteurs) {
            quandPrete(moteur) { s ->
                voixDe(s, langue).forEach { trouvees += mapOf("id" to "$moteur|${it.name}", "pays" to pays(it.locale)) }
                if (--restent == 0) rendre()
            }
        }
    }

    /** Les voix de la langue installées sur le téléphone, donc sans connexion. */
    private fun voixDe(s: TextToSpeech?, langue: String): List<Voice> = try {
        val code = Locale(langue).isO3Language
        s?.voices.orEmpty().filter {
            it.locale.isO3Language == code && !it.isNetworkConnectionRequired &&
                TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features.orEmpty() &&
                // Google : « en-GB-language » n'est qu'un autre nom de l'une de ses voix.
                !it.name.endsWith("-language")
        }.sortedBy { it.name }
    } catch (e: Exception) {
        emptyList()
    }

    /** Le pays d'une voix, en deux lettres (Samsung en donne trois) ; vide si elle n'en a pas. */
    private fun pays(l: Locale): String =
        if (l.country.length != 3) l.country
        else Locale.getISOCountries().firstOrNull { Locale("", it).isO3Country == l.country } ?: l.country

    /** Choisit la voix du téléphone pour la langue, installée, donc sans connexion ; faux s'il n'y en a pas. */
    private fun choisir(s: TextToSpeech?, langue: String): Boolean {
        if (s == null) return false
        return try {
            // La voix du téléphone pour cette langue, réglée par l'utilisateur, si elle marche sans connexion.
            if (s.setLanguage(Locale(langue, PAYS[langue] ?: "")) >= TextToSpeech.LANG_AVAILABLE) {
                val v = s.voice
                if (v == null || !v.isNetworkConnectionRequired) return true
            }
            val voix = voixDe(s, langue).maxByOrNull { it.quality } ?: return false
            s.setVoice(voix) == TextToSpeech.SUCCESS
        } catch (e: Exception) {
            false
        }
    }

    fun fermer() {
        syntheses.values.forEach { it.tts?.shutdown() }
        syntheses.clear()
    }

    private companion object {
        // Le pays de l'accent, quand le téléphone propose plusieurs voix d'une même langue.
        val PAYS = mapOf("en" to "GB", "es" to "ES", "de" to "DE", "it" to "IT")
        const val LENTE = 0.7f
        const val ATTENTE_MS = 4000L
    }
}
