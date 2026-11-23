import 'package:material_ui/material_ui.dart';

import 'ecrans/accueil.dart';
import 'theme/theme_strata.dart';

/// L'application Strata : thème du design system, interface en français (ENF-06).
class StrataApp extends StatelessWidget {
  const StrataApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Strata',
      debugShowCheckedModeBanner: false,
      theme: themeStrata(),
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const EcranAccueil(),
    );
  }
}
