package fr.strata.strata

import android.app.Activity
import android.content.Intent
import android.os.Bundle

// US-55 CA-1 : « Strata » dans « Partager » et dans le menu de sélection d'un texte. Sans écran, elle passe le texte à
// MainActivity, dans la seule tâche de Strata : une seconde copie de l'application, ouverte dans l'application qui
// partage, abîmerait une génération en cours (la base et le générateur supposent une seule application ouverte).
class PartageActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val texte = intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT) ?: intent.getCharSequenceExtra(Intent.EXTRA_TEXT)
        if (!texte.isNullOrBlank()) {
            // La même intention que l'icône du lanceur, au texte près : Android retrouve la tâche ouverte.
            startActivity(
                Intent(this, MainActivity::class.java)
                    .setAction(Intent.ACTION_MAIN)
                    .addCategory(Intent.CATEGORY_LAUNCHER)
                    .putExtra(MainActivity.TEXTE_PARTAGE, texte.toString().take(2000))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            )
        }
        finish()
    }
}
