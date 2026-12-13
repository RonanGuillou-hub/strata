// US-29 : l'en-tête de la liste des modules, aligné sur l'accueil (maquette des cartes vues, version 3, cas E-A).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/ecrans/modules_du_cours.dart';
import 'package:strata/theme/couleurs_strata.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';

void main() {
  Module m(int id, String nom, EtatPreparation p, EtatProgression e, {int cartes = 0, int duJour = 0}) => Module(
    id: id,
    coursId: 1,
    nom: nom,
    rang: id,
    etatPreparation: p,
    etatProgression: e,
    nbCartes: cartes,
    nbCartesGenerees: cartes,
    cartesDuJour: duJour,
  );

  // Deux modules débloqués (dont un maîtrisé), un à consolider, un bloqué, un généré, un en préparation.
  final modules = [
    m(1, 'Numpy', EtatPreparation.valide, EtatProgression.maitrise, cartes: 24, duJour: 2),
    m(2, 'Preprocessing', EtatPreparation.valide, EtatProgression.aConsolider, cartes: 28, duJour: 5),
    m(3, 'Linear regressions', EtatPreparation.valide, EtatProgression.debloque, cartes: 30, duJour: 10),
    m(4, 'Decision trees', EtatPreparation.valide, EtatProgression.bloque, cartes: 26),
    m(5, 'Pandas', EtatPreparation.genere, EtatProgression.bloque, cartes: 16),
    m(6, 'Classes', EtatPreparation.enPreparation, EtatProgression.bloque),
  ];

  Future<void> afficher(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: VueModulesDuCours(
          titre: 'Machine learning',
          modules: modules,
          ajouter: () {},
          ouvrir: (_) {},
          deplacer: (_, _) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder tuile(int i) => find.byKey(ValueKey('tuile-$i'));

  testWidgets('US-29 CA-1 : la barre donne le nom du cours, puis ses modules et ses cartes', (tester) async {
    await afficher(tester);
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Machine learning')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('resume-cours'))).data, '6 modules · 124 cartes');
  });

  testWidgets('US-29 CA-2 : trois tuiles comme l’accueil : cartes du jour, modules débloqués sur le total, '
      'maîtrisés (CA-4 : une phrase par tuile)', (tester) async {
    await afficher(tester);
    expect(find.byKey(const ValueKey('bandeau-deplie')), findsOneWidget);
    expect(find.descendant(of: tuile(0), matching: find.text('17')), findsOneWidget);
    expect(find.descendant(of: tuile(1), matching: find.text('3/6')), findsOneWidget);
    expect(find.descendant(of: tuile(1), matching: find.text('modules débloqués')), findsOneWidget);
    expect(
      find.descendant(of: tuile(1), matching: find.byIcon(Icons.lock_open)),
      findsOneWidget,
      reason: 'cadenas ouvert',
    );
    expect(find.descendant(of: tuile(2), matching: find.text('1')), findsOneWidget);
    expect(find.descendant(of: tuile(2), matching: find.text('module maîtrisé')), findsOneWidget);
    expect(find.bySemanticsLabel('17 cartes à réviser aujourd’hui'), findsOneWidget);
    expect(find.bySemanticsLabel('3 modules débloqués sur 6'), findsOneWidget);
    expect(find.bySemanticsLabel('1 module maîtrisé'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('bandeau'))).dy,
      lessThan(tester.getTopLeft(find.text('Numpy')).dy),
      reason: 'sous la barre, au-dessus de la liste',
    );
  });

  testWidgets('US-29 CA-3 : un appui réduit le bandeau à 48 dp, un autre le déplie', (tester) async {
    await afficher(tester);
    await tester.tap(find.byKey(const ValueKey('bandeau')));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const ValueKey('bandeau-reduit'))).height, 48);
    await tester.tap(find.byKey(const ValueKey('bandeau')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bandeau-deplie')), findsOneWidget);
  });

  testWidgets('US-29 CA-3 : faire remonter la liste réduit le bandeau ; revenir en haut le déplie', (tester) async {
    tester.view.physicalSize = const Size(411 * 3, 600 * 3);
    await afficher(tester);
    tester.view.physicalSize = const Size(411 * 3, 600 * 3);
    await tester.pumpAndSettle();
    await tester.drag(find.text('Linear regressions'), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bandeau-reduit')), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bandeau-deplie')), findsOneWidget);
  });

  testWidgets('US-29 CA-5 : un module validé mais bloqué est en retrait, à 60 %, ses textes en marine', (tester) async {
    await afficher(tester);
    Finder retrait(String nom) => find.ancestor(of: find.text(nom), matching: find.byKey(const ValueKey('en-retrait')));
    expect(tester.widget<Opacity>(retrait('Decision trees')).opacity, .6);
    expect(
      tester.widget<Text>(find.text('Decision trees')).style?.color,
      CouleursStrata.marine,
      reason: 'contraste à 60 %',
    );
    for (final actif in ['Numpy', 'Preprocessing', 'Linear regressions', 'Pandas', 'Classes']) {
      expect(retrait(actif), findsNothing, reason: actif);
    }
  });

  testWidgets('US-29 CA-3 : le choix du bandeau réduit est gardé : on sort, on revient, il est toujours réduit', (
    tester,
  ) async {
    sqfliteFfiInit();
    final base = await tester.runAsync(
      () => ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath),
    );
    addTearDown(() => tester.runAsync(() => base!.close()));
    final cours = (await tester.runAsync(() => DepotCours(base!).creer(nom: 'Machine learning')))!;
    await tester.runAsync(() => creerModuleValide(base!, cours.id, 'Preprocessing'));
    Future<void> ouvrir() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          theme: themeStrata(),
          home: EcranModulesDuCours(
            cours: cours,
            depotModules: DepotModules(base!),
            depotParametres: DepotParametres(base),
          ),
        ),
      );
      await attendreBase(tester);
    }

    await ouvrir();
    expect(find.byKey(const ValueKey('bandeau-deplie')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('bandeau')));
    await attendreBase(tester);
    await ouvrir();
    expect(find.byKey(const ValueKey('bandeau-reduit')), findsOneWidget, reason: 'le choix est gardé');
    expect(
      await tester.runAsync(() => DepotParametres(base!).bandeauReduit()),
      isTrue,
      reason: 'le même que l’accueil',
    );
  });

  testWidgets('US-29 CA-6 : le logo en filigrane derrière la liste, en bas à droite, fixe, sans appui ni lecture', (
    tester,
  ) async {
    await afficher(tester);
    final fond = find.byKey(const ValueKey('filigrane-fond'));
    expect(fond, findsOneWidget);
    expect(tester.widget<Opacity>(fond).opacity, lessThan(.1));
    expect(find.ancestor(of: fond, matching: find.byType(IgnorePointer)), findsWidgets);
    final avant = tester.getRect(fond);
    expect(avant.right, greaterThan(411), reason: 'en bas à droite, débordant du bord droit');
    expect(avant.bottom, greaterThan(tester.getRect(find.byType(ListView)).bottom - 1), reason: 'collé au bas');
    await tester.drag(find.text('Numpy'), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(tester.getRect(fond), avant, reason: 'fixe pendant le défilement');
  });

  testWidgets('US-71 CA-7 : les modules sont des lignes d’un bord à l’autre, sans espace ni coins arrondis', (
    tester,
  ) async {
    await afficher(tester);
    final lignes = find.byType(LigneModule);
    final largeur = tester.getSize(find.byType(Scaffold)).width;
    expect(lignes.evaluate().length, greaterThan(1));
    for (var i = 0; i < lignes.evaluate().length; i++) {
      final r = tester.getRect(lignes.at(i));
      expect((r.left, r.width), (0, largeur));
      if (i > 0) expect(r.top, tester.getRect(lignes.at(i - 1)).bottom);
      final carte = tester.widget<Card>(find.descendant(of: lignes.at(i), matching: find.byType(Card)));
      expect(carte.shape, isA<Border>(), reason: 'un trait, pas de coins arrondis');
    }
  });
}
