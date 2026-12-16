package fr.strata.strata

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import java.io.File

// US-55 CA-1 : « Strata » dans « Partager » et dans le menu de sélection d'un texte. Sans écran, elle passe le texte à
// MainActivity, dans la seule tâche de Strata : une seconde copie de l'application, ouverte dans l'application qui
// partage, abîmerait une génération en cours (la base et le générateur supposent une seule application ouverte).
class PartageActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // US-86 CA-3 : un fichier ouvert ou partagé vers Strata, copié pour Dart, qui en vérifie le contenu.
        val uri: Uri? = when (intent.action) {
            Intent.ACTION_VIEW -> intent.data
            Intent.ACTION_SEND -> if (intent.type == "text/plain") null
                else @Suppress("DEPRECATION") intent.getParcelableExtra(Intent.EXTRA_STREAM)
            else -> null
        }
        if (uri != null) {
            val nom = nomDe(uri)
            val copie = File(cacheDir, "fichier-recu")
            try {
                contentResolver.openInputStream(uri)?.use { entree ->
                    copie.outputStream().use { sortie ->
                        // Un cours fait une centaine de Ko : au-delà de 20 Mo, ce n'en est pas un.
                        val tampon = ByteArray(64 * 1024)
                        var total = 0L
                        while (true) {
                            val lus = entree.read(tampon)
                            if (lus < 0) break
                            total += lus
                            if (total > 20L * 1024 * 1024) break
                            sortie.write(tampon, 0, lus)
                        }
                    }
                }
                ouvrirStrata { it.putExtra(MainActivity.FICHIER_PARTAGE, copie.path).putExtra(MainActivity.NOM_FICHIER, nom) }
            } catch (e: Exception) {
                android.util.Log.w("Strata", "US-86 fichier illisible : ${e.javaClass.simpleName}")
            }
            finish()
            return
        }
        val texte = intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT) ?: intent.getCharSequenceExtra(Intent.EXTRA_TEXT)
        if (!texte.isNullOrBlank()) {
            ouvrirStrata { it.putExtra(MainActivity.TEXTE_PARTAGE, texte.toString().take(2000)) }
        }
        finish()
    }

    /// La même intention que l'icône du lanceur, au contenu près : Android retrouve la tâche ouverte.
    private fun ouvrirStrata(contenu: (Intent) -> Intent) {
        startActivity(
            contenu(
                Intent(this, MainActivity::class.java)
                    .setAction(Intent.ACTION_MAIN)
                    .addCategory(Intent.CATEGORY_LAUNCHER)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            ),
        )
    }

    /// Le nom du fichier, pour l'aperçu (« Python.strata ») ; « fichier reçu » si l'application ne le dit pas.
    private fun nomDe(uri: Uri): String = try {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) c.getString(0) else null
        }
    } catch (e: Exception) {
        null
    } ?: uri.lastPathSegment ?: "fichier reçu"

}
