// US-97 : ce que contient un module d'un cours de langue, des mots ou des documents. Maquette validée le 19/12/2026
// (docs/maquettes/us-97-contenu-du-module.html, variante B).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/echange_cours.dart';
import 'package:strata/ecrans/mots.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late Cours anglais;
  late DepotModules modules;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    final depot = DepotCours(base);
    anglais = await depot.reglerLangueApprise((await depot.creer(nom: 'Anglais')).id, 'en');
    await depot.creer(nom: 'Python');
    modules = DepotModules(base);
  });
  tearDown(() => base.close());

  Future<void> ouvrirCours(WidgetTester tester, String nom) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(StrataApp(base: base, coffre: CoffreMemoire()));
    await attendreBase(tester);
    await ongletCours(tester);
    await tester.tap(find.text(nom));
    await attendreBase(tester);
  }

  Finder cadre(String contenu) => find.byKey(ValueKey('contenu-$contenu'));
  bool choisi(WidgetTester tester, String contenu) => tester.widget<Semantics>(cadre(contenu)).properties.selected!;
  Finder ligneContenu() => find.byKey(const ValueKey('reglage-Contenu'));

  Future<void> documentDans(int moduleId) => base.rawInsert(
    'INSERT INTO ressource (module_id, type_ressource_id, titre, contenu) '
    "SELECT ?, type_ressource_id, 'Fiche', '# Fiche' FROM type_ressource WHERE code = 'markdown'",
    [moduleId],
  );

  testWidgets('US-97 CA-1 : l’étape 1 demande le contenu ; « Des documents » mène à l’ajout des documents', (
    tester,
  ) async {
    await ouvrirCours(tester, 'Anglais');
    await tester.tap(find.byTooltip('Ajouter un module'));
    await attendreBase(tester);
    expect(find.text('QUE CONTIENT-IL ?'), findsOneWidget);
    expect((choisi(tester, 'mots'), choisi(tester, 'documents')), (true, false));
    await tester.enterText(find.byType(TextField).first, 'Verbes en -ing');
    await tester.tap(cadre('documents'));
    await tester.pumpAndSettle();
    expect((choisi(tester, 'mots'), choisi(tester, 'documents')), (false, true));
    await tester.tap(bouton('Suivant'));
    await attendreBase(tester);
    expect(find.text('Quels documents pour ce module ?'), findsOneWidget);
    expect((await modules.lister(anglais.id)).single.documents, isTrue);

    // Revenu à l'étape 1, module vide : « Des mots, des règles » mène à l'écran « Mots ».
    await tester.binding.handlePopRoute();
    await attendreBase(tester);
    await tester.tap(cadre('mots'));
    await tester.pumpAndSettle();
    await tester.tap(bouton('Suivant'));
    await attendreBase(tester);
    expect(find.byType(EcranMots), findsOneWidget);
    expect((await modules.lister(anglais.id)).single.deMots, isTrue);
  });

  testWidgets('US-97 CA-1 : revenu à l’étape 1 avec un document, le choix est fixé et l’écran dit pourquoi', (
    tester,
  ) async {
    await ouvrirCours(tester, 'Anglais');
    await tester.tap(find.byTooltip('Ajouter un module'));
    await attendreBase(tester);
    await tester.enterText(find.byType(TextField).first, 'Verbes en -ing');
    await tester.tap(cadre('documents'));
    await tester.pumpAndSettle();
    await tester.tap(bouton('Suivant'));
    await attendreBase(tester);
    await documentDans((await modules.lister(anglais.id)).single.id);
    // L'étape relit ses documents en repassant par « Suivant ».
    await tester.binding.handlePopRoute();
    await attendreBase(tester);
    await tester.tap(bouton('Suivant'));
    await attendreBase(tester);
    await tester.binding.handlePopRoute();
    await attendreBase(tester);
    expect(find.text('Fixé : le module a déjà un document.'), findsOneWidget);
    await tester.tap(cadre('mots'));
    await tester.pumpAndSettle();
    expect(choisi(tester, 'documents'), isTrue);
  });

  testWidgets('US-97 CA-1 : un cours « Documents » ne pose pas la question', (tester) async {
    await ouvrirCours(tester, 'Python');
    await tester.tap(find.byTooltip('Ajouter un module'));
    await attendreBase(tester);
    expect(find.text('Comment s’appelle ce module ?'), findsOneWidget);
    expect(cadre('mots'), findsNothing);
  });

  testWidgets('US-97 CA-1 : la fiche d’un module vide change son contenu ; ensuite il se lit', (tester) async {
    final module = await modules.creer(coursId: anglais.id, nom: 'Semaine 1');
    await ouvrirCours(tester, 'Anglais');
    await tester.tap(find.text('Semaine 1'));
    await attendreBase(tester);
    expect(find.descendant(of: ligneContenu(), matching: find.text('Des mots, des règles')), findsOneWidget);
    await tester.tap(ligneContenu());
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Des documents')));
    await attendreBase(tester);
    expect(find.text('Contenu : Des documents.'), findsOneWidget);
    expect(find.byKey(const ValueKey('bloc-Documents')), findsOneWidget);
    expect(find.byKey(const ValueKey('encart-mots')), findsNothing);

    await documentDans(module.id);
    await tester.binding.handlePopRoute();
    await attendreBase(tester);
    await tester.tap(find.text('Semaine 1'));
    await attendreBase(tester);
    expect(ligneContenu(), findsNothing);
    await deplier(tester, 'Informations');
    final infos = find.byKey(const ValueKey('informations-module'));
    expect(find.descendant(of: infos, matching: find.text('Des documents')), findsOneWidget);
  });

  testWidgets('US-97 CA-3 : « Types de cartes » d’un module de documents, sans les marches d’un mot', (tester) async {
    final module = await modules.creer(coursId: anglais.id, nom: 'Verbes en -ing', documents: true);
    await ouvrirCours(tester, 'Anglais');
    await tester.tap(find.text('Verbes en -ing'));
    await attendreBase(tester);
    await deplier(tester, 'Réglages du module');
    final ligne = find.byKey(const ValueKey('reglage-Types de cartes'));
    expect(
      find.descendant(of: ligne, matching: find.text('6 sur 7')),
      findsOneWidget,
      reason: 'sans « À voix haute »',
    );
    await tester.ensureVisible(ligne);
    await tester.tap(ligne);
    await tester.pumpAndSettle();
    for (final mot in ['reconnaissance', 'sens', 'definition', 'formes']) {
      expect(find.byKey(ValueKey('case-$mot')), findsNothing);
    }
    for (final t in ['qcm', 'traduction', 'question_ouverte']) {
      await tester.tap(find.byKey(ValueKey('case-$t')));
      await attendreBase(tester);
    }
    expect(
      tester.widget<CheckboxListTile>(find.byKey(const ValueKey('case-phrase_a_completer'))).onChanged,
      isNull,
      reason: 'il faut au moins un type à générer',
    );
    expect(await typesDuModuleDeDocuments(base, module.id), ['phrase_a_completer', 'phrase_a_reconstruire', 'dictee']);
  });

  testWidgets('US-97 CA-2 : le volet d’un module de documents ne propose pas « Ajouter des mots »', (tester) async {
    await modules.creer(coursId: anglais.id, nom: 'Verbes en -ing', documents: true);
    await ouvrirCours(tester, 'Anglais');
    await tester.tap(find.byTooltip('Plus d’actions pour Verbes en -ing'));
    await attendreBase(tester);
    expect(find.text('Archiver'), findsOneWidget);
    expect(find.text('Ajouter des mots'), findsNothing);
  });

  test('US-97 CA-1 : un module qui a un mot ou un document garde son contenu', () async {
    final mots = await modules.creer(coursId: anglais.id, nom: 'Semaine 1');
    await DepotMots(base).ajouter(mots.id, 'to bake');
    final fiche = await modules.creer(coursId: anglais.id, nom: 'Fiche', documents: true);
    await documentDans(fiche.id);
    await expectLater(modules.reglerContenu(mots.id, documents: true), throwsA(isA<ContenuFixe>()));
    await expectLater(modules.reglerContenu(fiche.id, documents: false), throwsA(isA<ContenuFixe>()));
  });

  test('US-97 CA-2 : un module de documents ne reçoit pas de mot, la suite va au module de mots d’après', () async {
    final depot = DepotMots(base);
    final un = await modules.creer(coursId: anglais.id, nom: 'Semaine 1');
    await modules.creer(coursId: anglais.id, nom: 'Fiche', documents: true);
    expect([for (final m in await depot.modulesOuverts(anglais.id)) m.nom], ['Semaine 1']);
    expect((await depot.suivant(un.id)).nom, 'Semaine 2');
    await modules.creer(coursId: anglais.id, nom: 'Semaine 2');
    expect((await depot.suivant(un.id)).module?.nom, 'Semaine 2');
  });

  test('US-97 CA-6 : le contenu d’un module part avec le cours partagé', () async {
    final module = await modules.creer(coursId: anglais.id, nom: 'Fiche', documents: true);
    await base.update('module', {'etat_preparation': 'valide'}, where: 'module_id = ?', whereArgs: [module.id]);
    await base.rawInsert(
      'INSERT INTO carte (module_id, origine, type_carte_id, question, reponse, palier, eclaircissement, decision) '
      "SELECT ?, 'main', type_carte_id, 'Q', 'R', 'simple', 'E', 'acceptee' FROM type_carte "
      "WHERE code = 'question_ouverte'",
      [module.id],
    );
    final recu = await lireEchange(base, await exporterCours(base, anglais.id));
    final copie = await importerCours(base, recu);
    expect((await modules.lister(copie)).single.documents, isTrue);
  });
}
