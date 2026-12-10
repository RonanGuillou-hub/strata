package fr.strata.strata

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// US-44 CA-3 : « Installer » ouvre App Tester, l'application de Firebase qui installe les versions d'essai ;
// faux s'il n'est pas sur le téléphone (déclaré dans <queries> du manifeste, sinon Android 11+ ne le voit pas).
class MainActivity : FlutterActivity() {
    private var voix: Voix? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        voix = Voix(this).also { MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "strata/voix").setMethodCallHandler(it) }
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

    override fun onDestroy() {
        voix?.fermer()
        super.onDestroy()
    }

    private companion object {
        const val APP_TESTER = "dev.firebase.appdistribution"
    }
}
