// Aides communes aux tests d'écran (pas de test ici : le nom du fichier ne finit pas par _test.dart).
import 'package:material_ui/material_ui.dart' show AxisDirection, ButtonStyleButton, Icons, Scrollable, ValueKey;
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

/// Attend qu'une condition soit vraie, en alternant attente réelle et image suivante : pour les vraies
/// entrées-sorties (fichiers, base), qui ne suivent pas le temps simulé des tests. On attend un état de l'écran,
/// jamais une durée fixe, qui échouerait sur un PC chargé (T-15). Au-delà de [limite] de temps réel, le test échoue
/// en nommant ce qu'il attendait. Pas de `pumpAndSettle` à la fin : un rouet peut encore tourner.
/// La limite se mesure au chronomètre (horloge monotone), pas à `DateTime.now()` : sous WSL, l'heure du système se
/// recale par sauts de plusieurs minutes et faisait échouer l'attente au bout de 0,1 s.
Future<void> attendreQue(
  WidgetTester tester,
  bool Function() condition, {
  String quoi = 'la condition',
  Duration limite = const Duration(seconds: 15),
}) async {
  final chrono = Stopwatch()..start();
  while (!condition()) {
    if (chrono.elapsed > limite) fail('Attendu en moins de ${limite.inSeconds} s : $quoi');
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }
}

/// Le bouton (plein, à contour, texte…) qui porte ce libellé, avec ou sans icône.
/// `find.widgetWithText(FilledButton, …)` ne trouve pas `FilledButton.icon`, qui est une sous-classe.
Finder bouton(String libelle) =>
    find.ancestor(of: find.text(libelle), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton));

/// Passe à l'onglet Cours de l'accueil (US-11 CA-8).
Future<void> ongletCours(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('onglet-cours')));
  await tester.pumpAndSettle();
}

/// Ouvre la fiche « Nouveau cours » (US-38) depuis l'accueil : « Créer » sans cours (US-11 CA-12), sinon le « + »
/// flottant de l'onglet Cours (US-30 CA-6), puis « Créer un cours » (US-86 CA-3).
Future<void> ouvrirNouveauCours(WidgetTester tester) async {
  if (bouton('Créer').evaluate().isEmpty) {
    await ongletCours(tester);
    await tester.tap(find.byTooltip('Ajouter un cours'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Créer un cours')); // le « + » propose aussi d'importer (US-86 CA-3)
  } else {
    await tester.tap(bouton('Créer'));
  }
  await tester.pumpAndSettle();
}

/// Déplie le bloc [titre] d'une fiche ou des Paramètres (US-63), s'il est replié. Sans `pumpAndSettle` : un rouet peut
/// tourner.
Future<void> deplier(WidgetTester tester, String titre) async {
  final bloc = find.byKey(ValueKey('bloc-$titre'));
  if (bloc.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      bloc,
      150,
      scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first,
    );
  }
  await tester.ensureVisible(bloc);
  await tester.pump(const Duration(milliseconds: 400));
  if (find.descendant(of: bloc, matching: find.byIcon(Icons.expand_less)).evaluate().isNotEmpty) return;
  await tester.tap(bloc);
  await tester.pump(const Duration(milliseconds: 400));
}
