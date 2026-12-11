package fr.strata.strata

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.IBinder

// US-67 : service au premier plan pendant une génération. Il ne fait rien lui-même : sa présence garde à Strata sa
// connexion quand elle n'est plus à l'écran. Lancé et arrêté par MainActivity (canal « strata/travail »).
class TravailService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            enCours = true
            startForeground(ID, notification(this, 0, 0), ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
        } catch (e: IllegalStateException) {
            // Android refuse (Strata déjà hors de l'écran, quota du jour atteint) : la génération continue sans garantie.
            android.util.Log.w("strata", "US-67 : service refusé : ${e.message}")
            enCours = false
            stopSelf()
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        enCours = false
        super.onDestroy()
    }

    // Android 15 et plus : durée permise dépassée (6 h par jour).
    override fun onTimeout(startId: Int, fgsType: Int) = stopSelf()

    // Strata retirée des applications récentes : la génération est perdue avec elle.
    override fun onTaskRemoved(rootIntent: Intent?) = stopSelf()

    companion object {
        private const val CANAL = "generation"
        private const val ID = 670001

        // Pas de notification après la fin du service : elle resterait.
        private var enCours = false

        fun arreter(contexte: Context) {
            enCours = false
            contexte.stopService(Intent(contexte, TravailService::class.java))
        }

        // CA-5 : [faites] cartes rédigées sur [total] prévues ; total à 0 : inconnu. Un verbe irrégulier
        // donne une carte de plus : au-delà du total, on ne dit plus que le nombre.
        fun avancer(contexte: Context, faites: Int, total: Int) {
            if (!enCours) return
            contexte.getSystemService(NotificationManager::class.java).notify(ID, notification(contexte, faites, total))
        }

        private fun notification(contexte: Context, faites: Int, total: Int): Notification {
            contexte.getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CANAL, "Création des cartes", NotificationManager.IMPORTANCE_LOW),
            )
            val ouvrir = contexte.packageManager.getLaunchIntentForPackage(contexte.packageName)?.let {
                PendingIntent.getActivity(contexte, 0, it, PendingIntent.FLAG_IMMUTABLE)
            }
            val cartes = if (faites == 1) "1 carte" else "$faites cartes"
            return Notification.Builder(contexte, CANAL)
                .setSmallIcon(R.drawable.ic_notification)
                .setColor(0xFF001749.toInt())
                .setContentTitle("Strata crée vos cartes…")
                .apply { if (faites > 0) setContentText(if (faites <= total) "$cartes sur $total" else cartes) }
                // Rien d'écrit encore (l'IA réfléchit), ou total inconnu : la barre défile sans valeur.
                .setProgress(total, minOf(faites, total), faites == 0 || total == 0)
                .setContentIntent(ouvrir)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .build()
        }
    }
}
