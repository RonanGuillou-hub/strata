import 'package:material_ui/material_ui.dart';

import 'package:sqflite/sqflite.dart';

import 'donnees/cle_acces.dart';
import 'donnees/depot_cours.dart';
import 'donnees/depot_modules.dart';
import 'donnees/depot_parametres.dart';
import 'ecrans/accueil.dart';
import 'theme/theme_strata.dart';

/// L'application Strata : thème du design system, interface en français (ENF-06).
/// Les écrans reçoivent l'accès aux données (dépôts) par leurs paramètres, tirés de la base ouverte au démarrage (main.dart).
class StrataApp extends StatelessWidget {
  const StrataApp({super.key, required this.base, this.coffre = const CoffreAndroid(), this.verificateur});

  final Database base;

  /// Où ranger la clé d'accès : le coffre d'Android, ou un coffre en mémoire dans les tests.
  final Coffre coffre;

  /// Qui vérifie la clé : le service par internet, ou une doublure dans les tests.
  final VerificateurCle? verificateur;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Strata',
      debugShowCheckedModeBanner: false,
      theme: themeStrata(),
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: EcranAccueil(
        depotCours: DepotCours(base),
        depotModules: DepotModules(base),
        depotParametres: DepotParametres(base),
        depotCle: DepotCle(coffre: coffre, base: base, verificateur: verificateur ?? VerificateurHttp()),
      ),
    );
  }
}
