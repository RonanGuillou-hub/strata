import 'package:material_ui/material_ui.dart';

import 'package:sqflite/sqflite.dart';

import 'donnees/cle_acces.dart';
import 'donnees/depot_cours.dart';
import 'donnees/depot_modules.dart';
import 'donnees/depot_parametres.dart';
import 'donnees/depot_seances.dart';
import 'donnees/service_ia.dart';
import 'ecrans/accueil.dart';
import 'ecrans/lancement.dart';
import 'theme/theme_strata.dart';

/// L'application Strata : thème du design system, interface en français (ENF-06).
/// Les écrans reçoivent l'accès aux données (dépôts) par leurs paramètres, tirés de la base ouverte au démarrage.
class StrataApp extends StatelessWidget {
  /// Application dont la base est déjà ouverte : elle s'ouvre sur l'accueil (tests d'écran).
  const StrataApp({
    super.key,
    required Database this.base,
    this.coffre = const CoffreAndroid(),
    this.verificateur,
    this.serviceIa,
  }) : ouvrir = null;

  /// Application au lancement (main.dart) : l'écran de lancement ouvre la base, puis passe à l'accueil (T-10).
  const StrataApp.auLancement({
    super.key,
    required Future<Database> Function() this.ouvrir,
    this.coffre = const CoffreAndroid(),
    this.verificateur,
    this.serviceIa,
  }) : base = null;

  final Database? base;

  /// Ouvre la base pendant l'écran de lancement.
  final Future<Database> Function()? ouvrir;

  /// Où ranger la clé d'accès : le coffre d'Android, ou un coffre en mémoire dans les tests.
  final Coffre coffre;

  /// Qui vérifie la clé : le service par internet, ou une doublure dans les tests.
  final VerificateurCle? verificateur;

  /// Qui génère les cartes : le service d'IA par internet, ou une doublure dans les tests (US-05).
  final ServiceIa? serviceIa;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Strata',
      debugShowCheckedModeBanner: false,
      theme: themeStrata(),
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: base != null ? _accueil(base!) : EcranLancement(ouvrir: ouvrir!, suite: _accueil),
    );
  }

  Widget _accueil(Database base) => EcranAccueil(
    depotCours: DepotCours(base),
    depotModules: DepotModules(base),
    depotSeances: DepotSeances(base),
    depotParametres: DepotParametres(base),
    depotCle: DepotCle(coffre: coffre, base: base, verificateur: verificateur ?? VerificateurHttp()),
    serviceIa: serviceIa,
  );
}
