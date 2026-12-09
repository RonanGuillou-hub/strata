// US-30 : chaque cours de l'onglet Cours sous la forme d'une ligne de module (maquette de l'onglet Cours, variante A).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/ecrans/modules_du_cours.dart';
import 'package:strata/theme/couleurs_strata.dart';
import 'package:strata/theme/theme_strata.dart';

void main() {
  Module m(int id, EtatPreparation p, EtatProgression e, {int cartes = 0, Retention retention = const Retention()}) =>
      Module(
        id: id,
        coursId: 1,
        nom: 'M$id',
        rang: id,
        etatPreparation: p,
        etatProgression: e,
        nbCartes: cartes,
        nbCartesGenerees: cartes,
        retention: retention,
      );

  // Rétentions de deux modules validés : 2 sur 4 retenus et 3 vus ; 0 sur 4 et 2 vus. Cours : 2 sur 8, 5 vus.
  const r1 = Retention(total: 4, retenu: 2, vu: 3, cartes: 3, vues: 2, retenues: 1);
  const r2 = Retention(total: 4, vu: 2, cartes: 3, vues: 1);

  Future<void> afficher(WidgetTester tester, List<Module> modules, {int duJour = 0}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(12),
            child: LigneCours(nom: 'Machine learning', modules: modules, cartesDuJour: duJour, ouvrir: () {}),
          ),
        ),
      ),
    );
  }

  testWidgets('US-30 CA-1 : bande verte, nom, compteurs à icônes, étiquette ambre des cartes du jour', (tester) async {
    await afficher(tester, [
      m(1, EtatPreparation.valide, EtatProgression.debloque, cartes: 3, retention: r1),
      m(2, EtatPreparation.genere, EtatProgression.bloque, cartes: 5),
    ], duJour: 3);
    expect(tester.widget<Container>(find.byKey(const ValueKey('bande'))).color, CouleursStrata.vertVif);
    expect(find.descendant(of: find.byKey(const ValueKey('modules')), matching: find.text('2')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('cartes')), matching: find.text('8')), findsOneWidget);
    final etiquette = find.byKey(const ValueKey('a-faire'));
    expect(find.descendant(of: etiquette, matching: find.text('3 à réviser aujourd’hui')), findsOneWidget);
    expect((tester.widget<Container>(etiquette).decoration! as BoxDecoration).color, CouleursStrata.ambre);
  });

  testWidgets(
    'US-30 CA-1 : « À jour », « En préparation » et « Aucun module » en gris, bande grise sans module validé',
    (tester) async {
      await afficher(tester, [m(1, EtatPreparation.valide, EtatProgression.debloque, cartes: 3, retention: r1)]);
      expect(find.text('À jour'), findsOneWidget);
      await afficher(tester, [m(1, EtatPreparation.enPreparation, EtatProgression.bloque)]);
      expect(find.text('En préparation'), findsOneWidget);
      expect(tester.widget<Container>(find.byKey(const ValueKey('bande'))).color, CouleursStrata.grisMoyen);
      expect(find.byKey(const ValueKey('jauge-retention')), findsNothing, reason: 'pas de carte active : pas de jauge');
      await afficher(tester, const []);
      expect(find.text('Aucun module'), findsOneWidget);
    },
  );

  testWidgets('US-30 CA-2 : la jauge du cours additionne ses modules validés, en deux verts', (tester) async {
    await afficher(tester, [
      m(1, EtatPreparation.valide, EtatProgression.debloque, cartes: 3, retention: r1),
      m(2, EtatPreparation.valide, EtatProgression.debloque, cartes: 3, retention: r2),
      m(3, EtatPreparation.genere, EtatProgression.bloque, cartes: 5),
    ]);
    final jauge = tester.getSize(find.byKey(const ValueKey('jauge-retention'))).width;
    expect(tester.getSize(find.byKey(const ValueKey('jauge-remplie'))).width, moreOrLessEquals(jauge * 2 / 8));
    expect(tester.getSize(find.byKey(const ValueKey('jauge-vues'))).width, moreOrLessEquals(jauge * 5 / 8));
  });

  testWidgets('US-30 CA-3 : la coupe quand tous les modules validés sont maîtrisés', (tester) async {
    await afficher(tester, [
      m(1, EtatPreparation.valide, EtatProgression.maitrise, cartes: 3, retention: r1),
      m(2, EtatPreparation.enPreparation, EtatProgression.bloque),
    ]);
    expect(tester.widget<Icon>(find.byKey(const ValueKey('etat'))).icon, Icons.emoji_events_outlined);
    await afficher(tester, [
      m(1, EtatPreparation.valide, EtatProgression.maitrise, cartes: 3, retention: r1),
      m(2, EtatPreparation.valide, EtatProgression.debloque, cartes: 3, retention: r2),
    ]);
    expect(find.byKey(const ValueKey('etat')), findsNothing);
  });

  testWidgets('US-30 CA-5 : le lecteur d’écran dit la ligne en une phrase', (tester) async {
    await afficher(tester, [
      m(1, EtatPreparation.valide, EtatProgression.debloque, cartes: 3, retention: r1),
      m(2, EtatPreparation.valide, EtatProgression.debloque, cartes: 3, retention: r2),
    ], duJour: 4);
    expect(
      find.bySemanticsLabel(
        'Machine learning, 2 modules, 6 cartes, 4 à réviser aujourd’hui, rétention 25 %, cartes vues 62 %',
      ),
      findsOneWidget,
    );
  });

  testWidgets('US-47 CA-10 : avec « ⋮ », la coupe d’un cours maîtrisé est à sa gauche, à la même hauteur', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(12),
            child: LigneCours(
              nom: 'Machine learning',
              modules: [m(1, EtatPreparation.valide, EtatProgression.maitrise, cartes: 3, retention: r1)],
              cartesDuJour: 0,
              ouvrir: () {},
              plusActions: () {},
            ),
          ),
        ),
      ),
    );
    final points = tester.getRect(find.byIcon(Icons.more_vert));
    final coupe = tester.getRect(find.byKey(const ValueKey('etat')));
    expect(coupe.right, lessThanOrEqualTo(points.left), reason: 'la coupe à gauche de l’icône « ⋮ »');
    expect(coupe.center.dy, moreOrLessEquals(points.center.dy, epsilon: 2), reason: 'à la même hauteur');
    expect(find.byTooltip('Plus d’actions pour Machine learning'), findsOneWidget);
  });
}
