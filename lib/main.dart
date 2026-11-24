import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'donnees/base_strata.dart';
import 'donnees/depot_cours.dart';

/// Démarrage : la base est ouverte (créée ou mise à jour si besoin, T-04) avant d'afficher l'application.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final base = await ouvrirBase();
  runApp(StrataApp(depotCours: DepotCours(base)));
}
