package fr.strata.strata

import android.content.Intent
import android.os.Bundle
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// US-44 CA-3 : « Installer » ouvre App Tester, l'application de Firebase qui installe les versions d'essai ;
// faux s'il n'est pas sur le téléphone (déclaré dans <queries> du manifeste, sinon Android 11+ ne le voit pas).
class MainActivity : FlutterActivity() {
    private var voix: Voix? = null
    private var ecoute: Ecoute? = null

    // US-55 : le texte partagé, jusqu'à ce que Dart le prenne.
    private var texte: String? = null
    private var partage: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Pas au retour sur une activité recréée : le même texte reviendrait.
        if (savedInstanceState == null) garder(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (garder(intent)) partage?.invokeMethod("arrive", null)
    }

    // US-86 : le fichier reçu (sa copie et son nom), jusqu'à ce que Dart le prenne.
    private var fichier: Map<String, String>? = null

    private fun garder(intention: Intent): Boolean {
        if (intention.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return false
        val chemin = intention.getStringExtra(FICHIER_PARTAGE)
        if (chemin != null) {
            fichier = mapOf("chemin" to chemin, "nom" to (intention.getStringExtra(NOM_FICHIER) ?: "fichier reçu"))
            intention.removeExtra(FICHIER_PARTAGE)
            return true
        }
        texte = intention.getStringExtra(TEXTE_PARTAGE) ?: return false
        intention.removeExtra(TEXTE_PARTAGE)
        return true
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        voix = Voix(this).also { MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "strata/voix").setMethodCallHandler(it) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "strata/ecoute").let { canal ->
            ecoute = Ecoute(this, canal).also { canal.setMethodCallHandler(it) }
        }
        partage = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "strata/partage").also {
            it.setMethodCallHandler { appel, resultat ->
                when (appel.method) {
                    "prendre" -> resultat.success(texte.also { texte = null })
                    "prendreFichier" -> resultat.success(fichier.also { fichier = null })
                    // Retour à l'application d'où venait le texte.
                    "fermer" -> {
                        appel.argument<String>("message")?.let { m -> Toast.makeText(applicationContext, m, Toast.LENGTH_LONG).show() }
                        resultat.success(moveTaskToBack(true))
                    }
                    else -> resultat.notImplemented()
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "strata/travail").setMethodCallHandler { appel, resultat ->
            when (appel.method) {
                "commencer" -> try {
                    startService(Intent(this, TravailService::class.java))
                    resultat.success(null)
                } catch (e: IllegalStateException) {
                    resultat.error("refus", e.message, null)
                }
                "avancer" -> {
                    TravailService.avancer(this, appel.argument<Int>("faites") ?: 0, appel.argument<Int>("total") ?: 0)
                    resultat.success(null)
                }
                "terminer" -> {
                    TravailService.arreter(this)
                    resultat.success(null)
                }
                else -> resultat.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "strata/app_tester").setMethodCallHandler { appel, resultat ->
            if (appel.method != "ouvrir") return@setMethodCallHandler resultat.notImplemented()
            val intention = packageManager.getLaunchIntentForPackage(APP_TESTER)
            if (intention == null) {
                resultat.success(false)
            } else {
                startActivity(intention)
                resultat.success(true)
            }
        }
    }

    override fun onRequestPermissionsResult(demande: Int, permissions: Array<out String>, reponses: IntArray) {
        super.onRequestPermissionsResult(demande, permissions, reponses)
        ecoute?.permission(demande, reponses)
    }

    override fun onStop() {
        ecoute?.masquer()
        super.onStop()
    }

    override fun onDestroy() {
        voix?.fermer()
        ecoute?.fermer()
        // Sans écran, plus de génération (US-67).
        if (isFinishing) TravailService.arreter(this)
        super.onDestroy()
    }

    companion object {
        const val TEXTE_PARTAGE = "fr.strata.texte_partage"
        const val FICHIER_PARTAGE = "fr.strata.fichier_partage"
        const val NOM_FICHIER = "fr.strata.nom_fichier"
        private const val APP_TESTER = "dev.firebase.appdistribution"
    }
}
