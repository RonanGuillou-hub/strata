package fr.strata.strata

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.LinkedBlockingQueue
import kotlin.concurrent.thread

// US-65 : lire une phrase à voix haute. Strata enregistre la voix et la donne, à mesure, à la reconnaissance vocale
// d'Android ; l'enregistrement reste dans le dossier provisoire de l'application, pour se réécouter, jusqu'à la carte
// suivante. Une seule écoute à la fois.
class Ecoute(private val activite: Activity, private val canal: MethodChannel) : MethodChannel.MethodCallHandler {
    private val principal = Handler(Looper.getMainLooper())
    private val dossier = File(activite.cacheDir, "lecture")
    private var lecteur: MediaPlayer? = null
    private var attendPermission: ((Boolean) -> Unit)? = null
    private var seance: Seance? = null

    init {
        effacer() // un plantage a pu en laisser
    }

    override fun onMethodCall(appel: MethodCall, resultat: MethodChannel.Result) {
        when (appel.method) {
            "disponible" -> resultat.success(SpeechRecognizer.isRecognitionAvailable(activite))
            "ecouter" -> ecouter(appel.argument<String>("langue")!!, resultat)
            "finir" -> {
                seance?.finirDeParler()
                resultat.success(null)
            }
            "annuler" -> {
                seance?.rendre(mapOf("erreur" to "annulee"))
                resultat.success(null)
            }
            "rejouer" -> resultat.success(rejouer(appel.argument<String>("son")!!))
            "arreterSon" -> {
                arreterSon()
                resultat.success(null)
            }
            "effacer" -> {
                seance?.rendre(mapOf("erreur" to "annulee"))
                arreterSon()
                effacer()
                resultat.success(null)
            }
            else -> resultat.notImplemented()
        }
    }

    private fun ecouter(langue: String, resultat: MethodChannel.Result) {
        if (seance != null || attendPermission != null) return resultat.success(mapOf("erreur" to "echec"))
        arreterSon()
        fun commencer(permis: Boolean) {
            if (!permis) return resultat.success(mapOf("erreur" to "micro"))
            seance = Seance(langue) {
                seance = null
                resultat.success(it)
            }.also { it.commencer() }
        }
        if (activite.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
            return commencer(true)
        }
        attendPermission = ::commencer
        activite.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), DEMANDE_MICRO)
    }

    fun permission(demande: Int, reponses: IntArray) {
        if (demande != DEMANDE_MICRO) return
        val suite = attendPermission ?: return
        attendPermission = null
        suite(reponses.firstOrNull() == PackageManager.PERMISSION_GRANTED)
    }

    /** Strata n'est plus à l'écran : plus de micro. */
    fun masquer() {
        seance?.rendre(mapOf("erreur" to "annulee"))
        arreterSon()
    }

    fun fermer() {
        masquer()
        effacer()
    }

    private fun rejouer(son: String): Boolean {
        arreterSon()
        val fichier = File(dossier, File(son).name)
        if (!fichier.exists()) return false
        return try {
            lecteur = MediaPlayer().apply {
                setDataSource(fichier.path)
                prepare()
                start()
            }
            true
        } catch (e: Exception) {
            arreterSon()
            false
        }
    }

    private fun arreterSon() {
        lecteur?.release()
        lecteur = null
    }

    private fun effacer() {
        dossier.listFiles()?.forEach { it.delete() }
    }

    /** Une écoute : le micro vers le fichier et vers la reconnaissance ; [fin] reçoit son résultat, une fois. */
    private inner class Seance(private val langue: String, private val fin: (Map<String, String>) -> Unit) {
        private val fichier = File(dossier.apply { mkdirs() }, "${System.currentTimeMillis()}.wav")
        private var reconnaissance: SpeechRecognizer? = null
        private var sortie: ParcelFileDescriptor? = null
        private var partiel = ""
        private var rendu = false
        @Volatile private var enregistre = true
        private val blocs = LinkedBlockingQueue<ByteArray>()

        @SuppressLint("MissingPermission")
        fun commencer() {
            try {
                val micro = AudioRecord(
                    MediaRecorder.AudioSource.VOICE_RECOGNITION, HZ, AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT, HZ * 4,
                )
                check(micro.state == AudioRecord.STATE_INITIALIZED)
                val (lire, ecrire) = ParcelFileDescriptor.createPipe()
                sortie = lire
                micro.startRecording()
                thread { enregistrer(micro) }
                thread { transmettre(ecrire) }
                reconnaissance = SpeechRecognizer.createSpeechRecognizer(activite).apply {
                    setRecognitionListener(auditeur)
                    startListening(demande(lire))
                }
                canal.invokeMethod("debut", null)
                principal.postDelayed({ finirDeParler() }, PAROLE_MAX_MS)
            } catch (e: Exception) {
                rendre(mapOf("erreur" to "echec"))
            }
        }

        private fun demande(son: ParcelFileDescriptor) = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE, LANGUES[langue] ?: langue)
            .putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE, son)
            .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_CHANNEL_COUNT, 1)
            .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_ENCODING, AudioFormat.ENCODING_PCM_16BIT)
            .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_SAMPLING_RATE, HZ)

        private fun enregistrer(micro: AudioRecord) {
            try {
                RandomAccessFile(fichier, "rw").use { f ->
                    f.write(ByteArray(ENTETE))
                    var total = 0
                    while (enregistre) {
                        val bloc = ByteArray(3200)
                        val n = micro.read(bloc, 0, bloc.size)
                        if (n <= 0) break
                        f.write(bloc, 0, n)
                        total += n
                        blocs.put(bloc.copyOf(n))
                    }
                    f.seek(0)
                    f.write(enteteWav(total))
                }
            } catch (e: IOException) {
                // Pas de place : la reconnaissance conclut avec ce qu’elle a, sans réécoute.
                fichier.delete()
            } finally {
                micro.stop()
                micro.release()
                // Un silence : la reconnaissance sait que la phrase est finie.
                blocs.put(ByteArray(HZ * 3))
                blocs.put(ByteArray(0))
            }
        }

        private fun transmettre(ecrire: ParcelFileDescriptor) {
            try {
                ParcelFileDescriptor.AutoCloseOutputStream(ecrire).use { s ->
                    while (true) {
                        val bloc = blocs.take()
                        if (bloc.isEmpty()) break
                        s.write(bloc)
                    }
                }
            } catch (e: IOException) {
                // La reconnaissance a fini d'écouter.
            }
        }

        /** « J'ai fini » : le micro s'arrête ; la reconnaissance a quelques secondes pour conclure. */
        fun finirDeParler() {
            if (rendu || !enregistre) return
            enregistre = false
            principal.postDelayed({ conclure() }, CONCLUSION_MAX_MS)
        }

        /** Le dernier texte compris : certains téléphones ne le donnent qu'en cours de route (essai de CA-1). */
        private fun conclure(texte: String? = null, erreur: String = "rien") {
            val compris = texte?.takeIf { it.isNotBlank() } ?: partiel
            rendre(
                if (compris.isBlank()) mapOf("erreur" to erreur)
                else mapOf("texte" to compris, "son" to fichier.name),
            )
        }

        fun rendre(resultat: Map<String, String>) {
            if (rendu) return
            rendu = true
            enregistre = false
            reconnaissance?.destroy()
            sortie?.close()
            // Le temps que le fichier soit fermé, pour le réécouter aussitôt.
            principal.postDelayed({ fin(resultat) }, 250)
        }

        private val auditeur = object : RecognitionListener {
            override fun onResults(b: Bundle) = conclure(texteDe(b))

            override fun onPartialResults(b: Bundle) {
                if (rendu) return
                texteDe(b)?.takeIf { it.isNotBlank() }?.let {
                    partiel = it
                    canal.invokeMethod("partiel", it)
                }
            }

            override fun onError(code: Int) = conclure(
                erreur = when (code) {
                    SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "rien"
                    SpeechRecognizer.ERROR_NETWORK, SpeechRecognizer.ERROR_NETWORK_TIMEOUT, SpeechRecognizer.ERROR_SERVER -> "connexion"
                    SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "micro"
                    SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED, SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE -> "langue"
                    else -> "echec"
                },
            )

            override fun onReadyForSpeech(b: Bundle?) {}
            override fun onBeginningOfSpeech() {}
            override fun onRmsChanged(v: Float) {}
            override fun onBufferReceived(b: ByteArray?) {}
            override fun onEndOfSpeech() {}
            override fun onEvent(t: Int, b: Bundle?) {}
        }

        private fun texteDe(b: Bundle) = b.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()
    }

    private companion object {
        const val DEMANDE_MICRO = 6500
        const val HZ = 16000
        const val ENTETE = 44
        const val PAROLE_MAX_MS = 20000L
        const val CONCLUSION_MAX_MS = 6000L
        val LANGUES = mapOf("en" to "en-US", "es" to "es-ES", "de" to "de-DE", "it" to "it-IT")

        /** L'en-tête d'un fichier WAV : son brut, une voie, 16 bits. */
        fun enteteWav(octets: Int): ByteArray = ByteBuffer.allocate(ENTETE).order(ByteOrder.LITTLE_ENDIAN).apply {
            put("RIFF".toByteArray()).putInt(36 + octets).put("WAVEfmt ".toByteArray()).putInt(16)
            putShort(1).putShort(1).putInt(HZ).putInt(HZ * 2).putShort(2).putShort(16)
            put("data".toByteArray()).putInt(octets)
        }.array()
    }
}
