import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import 'app.dart';
import 'configuration.dart';
import 'donnees/base_strata.dart';

/// Démarrage : l'écran de lancement s'affiche tout de suite et ouvre la base (créée ou mise à jour si besoin, T-04),
/// puis passe à l'accueil (T-10).
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StrataApp.auLancement(ouvrir: lancementLent > 0 ? _ouvrirLentement : ouvrirBase));
}

/// Construction d'essai seulement (voir [lancementLent]).
Future<Database> _ouvrirLentement() async {
  await Future<void>.delayed(const Duration(seconds: lancementLent));
  return ouvrirBase();
}
