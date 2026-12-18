// Les nouveautés de la version installée (US-42 CA-1, retours du 18/12) : les notes écrites pour la diffusion aux
// testeurs (diffusion/notes.txt, T-12), embarquées dans l'application.
import 'package:flutter/services.dart';

/// Le fichier des notes, déclaré dans les ressources de l'application (pubspec.yaml).
const fichierNotes = 'diffusion/notes.txt';

/// Les nouveautés : les lignes « - » des [notes], sans le conseil d'installation, utile seulement en installant.
List<String> nouveautes(String notes) => [
  for (final l in notes.split('\n'))
    if (l.trim().startsWith('- ') && !l.trim().startsWith('- Installez')) l.trim().substring(2).trim(),
];

/// Les nouveautés de la version installée ; vide si les notes manquent.
Future<List<String>> lireNouveautes({AssetBundle? paquet}) async {
  try {
    // Sans cache : une lecture restée en suspens (un test) ne bloque pas la suivante.
    return nouveautes(await (paquet ?? rootBundle).loadString(fichierNotes, cache: false));
  } catch (_) {
    return const [];
  }
}
