// US-09 : l'écran 9, les cartes du module et leur décision (maquette validée le 1/12/2026, variante A). Le module
// d'essai a trois cartes : un QCM, puis deux questions ouvertes.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/ecrans/composants_carte.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/ecrans/cartes_du_module.dart';
import 'package:strata/ecrans/fiche_module.dart';
import 'package:strata/ecrans/verification.dart';
import 'package:strata/theme/couleurs_strata.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/ecrans.dart';
import '../aides/module_genere.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotVerification depot;
  late int module;
  late List<CarteAVerifier> cartes;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotVerification(base);
    final cours = (await DepotCours(base).creer(nom: 'Machine learning')).id;
    module = await creerModuleGenere(base, cours, 'Preprocessing');
    cartes = await depot.cartes(module);
    await depot.accepter(cartes[0].id);
    await depot.rejeter(cartes[1].id, 'en_double');
  });
  tearDown(() => base.close());

  Future<void> afficher(WidgetTester tester, {bool lecture = false}) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranCartesDuModule(moduleId: module, nomModule: 'Preprocessing', depot: depot, lecture: lecture),
      ),
    );
    await attendreBase(tester);
  }

  Finder ligne(int i) => find.byType(LigneCarte).at(i);

  testWidgets(
    'US-09 CA-1 : chaque carte, dans l’ordre, avec sa question, son type et sa décision si elle n’est pas acceptée',
    (tester) async {
      await afficher(tester);
      expect(find.byType(LigneCarte), findsNWidgets(3));
      expect(find.descendant(of: ligne(0), matching: find.byKey(const ValueKey('decision-acceptee'))), findsNothing);
      expect(find.bySemanticsLabel(RegExp('acceptée')), findsOneWidget);
      expect(find.descendant(of: ligne(1), matching: find.text('En double')), findsOneWidget);
      final rejetee = find.descendant(of: ligne(1), matching: find.byKey(const ValueKey('decision-rejetee')));
      expect((tester.widget<Container>(rejetee).decoration! as BoxDecoration).color, CouleursStrata.etatRouge);
      final aVerifier = find.descendant(of: ligne(2), matching: find.byKey(const ValueKey('decision-aVerifier')));
      expect((tester.widget<Container>(aVerifier).decoration! as BoxDecoration).color, CouleursStrata.ambre);
      expect(find.descendant(of: ligne(0), matching: find.textContaining('QCM · ')), findsOneWidget);
      expect(find.descendant(of: ligne(0), matching: find.text(cartes[0].question)), findsOneWidget);
    },
  );

  testWidgets('US-09 CA-5 : filtres en icônes avec leur nombre, 48 dp, dits au lecteur d’écran', (tester) async {
    await afficher(tester);
    expect(find.bySemanticsLabel('Toutes, 3'), findsOneWidget);
    expect(find.bySemanticsLabel('À vérifier, 1'), findsOneWidget);
    expect(find.bySemanticsLabel('Acceptées, 1'), findsOneWidget);
    expect(find.bySemanticsLabel('Rejetées, 1'), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('filtre-aVerifier'))).height, greaterThanOrEqualTo(48));
    final trait = tester.getRect(find.byKey(const ValueKey('trait-filtres')));
    expect(trait.top, greaterThan(tester.getRect(find.byKey(const ValueKey('filtre-toutes'))).bottom - 1));
    expect(
      trait.bottom,
      lessThan(tester.getRect(find.byType(LigneCarte).first).top),
      reason: 'un trait entre filtres et liste',
    );
    await tester.tap(find.byKey(const ValueKey('filtre-rejetees')));
    await tester.pumpAndSettle();
    expect(find.byType(LigneCarte), findsOneWidget);
    expect(find.text('En double'), findsOneWidget);
  });

  testWidgets('US-09 CA-6 : le lecteur d’écran dit une carte en une phrase', (tester) async {
    await afficher(tester);
    expect(
      find.bySemanticsLabel('Question ouverte, simple, rejetée, en double : ${cartes[1].question}'),
      findsOneWidget,
    );
  });

  testWidgets('US-09 CA-2 : une carte s’ouvre comme à la vérification ; « Accepter » change la décision', (
    tester,
  ) async {
    await afficher(tester);
    await tester.tap(ligne(1));
    await attendreBase(tester);
    expect(find.byType(EcranCarteChoisie), findsOneWidget);
    expect(find.byKey(const ValueKey('decision-actuelle')), findsOneWidget);
    expect(find.text('Rejetée : en double. Vous pouvez encore changer d’avis.', findRichText: true), findsOneWidget);
    expect(tester.widget<ButtonStyleButton>(bouton('Rejeter')).onPressed, isNull, reason: 'déjà rejetée');
    await tester.tap(bouton('Accepter'));
    await attendreBase(tester);
    expect(find.byType(EcranCartesDuModule), findsOneWidget);
    expect(find.text('Carte acceptée'), findsOneWidget);
    expect(find.bySemanticsLabel('Acceptées, 2'), findsOneWidget);
    expect((await depot.carte(cartes[1].id))!.decision, Decision.acceptee);
  });

  testWidgets('US-09 CA-3 : « Vérifier » reprend la vérification à la première carte à vérifier', (tester) async {
    await afficher(tester);
    await tester.tap(bouton('Vérifier'));
    await attendreBase(tester);
    expect(find.byType(EcranVerification), findsOneWidget);
    expect(find.text(cartes[2].question), findsOneWidget);
  });

  testWidgets('US-09 CA-4 : module validé, décisions définitives : lecture seule', (tester) async {
    await afficher(tester, lecture: true);
    expect(find.byKey(const ValueKey('note-lecture')), findsOneWidget);
    expect(bouton('Vérifier'), findsNothing);
    expect(find.byKey(const ValueKey('filtre-aVerifier')), findsNothing);
    await tester.tap(ligne(0));
    await attendreBase(tester);
    expect(bouton('Accepter'), findsNothing);
    expect(bouton('Rejeter'), findsNothing);
    expect(find.byKey(const ValueKey('corriger')), findsNothing);
  });

  testWidgets('US-09 CA-1 : « Cartes », dans la barre de la fiche, à côté de « Vérifier », ouvre la liste', (
    tester,
  ) async {
    final modules = DepotModules(base);
    final m = (await tester.runAsync(() async {
      final cours = (await base.query('cours')).single['cours_id']! as int;
      return modules.lister(cours);
    }))!.single;
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranFicheModule(module: m, depotModules: modules, depotRessources: DepotRessources(base)),
      ),
    );
    await attendreBase(tester);
    expect(bouton('Cartes'), findsOneWidget);
    expect(bouton('Vérifier'), findsOneWidget);
    await tester.tap(bouton('Cartes'));
    await attendreBase(tester);
    expect(find.byType(EcranCartesDuModule), findsOneWidget);
  });

  testWidgets('US-09 CA-1 : la dernière carte s’arrête au-dessus de la barre de navigation d’Android', (tester) async {
    tester.view.physicalSize = const Size(411 * 3, 420 * 3);
    tester.view.devicePixelRatio = 3;
    tester.view.viewPadding = const FakeViewPadding(bottom: 48 * 3);
    tester.view.padding = const FakeViewPadding(bottom: 48 * 3);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranCartesDuModule(moduleId: module, nomModule: 'Preprocessing', depot: depot, lecture: true),
      ),
    );
    await attendreBase(tester);
    await tester.fling(find.byKey(const ValueKey('liste-cartes')), const Offset(0, -2000), 3000);
    await tester.pumpAndSettle();
    final derniere = tester.getRect(find.byType(LigneCarte).last);
    expect(derniere.bottom, lessThanOrEqualTo(420 - 48), reason: 'au-dessus de la barre d’Android');
  });

  testWidgets('US-79 CA-1 : la carte ouverte depuis la liste se sélectionne et propose « Ajouter aux mots »', (
    tester,
  ) async {
    final ajouts = <String>[];
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranCartesDuModule(
          moduleId: module,
          nomModule: 'Preprocessing',
          depot: depot,
          lecture: true,
          ajouterMot: (context, mot, phrase) async {
            ajouts.add(mot);
            return null;
          },
        ),
      ),
    );
    await attendreBase(tester);
    await tester.tap(ligne(0));
    await attendreBase(tester);
    await tester.longPress(find.byType(QuestionCarte));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajouter aux mots'));
    await attendreBase(tester);
    expect(ajouts, hasLength(1));
    expect(find.byType(EcranCarteChoisie), findsOneWidget, reason: 'on reste sur la carte');
  });
}
