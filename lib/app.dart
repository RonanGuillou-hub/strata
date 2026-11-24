import 'package:material_ui/material_ui.dart';

import 'donnees/depot_cours.dart';
import 'ecrans/accueil.dart';
import 'theme/theme_strata.dart';

/// L'application Strata : thème du design system, interface en français (ENF-06).
/// Les écrans reçoivent l'accès aux données par leurs paramètres, depuis la base ouverte au démarrage (main.dart).
class StrataApp extends StatelessWidget {
  const StrataApp({super.key, required this.depotCours});

  final DepotCours depotCours;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Strata',
      debugShowCheckedModeBanner: false,
      theme: themeStrata(),
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: EcranAccueil(depotCours: depotCours),
    );
  }
}
