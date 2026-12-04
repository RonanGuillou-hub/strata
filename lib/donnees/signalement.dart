// Signaler un problème (US-41) : une capture de l'écran concerné, gardée en mémoire, et un message prérempli envoyé
// par l'application de messagerie du téléphone, à l'adresse fixée à la construction (CA-5). Jamais la clé d'accès
// (CA-6).
import 'dart:io';
import 'dart:typed_data';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_email_sender/flutter_email_sender.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import 'cle_acces.dart';
import 'modeles_ia.dart';
import 'plantages.dart' show Rapporteur, PlantageStrata;

/// Le message prêt à partir.
class MessageSignalement {
  const MessageSignalement({required this.destinataire, required this.objet, required this.corps, this.capture});
  final String destinataire;
  final String objet;
  final String corps;

  /// L'image PNG de l'écran ; null si « Joindre la capture » est décoché.
  final Uint8List? capture;
}

/// Le nom d'un écran tel qu'un testeur le reconnaît, d'après le type de l'écran construit (« EcranFicheModule »).
String nomEcran(String type) => switch (type) {
  'Accueil' || 'EcranAccueil' => 'Accueil',
  'EcranFicheModule' => 'Module',
  'EcranModulesDuCours' => 'Modules du cours',
  'EcranFicheCours' => 'Cours',
  'EcranAssistantModule' => 'Nouveau module',
  'EcranVerification' => 'Vérification',
  'EcranCartesDuModule' || 'EcranCarteChoisie' => 'Cartes du module',
  'EcranSeance' => 'Séance',
  'EcranSeanceRevue' || 'EcranCarteRevue' => 'Séance revue',
  'EcranParametres' => 'Paramètres',
  _ => 'Strata',
};

/// Le message prérempli (CA-4) : un espace pour décrire le problème, puis ce qui aide à le comprendre. Ni clé
/// d'accès, ni contenu de cours (CA-6).
String corpsSignalement({
  required String version,
  required String service,
  required String appareil,
  required String ecran,
  required String? derniereErreur,
}) =>
    'Décrivez le problème ici (ce que vous faisiez, ce qui s’est passé) :\n\n\n\n'
    '—\n'
    '$version\n'
    'Service d’IA : $service\n'
    '$appareil\n'
    'Écran : $ecran\n'
    'Dernière erreur de génération : ${derniereErreur ?? 'aucune'}\n';

/// Le service de signalement de l'application : il suit l'écran ouvert, prend la capture au bon moment, et prépare
/// puis envoie le message. Ses accès au téléphone sont remplaçables dans les tests.
class Signalement implements Rapporteur {
  Signalement({
    required this.adresse,
    required this.capturer,
    Future<String> Function()? version,
    Future<String> Function()? appareil,
    Future<void> Function(MessageSignalement)? envoyer,
  }) : _version = version ?? _versionInstallee,
       _appareil = appareil ?? _appareilAndroid,
       _envoyer = envoyer ?? _envoyerParMessagerie;

  /// L'adresse du destinataire, fixée à la construction (CA-5).
  final String adresse;

  /// Prend l'image de l'écran affiché ; null si elle n'a pas pu être prise.
  final Future<Uint8List?> Function() capturer;
  final Future<String> Function() _version;
  final Future<String> Function() _appareil;
  final Future<void> Function(MessageSignalement) _envoyer;

  /// Le fournisseur et le modèle du service d'IA de la clé ; posé par l'accueil, qui a la clé (CA-4).
  Future<String> Function()? service;

  /// La cause du dernier échec de génération ; posée par l'accueil, qui a le générateur (CA-4).
  String? Function()? derniereErreur;

  String _ecran = 'Accueil';
  String _ecranCapture = 'Accueil';
  Uint8List? _capture;

  /// L'image prise par [prendre], et l'écran qu'elle montre.
  Uint8List? get capture => _capture;
  String get ecranCapture => _ecranCapture;

  /// Suit l'écran ouvert (même observateur que les rapports de plantage, T-13).
  @override
  void ecran(String nom) => _ecran = nomEcran(nom);

  @override
  Future<void> erreur(PlantageStrata plantage, StackTrace? pile, {bool fatale = false}) async {}

  /// Prend la capture de l'écran affiché maintenant : à l'appui sur le drapeau de la barre du haut, ou à
  /// l'arrivée d'une notification d'erreur (CA-3). Elle reste en mémoire, jamais dans la base.
  Future<void> prendre() async {
    _ecranCapture = _ecran;
    _capture = await capturer();
  }

  /// Le message prêt à partir, avec ou sans la capture.
  Future<MessageSignalement> preparer({required bool joindre}) async {
    final version = await _version();
    return MessageSignalement(
      destinataire: adresse,
      objet: '$version : signalement',
      corps: corpsSignalement(
        version: version,
        service: await service?.call() ?? 'aucune clé',
        appareil: await _appareil(),
        ecran: _ecranCapture,
        derniereErreur: derniereErreur?.call(),
      ),
      capture: joindre ? _capture : null,
    );
  }

  /// Ouvre l'application de messagerie, le message prérempli. Lève une exception sans application de messagerie.
  Future<void> envoyer({required bool joindre}) async => _envoyer(await preparer(joindre: joindre));
}

/// « Claude, modèle claude-opus-5-5 » : le service de la clé enregistrée et le modèle qui génère les cartes, celui
/// choisi dans Paramètres (US-39) ou, sans choix, celui de la construction.
String serviceDeCle(CleEnregistree? cle, {String? modele}) => switch (cle?.fournisseur) {
  null => 'aucune clé',
  final f => '${f.nomCourt}, modèle ${modele ?? modeleParDefaut(f)}',
};

Future<String> _versionInstallee() async {
  final p = await PackageInfo.fromPlatform();
  return 'Strata ${p.version} (${p.buildNumber})';
}

Future<String> _appareilAndroid() async {
  final a = await DeviceInfoPlugin().androidInfo;
  return 'Android ${a.version.release}, ${a.manufacturer} ${a.model}';
}

/// La capture devient un fichier le temps de l'envoi (une pièce jointe en exige un), dans le cache de l'application.
Future<void> _envoyerParMessagerie(MessageSignalement m) async {
  final pieces = <String>[];
  if (m.capture case final image?) {
    final fichier = File('${(await getTemporaryDirectory()).path}/strata-capture.png');
    await fichier.writeAsBytes(image, flush: true);
    pieces.add(fichier.path);
  }
  await FlutterEmailSender.send(
    Email(recipients: [m.destinataire], subject: m.objet, body: m.corps, attachmentPaths: pieces, isHTML: false),
  );
}

/// Rend le service de signalement accessible à tout l'arbre (drapeau des barres du haut, notifications d'erreur).
class PorteSignalement extends InheritedWidget {
  const PorteSignalement({super.key, required this.signalement, required super.child});
  final Signalement signalement;

  /// Le service, ou null s'il n'y en a pas (pas d'adresse à la construction : pas de « Signaler », CA-5).
  static Signalement? de(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PorteSignalement>()?.signalement;

  @override
  bool updateShouldNotify(PorteSignalement ancien) => ancien.signalement != signalement;
}
