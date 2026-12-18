// Les notifications d'Android du rappel du matin (US-35), par flutter_local_notifications : l'autorisation (CA-3),
// les rappels programmés, reprogrammés par Android après un redémarrage (CA-7), dépliables sur l'image de la carte
// du jour avec « Réviser » et « Plus tard » (CA-5). À l'heure pile si l'apprenant l'autorise (« Alarmes et rappels »,
// CA-8) ; sinon approximative : le Galaxy l'a livrée jusqu'à une heure après (retours du 18/12/2026).
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:app_settings/app_settings.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' show getDatabasesPath;
import 'package:timezone/timezone.dart' as tz;

import 'rappel.dart';

class NotifieurAndroid implements Notifieur {
  const NotifieurAndroid();

  static final _plugin = FlutterLocalNotificationsPlugin();

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Le canal des rappels, réglable par l'apprenant dans Android.
  static const _canal = 'rappel_du_matin';

  /// Le canal des rappels du soir (US-95), réglable à part.
  static const _canalSoir = 'rappel_du_soir';

  /// Vrai une fois les notifications préparées dans ce processus (l'application, ou la tâche de fond, US-84).
  static var _pret = false;

  @override
  Future<void> initialiser(void Function() ouvrir) async {
    _pret = true;
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notification')),
      // Toucher la notification, ou « Réviser » : l'accueil, sur la carte du jour. « Plus tard » la ferme seulement.
      onDidReceiveNotificationResponse: (reponse) {
        if (reponse.actionId == null || reponse.actionId == 'reviser') ouvrir();
      },
    );
  }

  @override
  Future<bool> autorise() async => await _android?.areNotificationsEnabled() ?? false;

  @override
  Future<bool> demanderAutorisation() async => await _android?.requestNotificationsPermission() ?? false;

  @override
  Future<void> ouvrirReglages() => AppSettings.openAppSettings(type: AppSettingsType.notification);

  @override
  Future<bool> heurePile() async => await _android?.canScheduleExactNotifications() ?? false;

  @override
  Future<bool> autoriserHeurePile() async {
    await _android?.requestExactAlarmsPermission();
    return heurePile();
  }

  @override
  Future<void> remplacer(List<(RappelPrevu, Uint8List)> rappels, {List<RappelPrevu> soirs = const []}) async {
    await _plugin.cancelAllPendingNotifications();
    final mode = await heurePile()
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    // L'image va dans un fichier de l'application : glissée dans la notification programmée, elle dépassait la
    // limite d'Android (TransactionTooLargeException, essai du 2/12/2026) ; la notification n'en garde que le chemin.
    final dossier = await getDatabasesPath();
    for (final (i, (r, image)) in rappels.indexed) {
      final chemin = p.join(dossier, 'rappel-$i.png');
      if (image.isNotEmpty) await File(chemin).writeAsBytes(image, flush: true);
      await _plugin.zonedSchedule(
        id: 100 + i,
        title: titreRappel(r),
        body: texteRappel(r),
        // L'instant absolu du rappel : l'heure locale est déjà dans [r.quand].
        scheduledDate: tz.TZDateTime.from(r.quand.toUtc(), tz.UTC),
        androidScheduleMode: mode,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _canal,
            'Rappel du matin',
            channelDescription: 'Chaque matin, les cartes à revoir.',
            icon: 'ic_notification',
            color: const Color(0xFF001749),
            category: AndroidNotificationCategory.reminder,
            styleInformation: image.isEmpty
                ? BigTextStyleInformation(texteRappel(r))
                : BigPictureStyleInformation(
                    FilePathAndroidBitmap(chemin),
                    contentTitle: titreRappel(r),
                    summaryText: texteRappel(r),
                  ),
            actions: const [
              AndroidNotificationAction('reviser', 'Réviser', showsUserInterface: true),
              AndroidNotificationAction('plus_tard', 'Plus tard'),
            ],
          ),
        ),
      );
    }
    // Les rappels du soir (US-95) : la toucher ouvre l'accueil.
    for (final (i, r) in soirs.indexed) {
      await _plugin.zonedSchedule(
        id: 300 + i,
        title: titreRappelSoir(r),
        body: texteRappelSoir(r),
        scheduledDate: tz.TZDateTime.from(r.quand.toUtc(), tz.UTC),
        androidScheduleMode: mode,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _canalSoir,
            'Rappel du soir',
            channelDescription: 'Le soir, quand la séance du jour n’est pas terminée.',
            icon: 'ic_notification',
            color: const Color(0xFF001749),
            category: AndroidNotificationCategory.reminder,
            styleInformation: BigTextStyleInformation(texteRappelSoir(r)),
          ),
        ),
      );
    }
  }
}

/// « Cartes de « module » prêtes à vérifier » (US-84 CA-3), envoyée par l'application ou par la tâche de fond. La
/// toucher ouvre Strata.
Future<void> annoncerCartesPretes(String nomModule) async {
  if (!NotifieurAndroid._pret) {
    NotifieurAndroid._pret = true;
    await NotifieurAndroid._plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notification')),
    );
  }
  await NotifieurAndroid._plugin.show(
    id: 200 + nomModule.hashCode.abs() % 1000,
    title: 'Cartes de « $nomModule » prêtes à vérifier',
    body: 'La génération en différé est finie.',
    notificationDetails: const NotificationDetails(
      android: AndroidNotificationDetails(
        'cartes_pretes',
        'Cartes prêtes',
        channelDescription: 'Les cartes générées en différé sont prêtes à vérifier.',
        icon: 'ic_notification',
        color: Color(0xFF001749),
      ),
    ),
  );
}
