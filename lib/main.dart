import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'donnees/base_strata.dart';

/// Démarrage : l'écran de lancement s'affiche tout de suite et ouvre la base (créée ou mise à jour si besoin, T-04),
/// puis passe à l'accueil (T-10).
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StrataApp.auLancement(ouvrir: ouvrirBase));
}
