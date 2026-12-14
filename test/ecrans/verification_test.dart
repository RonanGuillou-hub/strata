// US-07 : écran 4, Vérification (maquette validée le 27/11/2026, variante A : section repliée sous la carte).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/ecrans/carte_du_jour.dart' show vertBarre;
import 'package:strata/ecrans/composants_carte.dart';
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
  late int coursId;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotVerification(base);
    coursId = (await DepotCours(base).creer(nom: 'Python')).id;
    module = await creerModuleGenere(base, coursId, 'Preprocessing');
  });
  tearDown(() => base.close());

  Future<void> ouvrir(WidgetTester tester, {int? etape}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranVerification(moduleId: module, nomModule: 'Preprocessing', depot: depot, etapeAssistant: etape),
      ),
    );
    await attendreBase(tester);
  }

  Future<String?> decision(String question) async =>
      (await base.query('carte', where: 'question = ?', whereArgs: [question])).single['decision'] as String?;

  const qcm = 'À quel moment faut-il faire le train/test split ?';

  testWidgets('US-07 CA-1 : la carte en entier : type, palier, question, propositions, éclaircissement', (
    tester,
  ) async {
    await ouvrir(tester);
    expect(find.text('QCM'), findsOneWidget);
    expect(find.text('Intermédiaire'), findsOneWidget);
    expect(find.text(qcm), findsOneWidget);
    for (final p in ['Après l’imputation', 'Avant toute transformation', 'Après la standardisation', 'Jamais']) {
      expect(find.text(p), findsOneWidget);
    }
    expect(find.text('EN SAVOIR PLUS'), findsOneWidget);
    expect(
      find.text('Les suppressions faites avec pandas peuvent précéder le découpage.'),
      findsOneWidget,
      reason: 'le libellé « En savoir plus : » du texte devient le titre de la rubrique',
    );
  });

  testWidgets('US-07 CA-12 : la bonne proposition est marquée par une icône et un mot, pas la couleur seule', (
    tester,
  ) async {
    await ouvrir(tester);
    expect(find.text('Bonne réponse'), findsOneWidget);
    final juste = find.ancestor(
      of: find.text('Avant toute transformation'),
      matching: find.byKey(const ValueKey('juste')),
    );
    expect(find.descendant(of: juste, matching: find.text('Bonne réponse')), findsOneWidget);
    expect(find.descendant(of: juste, matching: find.byIcon(Icons.check_circle)), findsOneWidget);
  });

  testWidgets('US-12 CA-9 : à la vérification aussi, la ligne de contexte donne le module et la section', (
    tester,
  ) async {
    await ouvrir(tester);
    final contexte = find.byKey(const ValueKey('contexte'));
    expect(find.descendant(of: contexte, matching: find.textContaining('Preprocessing · ')), findsOneWidget);
    expect(find.byType(LigneContexte), findsOneWidget);
  });

  testWidgets('US-07 CA-12 : la section d’origine est repliée sous la carte, et se déplie sur place', (tester) async {
    await ouvrir(tester);
    expect(find.text('Section d’origine'), findsOneWidget);
    expect(find.text('Train-test splitting'), findsOneWidget);
    expect(find.text('03-Preprocessing_with_sklearn.ipynb'), findsOneWidget);
    expect(find.text('Before doing any preprocessing…'), findsNothing, reason: 'repliée au départ');

    await tester.ensureVisible(find.text('Train-test splitting'));
    await tester.tap(find.text('Train-test splitting'));
    await tester.pumpAndSettle();
    expect(find.text('Before doing any preprocessing…'), findsOneWidget);

    await tester.tap(find.text('Train-test splitting'));
    await tester.pumpAndSettle();
    expect(find.text('Before doing any preprocessing…'), findsNothing);
  });

  testWidgets('US-07 CA-2 : « Accepter » enregistre aussitôt, montre la carte suivante et l’avancement', (
    tester,
  ) async {
    await ouvrir(tester);
    expect(find.bySemanticsLabel('Carte 1 sur 3'), findsOneWidget);
    await tester.tap(bouton('Accepter'));
    await attendreBase(tester);
    expect(await decision(qcm), 'acceptee');
    expect(find.text('Question 2 ?'), findsOneWidget);
    expect(find.bySemanticsLabel('Carte 2 sur 3, 1 acceptée'), findsOneWidget, reason: 'bandeau de la séance (US-27)');
    expect(find.text('Carte acceptée'), findsOneWidget, reason: 'bandeau qui rappelle la décision (CA-9)');
  });

  testWidgets('US-07 CA-3 : « Rejeter » ouvre les quatre motifs ; un appui sur un motif rejette la carte', (
    tester,
  ) async {
    await ouvrir(tester);
    await tester.tap(bouton('Rejeter'));
    await tester.pumpAndSettle();
    for (final m in ['Fausse', 'Hors sujet', 'En double', 'Mal formulée']) {
      expect(find.text(m), findsOneWidget);
    }
    expect(find.text('La carte ne porte pas sur ce que le module enseigne.'), findsOneWidget, reason: 'définition');

    // Fermer le volet sans choisir ne décide rien.
    await tester.tap(find.byTooltip('Fermer'));
    await tester.pumpAndSettle();
    expect(await decision(qcm), 'a_verifier');
    expect(find.text(qcm), findsOneWidget);

    await tester.tap(bouton('Rejeter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hors sujet'));
    await attendreBase(tester);
    expect(await decision(qcm), 'rejetee');
    expect(find.text('Carte rejetée : hors sujet'), findsOneWidget);
    expect(find.text('Question 2 ?'), findsOneWidget);
  });

  testWidgets('US-07 CA-5 : ni « tout accepter », ni modification de la carte, ni suppression', (tester) async {
    await ouvrir(tester);
    expect(find.byType(TextField), findsNothing);
    for (final libelle in ['Tout accepter', 'Modifier', 'Supprimer']) {
      expect(find.textContaining(libelle), findsNothing);
    }
    expect(find.byIcon(Icons.delete_outline), findsNothing);
  });

  testWidgets('US-07 CA-6 : une vérification reprise repart à la première carte non vérifiée', (tester) async {
    await depot.accepter((await depot.prochaine(module))!.id);
    await ouvrir(tester);
    expect(find.text('Question 2 ?'), findsOneWidget);
    expect(find.bySemanticsLabel('Carte 2 sur 3, 1 acceptée'), findsOneWidget);
  });

  testWidgets('US-07 CA-8 : le palier, en gras avec ▾, ouvre les paliers ; le palier choisi est enregistré à part', (
    tester,
  ) async {
    await ouvrir(tester);
    // Comme un réglage : la valeur en gras et ▾, à droite sur la ligne du type (demande du 10/12), sans crayon.
    final corriger = find.byKey(const ValueKey('corriger'));
    expect(find.descendant(of: corriger, matching: find.text('Intermédiaire')), findsOneWidget);
    expect(find.descendant(of: corriger, matching: find.byIcon(Icons.expand_more)), findsOneWidget);
    expect(find.byIcon(Icons.edit), findsNothing);
    expect(find.bySemanticsLabel('Palier, Intermédiaire'), findsOneWidget);
    expect(tester.getSize(corriger).height, greaterThanOrEqualTo(48));
    expect(
      tester.getBottomLeft(corriger).dy,
      lessThan(tester.getTopLeft(find.text(qcm)).dy),
      reason: 'sur la ligne du type',
    );
    expect(
      tester.getTopRight(corriger).dx,
      closeTo(tester.getTopRight(find.byKey(const ValueKey('carte'))).dx - 16, 1),
    );
    await tester.tap(corriger);
    await tester.pumpAndSettle();
    expect(find.text('Corriger le palier'), findsOneWidget);
    expect(find.text('Proposé'), findsOneWidget);
    await tester.tap(find.text('Simple'));
    await attendreBase(tester);
    final l = (await base.query('carte', where: 'question = ?', whereArgs: [qcm])).single;
    expect((l['palier'], l['palier_corrige']), ('intermediaire', 'simple'));
    expect(find.text('Simple'), findsOneWidget);
    expect(find.text(qcm), findsOneWidget, reason: 'corriger le palier ne décide pas de la carte');
  });

  testWidgets('US-07 CA-9 : « Rejeter » et « Accepter » fixés en bas ; écran accessible', (tester) async {
    final semantique = tester.ensureSemantics();
    await ouvrir(tester);
    final barre = find.byKey(const ValueKey('barre-actions'));
    expect(find.descendant(of: barre, matching: bouton('Accepter')), findsOneWidget);
    expect(find.descendant(of: barre, matching: bouton('Rejeter')), findsOneWidget);
    expect(
      tester.getCenter(bouton('Accepter')).dx,
      greaterThan(tester.getCenter(bouton('Rejeter')).dx),
      reason: 'Accepter à droite, sous le pouce',
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantique.dispose();
  });

  testWidgets('US-07 CA-1 : un extrait de code de l’éclaircissement s’affiche à part, en police à chasse fixe', (
    tester,
  ) async {
    await depot.accepter((await depot.prochaine(module))!.id);
    await depot.accepter((await depot.prochaine(module))!.id);
    await ouvrir(tester);
    expect(find.text('Un exemple.'), findsOneWidget);
    final code = tester.widget<Text>(find.text('train_test_split(X, Y, random_state=0)'));
    expect(code.style?.fontFamily, 'monospace');
    expect(find.textContaining('```'), findsNothing);
  });

  testWidgets('US-07 CA-10 : balayer vers la droite accepte ; en deçà du seuil, la carte revient', (tester) async {
    await ouvrir(tester);
    final carte = find.byKey(const ValueKey('carte'));
    final largeur = tester.getSize(find.byType(Scaffold)).width;

    await tester.drag(carte, Offset(largeur / 5, 0));
    await tester.pumpAndSettle();
    expect(await decision(qcm), 'a_verifier', reason: 'en deçà d’un tiers de l’écran');

    await tester.drag(carte, Offset(largeur / 2, 0));
    await attendreBase(tester);
    expect(await decision(qcm), 'acceptee');
    expect(find.text('Question 2 ?'), findsOneWidget);
  });

  testWidgets('US-07 CA-2 : la carte décidée part du côté choisi, la suivante apparaît à sa place', (tester) async {
    await ouvrir(tester);
    final partante = find.byWidgetPredicate(
      (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('partante'),
    );
    await tester.tap(bouton('Accepter'));
    await attendreQue(tester, () => partante.evaluate().isNotEmpty, quoi: 'la carte décidée qui part');
    expect(partante, findsOneWidget);
    final depart = tester.getCenter(find.descendant(of: partante, matching: find.text(qcm))).dx;
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.getCenter(find.descendant(of: partante, matching: find.text(qcm))).dx, greaterThan(depart + 50));
    await tester.pumpAndSettle();
    expect(partante, findsNothing);
    expect(find.text(qcm), findsNothing);
    expect(find.text('Question 2 ?'), findsOneWidget);
  });

  testWidgets('US-07 CA-4 : le compteur dit combien des cartes vérifiées sont rejetées', (tester) async {
    await depot.accepter((await depot.prochaine(module))!.id);
    await depot.rejeter((await depot.prochaine(module))!.id, 'fausse');
    await ouvrir(tester);
    expect(find.text('1 acceptée · 1 rejetée'), findsOneWidget, reason: 'décompte du bandeau (US-27 CA-1)');
    expect(find.bySemanticsLabel('Carte 3 sur 3, 1 acceptée, 1 rejetée'), findsOneWidget);
  });

  testWidgets('US-07 CA-10 : balayer vers la gauche ouvre les motifs ; les fermer ramène la carte', (tester) async {
    await ouvrir(tester);
    final largeur = tester.getSize(find.byType(Scaffold)).width;
    await tester.drag(find.byKey(const ValueKey('carte')), Offset(-largeur / 2, 0));
    await tester.pumpAndSettle();
    expect(find.text('Pourquoi la rejeter ?'), findsOneWidget);
    await tester.tap(find.byTooltip('Fermer'));
    await tester.pumpAndSettle();
    expect(await decision(qcm), 'a_verifier');
    expect(find.text(qcm), findsOneWidget);
  });

  testWidgets('US-07 CA-11 : ouverte par l’assistant, la jauge « Étape 4 sur 4 » ; depuis la fiche, aucune', (
    tester,
  ) async {
    await ouvrir(tester, etape: 4);
    expect(find.text('Étape 4 sur 4'), findsOneWidget);
    expect(find.text('Vérification des cartes'), findsOneWidget);
    await ouvrir(tester);
    expect(find.text('Étape 4 sur 4'), findsNothing);
  });

  testWidgets(
    'US-07 CA-4 : une fois toutes les cartes vérifiées, les nombres de la vérification (récapitulatif : US-10)',
    (tester) async {
      await ouvrir(tester);
      await tester.tap(bouton('Accepter'));
      await attendreBase(tester);
      await tester.tap(bouton('Rejeter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fausse'));
      await attendreBase(tester);
      await tester.tap(bouton('Accepter'));
      await attendreBase(tester);
      expect(find.text('Toutes les cartes sont vérifiées'), findsOneWidget);
      expect(find.text('3 cartes : 2 acceptées, 1 rejetée'), findsOneWidget);
      expect(bouton('Accepter'), findsNothing);
      expect(bouton('Rejeter'), findsNothing);
      expect(find.byKey(const ValueKey('feu-artifice')), findsOneWidget);
    },
  );

  testWidgets('US-07 CA-4 : si le téléphone réduit les animations, une icône fixe remplace le feu d’artifice', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    for (var i = 0; i < 3; i++) {
      await depot.accepter((await depot.prochaine(module))!.id);
    }
    await ouvrir(tester);
    expect(find.byKey(const ValueKey('feu-artifice')), findsNothing);
    expect(find.byKey(const ValueKey('feu-fixe')), findsOneWidget);
  });

  testWidgets('US-07 CA-12 : déplier la section la fait venir en haut de l’écran', (tester) async {
    // Une longue section, comme celle d'un vrai cours.
    await base.rawUpdate(
      'UPDATE section SET contenu = ? WHERE section_id = (SELECT section_id FROM carte WHERE question = ?)',
      ['Before doing any preprocessing…\n${'Une ligne du cours.\n' * 60}', qcm],
    );
    await ouvrir(tester);
    final section = find.text('Section d’origine');
    final hautVisible = tester.getBottomLeft(find.byKey(const ValueKey('avancement'))).dy;
    expect(tester.getTopLeft(section).dy - hautVisible, greaterThan(200), reason: 'repliée, sous la carte');
    await tester.tap(section);
    await tester.pumpAndSettle();
    expect(find.textContaining('Before doing any preprocessing…'), findsOneWidget);
    expect(tester.getTopLeft(section).dy - hautVisible, lessThan(60));
  });

  testWidgets('US-07 CA-10 : le signe du balayage paraît au-delà d’un centimètre : pouce à droite, croix à gauche', (
    tester,
  ) async {
    await ouvrir(tester);
    final signe = find.byType(SigneBalayage);
    final geste = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('carte'))));
    await geste.moveBy(const Offset(20, 0));
    await geste.moveBy(const Offset(unCentimetre - 30, 0));
    await tester.pump();
    expect(signe, findsNothing, reason: 'moins d’un centimètre');

    await geste.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(find.descendant(of: signe, matching: find.byIcon(Icons.thumb_up)), findsOneWidget);
    final centre = tester.getCenter(signe);
    final ecran = tester.getSize(find.byType(Scaffold));
    expect(centre.dx, closeTo(ecran.width / 2, 2), reason: 'au centre');

    await geste.moveBy(const Offset(-2 * unCentimetre - 60, 0));
    await tester.pump();
    expect(find.descendant(of: signe, matching: find.byIcon(Icons.close)), findsOneWidget);
    await geste.moveBy(const Offset(unCentimetre + 30, 0));
    await geste.up();
    await tester.pumpAndSettle();
    expect(signe, findsNothing);
    expect(await decision(qcm), 'a_verifier', reason: 'lâchée près du départ, la carte revient');
  });

  testWidgets(
    'US-07 CA-6 : « Vérifier » de la fiche ouvre la vérification ; au retour, la fiche compte les cartes vérifiées',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final depotModules = DepotModules(base);
      final m = (await depotModules.lister(coursId)).single;
      await tester.pumpWidget(
        MaterialApp(
          theme: themeStrata(),
          home: EcranFicheModule(module: m, depotModules: depotModules, depotRessources: DepotRessources(base)),
        ),
      );
      await attendreBase(tester);
      expect(find.text('3 à vérifier'), findsOneWidget, reason: 'pastille de « Cartes »');
      await deplier(tester, 'Informations');
      expect(find.text('3 à vérifier'), findsNWidgets(2));

      await tester.tap(bouton('Vérifier'));
      await attendreBase(tester);
      expect(find.text(qcm), findsOneWidget);
      await tester.tap(bouton('Accepter'));
      await attendreBase(tester);

      await tester.pageBack();
      await attendreBase(tester);
      expect(find.text('1 vérifiée sur 3'), findsOneWidget);
      expect(bouton('Vérifier'), findsOneWidget, reason: 'pour reprendre la vérification');
    },
  );

  // ------------------------------------------------------------------------------------------------ US-10

  Future<void> toutDecider({int rejets = 0}) async {
    for (var i = 0; (await depot.prochaine(module)) != null; i++) {
      final id = (await depot.prochaine(module))!.id;
      i < rejets ? await depot.rejeter(id, 'fausse') : await depot.accepter(id);
    }
  }

  /// La fiche du module, d'où part la vérification ; [etat] relit l'état de préparation en base.
  Future<void> ouvrirFiche(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final depotModules = DepotModules(base);
    final m = (await depotModules.lister(coursId)).single;
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranFicheModule(module: m, depotModules: depotModules, depotRessources: DepotRessources(base)),
      ),
    );
    await attendreBase(tester);
  }

  Future<String> etat() async =>
      (await base.query('module', where: 'module_id = ?', whereArgs: [module])).single['etat_preparation']! as String;

  testWidgets('US-10 CA-1 : toutes les cartes vérifiées, le récapitulatif et « Valider » fixé en bas ; accessible', (
    tester,
  ) async {
    final semantique = tester.ensureSemantics();
    await toutDecider(rejets: 1);
    await ouvrir(tester);
    expect(find.text('3 cartes : 2 acceptées, 1 rejetée'), findsOneWidget);
    expect(find.textContaining('rend les décisions définitives'), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const ValueKey('barre-valider')), matching: bouton('Valider')),
      findsOneWidget,
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantique.dispose();
  });

  testWidgets('US-10 CA-2 : tant qu’une carte reste à vérifier, pas de « Valider »', (tester) async {
    await depot.accepter((await depot.prochaine(module))!.id);
    await ouvrir(tester);
    expect(bouton('Valider'), findsNothing);
  });

  testWidgets(
    'US-10 CA-3 : « Valider » prévient que les décisions deviendront définitives ; « Annuler » ne valide pas',
    (tester) async {
      await toutDecider(rejets: 1);
      await ouvrir(tester);
      await tester.tap(bouton('Valider'));
      await tester.pumpAndSettle();
      expect(find.text('Valider le module ?'), findsOneWidget);
      expect(find.text('Les décisions deviendront définitives.'), findsOneWidget);
      expect(find.text('2 cartes acceptées entreront en révision.'), findsOneWidget);
      await tester.tap(bouton('Annuler'));
      await attendreBase(tester);
      expect(await etat(), 'genere');
      expect(find.text('Toutes les cartes sont vérifiées'), findsOneWidget);
    },
  );

  testWidgets(
    'US-10 CA-7 : validé depuis la fiche (récapitulatif direct, CA-8), retour à la fiche avec un bandeau et la fiabilité',
    (tester) async {
      await toutDecider(rejets: 1);
      await ouvrirFiche(tester);
      expect(find.text('À valider'), findsOneWidget, reason: 'pastille de « Cartes » (US-63 CA-5)');
      await deplier(tester, 'Informations');
      expect(find.text('3 vérifiées sur 3'), findsOneWidget, reason: 'tout vérifié : pas « Aucune »');
      await tester.tap(bouton('Vérifier'));
      await attendreBase(tester);
      expect(find.text('Toutes les cartes sont vérifiées'), findsOneWidget, reason: 'récapitulatif direct (CA-8)');

      await tester.tap(bouton('Valider'));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: bouton('Valider')));
      await attendreBase(tester);

      expect(await etat(), 'valide');
      expect(find.byType(EcranVerification), findsNothing, reason: 'retour à la fiche');
      expect(find.text('Module validé : 2 cartes actives'), findsOneWidget);
      await deplier(tester, 'Informations');
      expect(find.text('Gardées à la vérification'), findsOneWidget);
      expect(find.text('2 sur 3 · 67\u00a0%'), findsOneWidget);
      expect(find.text('2 actives'), findsOneWidget);
      expect(bouton('Vérifier'), findsNothing);
    },
  );

  testWidgets('US-10 CA-5 : toutes les cartes rejetées, la validation prévient que le module sera « sans carte »', (
    tester,
  ) async {
    await toutDecider(rejets: 3);
    await ouvrirFiche(tester);
    await tester.tap(bouton('Vérifier'));
    await attendreBase(tester);
    expect(find.textContaining('mention « sans carte »'), findsOneWidget);
    await tester.tap(bouton('Valider'));
    await tester.pumpAndSettle();
    expect(find.textContaining('le module sera « sans carte »'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: bouton('Valider')));
    await attendreBase(tester);
    expect(find.text('Module validé, sans carte'), findsOneWidget);
    await deplier(tester, 'Informations');
    expect(find.text('Aucune (sans carte)'), findsOneWidget);
    expect(find.text('0 sur 3 · 0\u00a0%'), findsOneWidget);
  });

  // ------------------------------------------------------------------------------------------------ US-08

  IconButton fleche(WidgetTester tester) => tester.widget<IconButton>(find.byKey(const ValueKey('annuler-derniere')));

  testWidgets('US-08 CA-1 : « Annuler » du bandeau remet la carte à l’écran, l’avancement recule', (tester) async {
    await ouvrir(tester);
    await tester.tap(bouton('Accepter'));
    await attendreBase(tester);
    expect(find.text('Question 2 ?'), findsOneWidget);
    final annuler = find.byKey(const ValueKey('action-notification'));
    expect(find.descendant(of: annuler, matching: find.text('Annuler')), findsOneWidget);
    expect(find.descendant(of: annuler, matching: find.byIcon(Icons.undo)), findsOneWidget);
    await tester.tap(annuler);
    await attendreBase(tester);
    expect(find.text(qcm), findsOneWidget);
    expect(find.bySemanticsLabel('Carte 1 sur 3'), findsOneWidget);
    expect(find.text('Décision annulée'), findsOneWidget);
    expect(await decision(qcm), 'a_verifier');
  });

  testWidgets('US-08 CA-1 : la flèche « Annuler la dernière décision », grisée tant que rien n’est décidé', (
    tester,
  ) async {
    final semantique = tester.ensureSemantics();
    await ouvrir(tester);
    expect(fleche(tester).onPressed, isNull);
    expect(find.byTooltip('Annuler la dernière décision'), findsOneWidget);
    await tester.tap(bouton('Rejeter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fausse'));
    await attendreBase(tester);
    expect(fleche(tester).onPressed, isNotNull);
    await tester.tap(find.byKey(const ValueKey('annuler-derniere')));
    await attendreBase(tester);
    expect(find.text(qcm), findsOneWidget);
    final l = (await base.query('carte', where: 'question = ?', whereArgs: [qcm])).single;
    expect((l['decision'], l['motif_rejet_id']), ('a_verifier', null), reason: 'motif effacé (CA-2)');
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantique.dispose();
  });

  testWidgets('US-08 CA-1 : sur l’écran de fin, la flèche ramène la dernière carte avant de valider', (tester) async {
    await toutDecider();
    await ouvrir(tester);
    expect(bouton('Valider'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('annuler-derniere')));
    await attendreBase(tester);
    expect(find.text('Question 3 ?'), findsOneWidget);
    expect(bouton('Valider'), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'^Carte 3 sur 3, ')), findsOneWidget, reason: 'deux cartes vérifiées');
  });

  testWidgets('US-08 CA-3 : un module validé n’offre plus l’annulation (ni la validation)', (tester) async {
    await toutDecider();
    await depot.valider(module);
    await ouvrir(tester);
    expect(fleche(tester).onPressed, isNull);
    expect(bouton('Valider'), findsNothing);
  });

  group('US-27 : la vérification au graphisme de la séance', () {
    Color couleur(WidgetTester tester, String cle) => tester.widget<ColoredBox>(find.byKey(ValueKey(cle))).color;

    testWidgets('US-27 CA-1 : sous la barre du haut, le bandeau de la séance : « Carte 1 sur 3 », sans décompte', (
      tester,
    ) async {
      await ouvrir(tester);
      final bandeau = find.byKey(const ValueKey('avancement'));
      expect(tester.getTopLeft(bandeau).dy, greaterThanOrEqualTo(tester.getBottomLeft(find.byType(AppBar)).dy));
      expect(find.text('Carte 1 sur 3', findRichText: true), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('decompte'))).data,
        '',
        reason: 'rien avant la première décision',
      );
      expect(find.byKey(const ValueKey('annuler-derniere')), findsOneWidget, reason: '« Annuler » reste dans la barre');
    });

    testWidgets(
      'US-27 CA-2 : « 1 acceptée · 1 rejetée », barre verte et rouge clair, sans trait de moitié (avec CA-1)',
      (tester) async {
        await depot.accepter((await depot.prochaine(module))!.id);
        await depot.rejeter((await depot.prochaine(module))!.id, 'fausse');
        await ouvrir(tester);
        expect(find.text('Carte 3 sur 3', findRichText: true), findsOneWidget);
        expect(find.text('1 acceptée · 1 rejetée'), findsOneWidget);
        expect(couleur(tester, 'barre-justes'), vertBarre, reason: 'le vert des cartes justes');
        expect(couleur(tester, 'barre-fausses'), CouleursStrata.etatRouge, reason: 'le rouge clair de « Rejetée »');
        expect(find.byKey(const ValueKey('barre-reste')), findsOneWidget);
        expect(find.byKey(const ValueKey('marqueur-moitie')), findsNothing);
        expect(find.bySemanticsLabel('Carte 3 sur 3, 1 acceptée, 1 rejetée'), findsOneWidget);
      },
    );

    testWidgets('US-27 CA-1 : une fois tout vérifié, « 3 cartes vérifiées » et la barre pleine', (tester) async {
      await toutDecider(rejets: 1);
      await ouvrir(tester);
      expect(find.text('3 cartes vérifiées', findRichText: true), findsOneWidget);
      expect(find.text('2 acceptées · 1 rejetée'), findsOneWidget);
      expect(find.byKey(const ValueKey('barre-reste')), findsNothing);
    });

    testWidgets('US-27 CA-3 : la carte a les composants et la taille de question de la séance', (tester) async {
      await ouvrir(tester);
      expect(find.byType(EtiquetteCarte), findsOneWidget);
      expect(find.byType(QuestionCarte), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const ValueKey('question'))).style?.fontSize, 18);
      expect(find.byType(PropositionQcm), findsWidgets);
    });

    testWidgets('US-27 CA-4 : ouverte par l’assistant, la croix, et la jauge au-dessus du bandeau', (tester) async {
      await ouvrir(tester, etape: 4);
      expect(find.byTooltip('Fermer l’assistant'), findsOneWidget);
      expect(find.byTooltip('Accueil'), findsNothing);
      expect(find.text('Étape 4 sur 4'), findsOneWidget);
      expect(
        tester.getBottomLeft(find.byType(JaugeAssistant)).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byKey(const ValueKey('avancement'))).dy),
      );
    });
  });

  group('US-79 : ajouter un mot lu pendant la vérification', () {
    late List<(String, String?)> ajouts;
    Future<String?> ajouterMot(BuildContext context, String mot, String? phrase) async {
      ajouts.add((mot, phrase));
      return '« $mot » ajouté à Preprocessing';
    }

    Future<void> ouvrirLangue(WidgetTester tester) async {
      ajouts = [];
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: themeStrata(),
          home: EcranVerification(moduleId: module, nomModule: 'Preprocessing', depot: depot, ajouterMot: ajouterMot),
        ),
      );
      await attendreBase(tester);
    }

    testWidgets('US-79 CA-1 : la question se sélectionne ; CA-3 : « Ajouter aux mots », puis la même carte', (
      tester,
    ) async {
      await ouvrirLangue(tester);
      await tester.longPress(find.byType(QuestionCarte));
      await tester.pumpAndSettle();
      expect(find.text('Ajouter aux mots'), findsOneWidget);
      await tester.tap(find.text('Ajouter aux mots'));
      await attendreBase(tester);
      expect(ajouts, hasLength(1));
      expect(ajouts.single.$2, isNotNull, reason: 'la phrase d’où vient le mot');
      expect(find.textContaining('ajouté à Preprocessing'), findsOneWidget, reason: 'la notification');
      expect(find.text(qcm), findsOneWidget, reason: 'la carte telle qu’on l’avait laissée');
      expect(await decision(qcm), 'a_verifier', reason: 'aucune décision prise');
    });

    testWidgets('US-79 CA-1 : les propositions et « En savoir plus » se sélectionnent aussi', (tester) async {
      await ouvrirLangue(tester);
      for (final texte in [find.textContaining('Jamais', findRichText: true).first, find.byType(TexteAvecCode).last]) {
        await tester.longPress(texte);
        await tester.pumpAndSettle();
        expect(find.text('Ajouter aux mots'), findsOneWidget);
        await tester.tap(find.byType(QuestionCarte));
        await tester.pumpAndSettle();
      }
    });

    testWidgets('US-79 CA-5 : l’appui long qui sélectionne ne déclenche pas le balayage', (tester) async {
      await ouvrirLangue(tester);
      final geste = await tester.startGesture(tester.getCenter(find.byType(QuestionCarte)));
      await tester.pump(const Duration(milliseconds: 600));
      await geste.moveBy(const Offset(300, 0));
      await tester.pump();
      await geste.up();
      await tester.pumpAndSettle();
      expect(await decision(qcm), 'a_verifier', reason: 'la carte n’est pas acceptée');
      expect(find.text(qcm), findsOneWidget);
    });

    testWidgets('US-79 CA-4 : hors d’un cours de langue, rien ne se sélectionne', (tester) async {
      await ouvrir(tester);
      await tester.longPress(find.byType(QuestionCarte));
      await tester.pumpAndSettle();
      expect(find.text('Ajouter aux mots'), findsNothing);
    });
  });
}
