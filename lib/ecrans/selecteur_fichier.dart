// Choisir un fichier par le sélecteur d'Android (US-03 CA-2, DT-05) et le lire sans figer l'écran (ENF-04).
import 'dart:isolate';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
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

/// Sélecteur d'Android, sans filtre : Android ne connaît pas l'extension .ipynb (spike T-06), et le type se
/// reconnaît à l'extension après le choix (US-03 CA-2). OneDrive y figure s'il est installé.
Future<FichierChoisi?> choisirAvecAndroid() async {
  final fichier = await FilePicker.pickFile();
  if (fichier == null) return null;
  return FichierChoisi(fichier.name, await fichier.readAsBytes());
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
