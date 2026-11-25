// Aides communes aux tests d'écran (pas de test ici : le nom du fichier ne finit pas par _test.dart).
import 'package:material_ui/material_ui.dart' show ButtonStyleButton;
import 'package:flutter_test/flutter_test.dart';

/// Laisse la base finir son travail : ses opérations ne s'achèvent pas dans le temps simulé des tests d'écran.
/// Une action peut en enchaîner plusieurs (vérifier le nom, enregistrer, recharger la liste) : on alterne attente
/// réelle et image suivante plusieurs fois.
Future<void> attendreBase(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Le bouton (plein, à contour, texte…) qui porte ce libellé, avec ou sans icône.
/// `find.widgetWithText(FilledButton, …)` ne trouve pas `FilledButton.icon`, qui est une sous-classe.
Finder bouton(String libelle) =>
    find.ancestor(of: find.text(libelle), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton));
