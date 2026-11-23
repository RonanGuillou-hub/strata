import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme_strata.dart';

/// Écran d'accueil, vide pour l'instant : logo et promesse de Strata.
/// Son contenu (EF-22 : séance du jour, cours) viendra avec les stories des épics A à D.
class EcranAccueil extends StatelessWidget {
  const EcranAccueil({super.key});

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset('assets/images/strata-logo.png', width: 240, semanticLabel: 'Strata'),
                const SizedBox(height: 40),
                Text('Apprendre par étapes', style: textes.headlineMedium, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(
                  'Vos cours apparaîtront ici.',
                  style: textes.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Aperçu de l'accueil dans VS Code (Widget Preview).
@Preview(name: 'Accueil', size: Size(390, 700))
Widget apercuAccueil() => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: themeStrata(),
      home: const EcranAccueil(),
    );
