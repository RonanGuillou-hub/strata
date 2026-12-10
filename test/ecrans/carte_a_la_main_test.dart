// US-46 : le « + » de l'écran 9 et le formulaire d'une carte écrite à la main (sans maquette, décision du 5/12/2026).
// Le module d'essai est généré : trois cartes, un QCM puis deux questions ouvertes.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/ecrans/carte_a_la_main.dart';
import 'package:strata/ecrans/cartes_du_module.dart';
import 'package:strata/ecrans/composants_carte.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/ecrans.dart';
import '../aides/module_genere.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotVerification depot;
  late int module;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotVerification(base);
    final cours = (await DepotCours(base).creer(nom: 'Anglais')).id;
    module = await creerModuleGenere(base, cours, 'Semaine 1');
  });
  tearDown(() => base.close());

  Future<void> afficher(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranCartesDuModule(moduleId: module, nomModule: 'Semaine 1', depot: depot, lecture: false),
      ),
    );
    await attendreBase(tester);
  }

  Future<void> ouvrirFormulaire(WidgetTester tester) async {
    await afficher(tester);
    await tester.tap(find.byTooltip('Ajouter une carte'));
    await tester.pumpAndSettle();
  }

  Future<void> ecrire(WidgetTester tester, String cle, String texte) async {
    await tester.enterText(find.byKey(ValueKey(cle)), texte);
    await tester.pump();
  }

  FilledButton enregistrer(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byKey(const ValueKey('enregistrer-carte')));

  testWidgets('US-46 CA-1 : le « + » flottant de l’écran 9 ouvre le formulaire d’une carte nouvelle', (tester) async {
    await afficher(tester);
    expect(find.byType(FloatingActionButton), findsOneWidget);
    await tester.tap(find.byTooltip('Ajouter une carte'));
    await tester.pumpAndSettle();
    expect(find.byType(EcranCarteALaMain), findsOneWidget);
    expect(find.text('Nouvelle carte · Semaine 1'), findsOneWidget);
  });

  testWidgets('US-46 CA-2 : question ouverte par défaut, palier « Intermédiaire », éclaircissement facultatif', (
    tester,
  ) async {
    await ouvrirFormulaire(tester);
    expect(find.byKey(const ValueKey('champ-question')), findsOneWidget);
    expect(find.byKey(const ValueKey('champ-reponse')), findsOneWidget);
    expect(find.byKey(const ValueKey('champ-proposition-0')), findsNothing);
    expect(
      find.descendant(of: find.byKey(const ValueKey('ligne-palier')), matching: find.text('Intermédiaire')),
      findsOneWidget,
    );
    expect(find.text('Éclaircissement (facultatif)'), findsOneWidget);
  });

  testWidgets('US-46 CA-2 : le palier se change dans le volet, comme à la vérification', (tester) async {
    await ouvrirFormulaire(tester);
    await tester.tap(find.byKey(const ValueKey('ligne-palier')));
    await tester.pumpAndSettle();
    expect(find.text('Choisir le palier'), findsOneWidget);
    expect(find.text('Proposé'), findsNothing, reason: 'pas de palier proposé par une génération');
    await tester.tap(find.text('Expert'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byKey(const ValueKey('ligne-palier')), matching: find.text('Expert')),
      findsOneWidget,
    );
  });

  testWidgets('US-46 CA-2 : un QCM demande quatre propositions dont on coche la bonne', (tester) async {
    await ouvrirFormulaire(tester);
    await tester.tap(find.text('QCM'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('champ-reponse')), findsNothing);
    for (var i = 0; i < 4; i++) {
      expect(find.byKey(ValueKey('champ-proposition-$i')), findsOneWidget);
      expect(find.byTooltip('Bonne proposition ${i + 1}'), findsOneWidget);
    }
  });

  testWidgets('US-46 CA-3 : « Enregistrer » reste inactif tant qu’un champ obligatoire est vide, qui le dit', (
    tester,
  ) async {
    await ouvrirFormulaire(tester);
    expect(enregistrer(tester).onPressed, isNull);
    expect(find.text('Écrivez la question.'), findsNothing, reason: 'pas d’erreur avant d’avoir écrit');
    await ecrire(tester, 'champ-question', 'Q ?');
    expect(enregistrer(tester).onPressed, isNull);
    await ecrire(tester, 'champ-question', '');
    expect(find.text('Écrivez la question.'), findsOneWidget);
    await ecrire(tester, 'champ-question', 'Q ?');
    await ecrire(tester, 'champ-reponse', 'R');
    expect(enregistrer(tester).onPressed, isNotNull);
  });

  testWidgets('US-46 CA-3 : un QCM sans bonne proposition, ou avec deux propositions identiques, est refusé', (
    tester,
  ) async {
    await ouvrirFormulaire(tester);
    await tester.tap(find.text('QCM'));
    await tester.pumpAndSettle();
    await ecrire(tester, 'champ-question', '« thorough » veut dire…');
    for (final (i, p) in ['Rapide', 'Minutieux', 'rapide', 'Fatigué'].indexed) {
      await ecrire(tester, 'champ-proposition-$i', p);
    }
    expect(find.text('Déjà écrite plus haut.'), findsOneWidget);
    expect(enregistrer(tester).onPressed, isNull);
    await ecrire(tester, 'champ-proposition-2', 'Bruyant');
    expect(find.text('Cochez la bonne proposition.'), findsOneWidget);
    expect(enregistrer(tester).onPressed, isNull);
    await tester.tap(find.byTooltip('Bonne proposition 2'));
    await tester.pump();
    expect(find.text('Cochez la bonne proposition.'), findsNothing);
    expect(enregistrer(tester).onPressed, isNotNull);
  });

  testWidgets('US-46 CA-4 : « Enregistrer » ajoute la carte en tête, « Ajoutée à la main », et le dit en vert', (
    tester,
  ) async {
    await ouvrirFormulaire(tester);
    await ecrire(tester, 'champ-question', 'Que veut dire « thorough » ?');
    await ecrire(tester, 'champ-reponse', 'Minutieux');
    await tester.tap(find.byKey(const ValueKey('enregistrer-carte')));
    await attendreBase(tester);
    expect(find.byType(EcranCarteALaMain), findsNothing);
    expect(find.text('Carte ajoutée au module'), findsOneWidget);
    final premiere = find.byType(LigneCarte).first;
    expect(find.descendant(of: premiere, matching: find.text('Que veut dire « thorough » ?')), findsOneWidget);
    expect(find.descendant(of: premiere, matching: find.text('Ajoutée à la main')), findsOneWidget);
    expect(find.descendant(of: premiere, matching: find.byKey(const ValueKey('decision-acceptee'))), findsOneWidget);
    final c = (await base.query('carte', where: "origine = 'main'")).single;
    expect((c['decision'], c['reponse']), ('acceptee', 'Minutieux'));
  });

  testWidgets('US-46 CA-5 : ouverte, la carte montre le module seul en contexte, sans section d’origine', (
    tester,
  ) async {
    await depot.ajouterALaMain(module, qcm: false, question: 'Que veut dire « thorough » ?', reponse: 'Minutieux');
    await afficher(tester);
    await tester.tap(find.byType(LigneCarte).first);
    await attendreBase(tester);
    expect(find.descendant(of: find.byType(LigneContexte), matching: find.text('Semaine 1')), findsOneWidget);
    expect(find.byType(VueSection), findsNothing);
  });

  testWidgets('US-46 CA-6 : quitter une carte commencée demande « Abandonner la carte ? »', (tester) async {
    await ouvrirFormulaire(tester);
    await ecrire(tester, 'champ-question', 'Q ?');
    final navigateur = tester.state<NavigatorState>(find.byType(Navigator).first);
    navigateur.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Abandonner la carte ?'), findsOneWidget);
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    expect(find.byType(EcranCarteALaMain), findsOneWidget);
    navigateur.maybePop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abandonner'));
    await tester.pumpAndSettle();
    expect(find.byType(EcranCarteALaMain), findsNothing);
    expect(await base.query('carte', where: "origine = 'main'"), isEmpty);
  });

  testWidgets('US-46 CA-6 : un formulaire vide se quitte sans rien demander', (tester) async {
    await ouvrirFormulaire(tester);
    tester.state<NavigatorState>(find.byType(Navigator).first).maybePop();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(EcranCarteALaMain), findsNothing);
  });

  testWidgets('US-46 CA-7 : chaque champ est annoncé avec son nom, et ce qui lui manque', (tester) async {
    final semantique = tester.ensureSemantics();
    await ouvrirFormulaire(tester);
    // Le champ lui-même, pas le bloc blanc qui le contient.
    Finder saisie(String cle) => find.descendant(of: find.byKey(ValueKey(cle)), matching: find.byType(EditableText));
    String etiquette(String cle) => tester.getSemantics(saisie(cle)).label;
    expect(etiquette('champ-question'), 'Question');
    expect(etiquette('champ-reponse'), 'Réponse');
    expect(find.bySemanticsLabel('Palier, intermédiaire. Changer'), findsOneWidget);
    await ecrire(tester, 'champ-question', 'Q');
    await ecrire(tester, 'champ-question', '');
    final lu = tester.getSemantics(saisie('champ-question'));
    expect('${lu.label} ${lu.hint} ${lu.value}', contains('Écrivez la question.'));
    semantique.dispose();
  });
}
