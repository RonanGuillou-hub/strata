// Choisir un fichier par le sélecteur d'Android (US-03 CA-2, DT-05) et le lire sans figer l'écran (ENF-04).
import 'dart:isolate';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:material_ui/material_ui.dart' show debugPrint;

import '../donnees/lecture_ressources.dart';

/// Le fichier choisi : son nom et son contenu.
class FichierChoisi {
  const FichierChoisi(this.nom, this.octets);
  final String nom;
  final Uint8List octets;
}

/// Ouvre le sélecteur de fichiers ; null si l'auteur le ferme sans choisir (CA-9).
typedef ChoisirFichier = Future<FichierChoisi?> Function();

/// Lit et découpe le fichier choisi ; lève une [RessourceRefusee].
typedef LireFichier = Future<RessourceLue> Function(String codeType, String nom, Uint8List octets);

/// Sélecteur d'Android, sans filtre : Android ne connaît pas l'extension .ipynb (spike T-06), ni toujours .md ; le type se
/// reconnaît à l'extension après le choix (US-03 CA-2). OneDrive y figure s'il est installé.
Future<FichierChoisi?> choisirAvecAndroid() async {
  final fichier = await FilePicker.pickFile();
  if (fichier == null) return null;
  return FichierChoisi(fichier.name, await fichier.readAsBytes());
}

/// Envoie [octets], sous le nom [nom], là où l'apprenant le choisit (US-34 CA-2) ; false s'il renonce.
typedef EnregistrerFichier = Future<bool> Function(String nom, Uint8List octets);

/// Envoie le fichier d'un cours (US-86 CA-1), avec l'objet et le message d'un courriel, que l'apprenant peut changer.
typedef PartagerCours = Future<bool> Function(
  String nom,
  Uint8List octets, {
  required String sujet,
  required String texte,
});

/// Le menu de partage d'Android (essai du 2/12/2026) : OneDrive y figure (« Charger dans OneDrive »), alors que le
/// sélecteur, en mode « enregistrer », ne le propose pas (l'application OneDrive n'y accepte pas de nouveau fichier).
/// Android dit seulement qu'une application a été choisie, pas que le fichier est arrivé.
Future<bool> partagerAvecAndroid(
  String nom,
  Uint8List octets, {
  String titre = 'Sauvegarde de Strata',
  String? sujet,
  String? texte,
}) async {
  final resultat = await SharePlus.instance.share(
    ShareParams(
      title: titre,
      subject: sujet,
      text: texte,
      files: [XFile.fromData(octets, name: nom, mimeType: 'application/octet-stream')],
      fileNameOverrides: [nom],
    ),
  );
  return resultat.status != ShareResultStatus.dismissed;
}

/// Lecture dans un fil à part : l'écran reste vivant pendant qu'un gros PDF est lu. Le temps de lecture est noté
/// dans le journal, pour la mesure sur le téléphone (US-03 CA-12).
Future<RessourceLue> lireEnArrierePlan(String codeType, String nom, Uint8List octets) async {
  final chrono = Stopwatch()..start();
  try {
    return await Isolate.run(() => lireRessource(codeType: codeType, nomFichier: nom, octets: octets));
  } finally {
    debugPrint('US-03 lecture de « $nom » (${octets.length ~/ 1024} Ko) : ${chrono.elapsedMilliseconds} ms');
  }
}
