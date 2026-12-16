// US-30, US-71 : chaque cours de l'onglet Cours en carte (maquette « Cartes de cours », variante A).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/ecrans/carte_cours.dart';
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
            child: CarteCours(nom: 'Machine learning', modules: modules, cartesDuJour: duJour, ouvrir: () {}),
          ),
        ),
      ),
    );
  }

  testWidgets('US-71 CA-2 : modules et cartes en mots, étiquette ambre des cartes du jour', (tester) async {
    await afficher(tester, [
      m(1, EtatPreparation.valide, EtatProgression.debloque, cartes: 3, retention: r1),
      m(2, EtatPreparation.genere, EtatProgression.bloque, cartes: 5),
    ], duJour: 3);
    expect(find.text('Aucune ressource · 2 modules · 8 cartes'), findsOneWidget);
    final etiquette = find.byKey(const ValueKey('a-faire'));
    expect(find.descendant(of: etiquette, matching: find.text('3 à réviser aujourd’hui')), findsOneWidget);
    final fond = tester.widget<Container>(find.descendant(of: etiquette, matching: find.byType(Container)));
    expect((fond.decoration! as BoxDecoration).color, CouleursStrata.ambre);
  });

  testWidgets('US-71 CA-2 : sans carte du jour, « À jour », « En préparation » ou « Aucun module »', (tester) async {
    await afficher(tester, [m(1, EtatPreparation.valide, EtatProgression.debloque, cartes: 3, retention: r1)]);
    expect(find.text('À jour'), findsOneWidget);
    await afficher(tester, [m(1, EtatPreparation.enPreparation, EtatProgression.bloque)]);
    expect(find.text('En préparation'), findsOneWidget);
    expect(find.byKey(const ValueKey('jauge-retention')), findsNothing, reason: 'pas de carte active : pas de jauge');
    await afficher(tester, const []);
    expect(find.text('Aucune ressource · Aucun module'), findsOneWidget);
  });

  testWidgets(
    'US-71 CA-3 : la barre additionne les modules validés, rétention devant cartes vues, avec le pourcentage',
    (tester) async {
      await afficher(tester, [
        m(1, EtatPreparation.valide, EtatProgression.debloque, cartes: 3, retention: r1),
        m(2, EtatPreparation.valide, EtatProgression.debloque, cartes: 3, retention: r2),
        m(3, EtatPreparation.genere, EtatProgression.bloque, cartes: 5),
      ]);
      final jauge = tester.getSize(find.byKey(const ValueKey('jauge-retention'))).width;
      expect(tester.getSize(find.byKey(const ValueKey('jauge-remplie'))).width, moreOrLessEquals(jauge * 2 / 8));
      expect(tester.getSize(find.byKey(const ValueKey('jauge-vues'))).width, moreOrLessEquals(jauge * 5 / 8));
      expect(find.text('25\u00a0%'), findsOneWidget);
    },
  );

  testWidgets('US-30 CA-3 : la coupe quand tous les modules validés sont maîtrisés', (tester) async {
    await afficher(tester, [
      m(1, EtatPreparation.valide, EtatProgression.maitrise, cartes: 3, retention: r1),
      m(2, EtatPreparation.enPreparation, EtatProgression.bloque),
    ]);
    expect(tester.widget<Icon>(find.byKey(const ValueKey('etat'))).icon, Icons.emoji_events);
    await afficher(tester, [
      m(1, EtatPreparation.valide, EtatProgression.maitrise, cartes: 3, retention: r1),
      m(2, EtatPreparation.valide, EtatProgression.debloque, cartes: 3, retention: r2),
    ]);
    expect(find.byKey(const ValueKey('etat')), findsNothing);
  });

  testWidgets('US-71 CA-5 : le lecteur d’écran dit la carte en une phrase, « ⋮ » à part', (tester) async {
    final semantique = tester.ensureSemantics();
    await afficher(tester, [
      m(1, EtatPreparation.valide, EtatProgression.debloque, cartes: 3, retention: r1),
      m(2, EtatPreparation.valide, EtatProgression.debloque, cartes: 3, retention: r2),
    ], duJour: 4);
    expect(
      find.bySemanticsLabel(
        'Machine learning, aucune ressource, 2 modules, 6 cartes, 4 à réviser aujourd’hui, rétention 25 %, cartes vues 62 %',
      ),
      findsOneWidget,
    );
    semantique.dispose();
  });

  testWidgets('US-71 CA-5 : « ⋮ » se lit à part, et ne cache pas la coupe', (tester) async {
    final semantique = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: Scaffold(
          body: CarteCours(
            nom: 'Un cours au nom si long qu’il ne tient pas sur la ligne',
            modules: [m(1, EtatPreparation.valide, EtatProgression.maitrise, cartes: 3, retention: r1)],
            cartesDuJour: 0,
            ouvrir: () {},
            plusActions: () {},
          ),
        ),
      ),
    );
    final points = tester.getRect(find.byKey(const ValueKey('plus-actions')));
    expect(tester.getRect(find.byKey(const ValueKey('etat'))).right, lessThanOrEqualTo(points.left));
    expect(points.shortestSide, greaterThanOrEqualTo(48));
    expect(
      find.semantics.byPredicate((n) => n.getSemanticsData().tooltip.startsWith('Plus d’actions pour Un cours')),
      findsOne,
    );
    semantique.dispose();
  });

  testWidgets('US-90 CA-5 : l’étiquette des cartes du jour reste à droite quand la ligne est trop longue', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: Scaffold(
          body: Center(
            // La police des tests donne à chaque lettre la largeur de sa taille : l'étiquette y est large.
            child: SizedBox(
              width: 420,
              child: CarteCours(
                nom: 'Londres',
                langue: 'Anglais B1',
                modules: [m(1, EtatPreparation.valide, EtatProgression.debloque, cartes: 132, retention: r1)],
                cartesDuJour: 12,
                ouvrir: () {},
              ),
            ),
          ),
        ),
      ),
    );
    final carte = tester.getRect(find.byType(CarteCours));
    final etiquette = tester.getRect(find.byKey(const ValueKey('a-faire')));
    final ligne = tester.getRect(find.text('Anglais B1 · 1 module · 132 cartes'));
    expect(carte.right - etiquette.right, closeTo(16, 1), reason: 'calée à droite, dans la marge de la carte');
    expect(etiquette.left, greaterThan(ligne.left), reason: 'pas repassée à gauche, sous la ligne');
  });
}
