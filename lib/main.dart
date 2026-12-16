import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import 'app.dart';
import 'configuration.dart';
import 'donnees/base_strata.dart';
import 'donnees/exercices_mot.dart' show verifierVoix;
import 'donnees/mise_a_jour.dart';
import 'donnees/notifieur_android.dart';
import 'donnees/plantages.dart';
import 'donnees/tache_de_fond.dart';

/// Démarrage : l'écran de lancement s'affiche tout de suite et ouvre la base (créée ou mise à jour si besoin, T-04),
/// puis passe à l'accueil (T-10). Dans la version signée, les plantages sont rapportés (T-13) et une version plus
/// récente est annoncée (US-44).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final rapporteur = await brancherRapports();
  // La tâche de fond qui suit les lots de la génération en différé (US-84 CA-2).
  await TacheDeFondAndroid.preparer();
  // Une version plus récente (US-44) : demandée sans attendre, pendant l'écran de lancement (CA-4).
  final miseAJour = verifierMiseAJour();
  runApp(
    StrataApp.auLancement(
      observateurs: [if (rapporteur != null) ObservateurEcrans(rapporteur)],
      ouvrir: lancementLent > 0 ? _ouvrirLentement : _ouvrir,
      // Le rappel du matin (US-35) : les notifications d'Android.
      notifieur: const NotifieurAndroid(),
      miseAJour: miseAJour,
    ),
  );
}

/// Ouvre la base et regarde quelles langues ont une voix, pendant l'écran de lancement (US-53 CA-2).
Future<Database> _ouvrir() async {
  final base = await ouvrirBase();
  await verifierVoix(base);
  return base;
}

/// Construction d'essai seulement (voir [lancementLent]).
Future<Database> _ouvrirLentement() async {
  await Future<void>.delayed(const Duration(seconds: lancementLent));
  return ouvrirBase();
}
