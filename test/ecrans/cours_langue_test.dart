// US-49 : régler un cours de langue, côté écrans (type de cours, sections « Langue » et « Génération » de la fiche
// du cours, volets de choix).
// Maquette d'US-50, version 4 validée le 9/12/2026 : écrans E2, E3, R1, R2 ; règle des champs.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';

import 'package:strata/donnees/cle_acces.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotCours depot;
  late Cours anglais;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotCours(base);
    anglais = await depot.creer(nom: 'Anglais');
  });
  tearDown(() => base.close());

  late CoffreMemoire coffre;
  setUp(() => coffre = CoffreMemoire());

  Future<void> ouvrirFiche(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(StrataApp(base: base, coffre: coffre));
    await attendreBase(tester);
    await ongletCours(tester);
    await tester.tap(find.byTooltip('Plus d’actions pour Anglais'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Modifier'));
    await attendreBase(tester);
  }

  Finder ligne(String libelle) => find.byKey(ValueKey('reglage-$libelle'));
  Finder dansLigne(String libelle, String texte) => find.descendant(of: ligne(libelle), matching: find.text(texte));

  /// Montre une ligne de réglage, repliée ou non (US-63).
  Future<void> montrer(WidgetTester tester, String libelle) async {
    if (ligne(libelle).evaluate().isEmpty) await deplier(tester, 'Intelligence artificielle');
    await tester.ensureVisible(ligne(libelle));
    await tester.pump();
  }

  Future<void> choisir(WidgetTester tester, String libelle, String choix) async {
    await montrer(tester, libelle);
    await tester.tap(ligne(libelle));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text(choix)));
    await attendreBase(tester);
  }

  Future<void> ouvrirVoletDe(WidgetTester tester, String libelle) async {
    await montrer(tester, libelle);
    await tester.tap(ligne(libelle));
    await tester.pumpAndSettle();
  }

  Finder dansVolet(String texte) => find.descendant(of: find.byType(BottomSheet), matching: find.text(texte));

  testWidgets(
    'US-49 CA-1 : la ligne « Type » dans sa section, « Ressources » par défaut, avec ▾ ; pas de section « Langue »',
    (tester) async {
      await ouvrirFiche(tester);
      expect(dansLigne('Type', 'Ressources'), findsOneWidget);
      expect(find.descendant(of: ligne('Type'), matching: find.byIcon(Icons.expand_more)), findsOneWidget);
      expect(find.text('TYPE DE COURS'), findsOneWidget);
      expect(find.byKey(const ValueKey('bloc-Langue')), findsNothing);
      expect(ligne('Langue apprise'), findsNothing);
    },
  );

  testWidgets('US-49 CA-1 : le volet du type propose « Ressources » et « Langue », chacun expliqué', (tester) async {
    await ouvrirFiche(tester);
    await ouvrirVoletDe(tester, 'Type');
    expect(dansVolet('Ressources'), findsOneWidget);
    expect(dansVolet('Vos documents deviennent des cartes.'), findsOneWidget);
    expect(dansVolet('Langue'), findsOneWidget);
    expect(dansVolet('Vos mots deviennent des cartes.'), findsOneWidget);
  });

  testWidgets(
    'US-49 CA-6 : choisir « Langue » l’enregistre aussitôt, fait paraître la section « Langue » et le dit avec '
    '« Annuler » (CA-3)',
    (tester) async {
      await ouvrirFiche(tester);
      await choisir(tester, 'Type', 'Langue');
      expect(find.byType(BottomSheet), findsNothing, reason: 'le volet se ferme');
      expect(dansLigne('Type', 'Langue'), findsOneWidget);
      expect(find.byKey(const ValueKey('bloc-Langue')), findsOneWidget);
      expect(dansLigne('Langue apprise', 'Anglais'), findsOneWidget);
      expect(dansLigne('Votre langue', 'Français'), findsOneWidget);
      expect(dansLigne('Niveau', 'B1'), findsOneWidget);
      expect(find.text('Type : Langue.'), findsOneWidget);
      expect((await depot.lire(anglais.id)).langueApprise, 'en');
      expect(bouton('Enregistrer'), findsNothing, reason: 'un choix n’attend pas « Enregistrer »');
      await tester.tap(find.text('Annuler'));
      await attendreBase(tester);
      expect((await depot.lire(anglais.id)).langueApprise, isNull);
      expect(find.byKey(const ValueKey('bloc-Langue')), findsNothing);
    },
  );

  testWidgets('US-49 CA-2 : un cours qui a un module a son type fixé : il n’est plus que dans « Informations »', (
    tester,
  ) async {
    await DepotModules(base).creer(coursId: anglais.id, nom: 'Semaine 1');
    await ouvrirFiche(tester);
    expect(ligne('Type'), findsNothing);
    expect(find.text('Ressources'), findsNothing);
    await deplier(tester, 'Informations');
    expect(find.text('Type de cours'), findsOneWidget);
    expect(find.text('Ressources'), findsOneWidget);
  });

  testWidgets('US-49 CA-3 : la langue apprise se choisit parmi quatre langues, sans « Aucune »', (tester) async {
    await depot.reglerLangueApprise(anglais.id, 'en');
    await ouvrirFiche(tester);
    await ouvrirVoletDe(tester, 'Langue apprise');
    for (final l in ['Anglais', 'Espagnol', 'Allemand', 'Italien']) {
      expect(dansVolet(l), findsOneWidget, reason: l);
    }
    expect(dansVolet('Aucune'), findsNothing);
    await tester.tap(dansVolet('Italien'));
    await attendreBase(tester);
    expect(find.text('Langue apprise : Italien.'), findsOneWidget);
    expect((await depot.lire(anglais.id)).langueApprise, 'it');
  });

  testWidgets('US-49 CA-3 : votre langue se choisit parmi les autres langues', (tester) async {
    await depot.reglerLangueApprise(anglais.id, 'en');
    await ouvrirFiche(tester);
    await ouvrirVoletDe(tester, 'Votre langue');
    expect(dansVolet('Anglais'), findsNothing);
    await tester.tap(dansVolet('Espagnol'));
    await attendreBase(tester);
    expect((await depot.lire(anglais.id)).langueApprenant, 'es');
  });

  testWidgets('US-49 CA-4 : le volet du niveau dit chaque niveau ; la valeur actuelle cochée, sans bouton d’option', (
    tester,
  ) async {
    await depot.reglerLangueApprise(anglais.id, 'en');
    await ouvrirFiche(tester);
    await ouvrirVoletDe(tester, 'Niveau');
    expect(dansVolet('Se débrouiller dans la vie courante'), findsOneWidget);
    expect(find.descendant(of: find.byType(BottomSheet), matching: find.byIcon(Icons.check)), findsOneWidget);
    expect(find.descendant(of: find.byType(BottomSheet), matching: find.byType(Radio<String>)), findsNothing);
    expect(
      tester.getSemantics(find.byKey(const ValueKey('choix-B1'))),
      isSemantics(isSelected: true),
      reason: 'CA-8 : la valeur actuelle est annoncée « sélectionnée »',
    );
  });

  testWidgets('US-49 CA-6 : le niveau choisi est dit « pour les prochaines cartes » ; « Annuler » le remet', (
    tester,
  ) async {
    await depot.reglerLangueApprise(anglais.id, 'en');
    await ouvrirFiche(tester);
    await choisir(tester, 'Niveau', 'B2');
    expect(find.text('Niveau : B2, pour les prochaines cartes.'), findsOneWidget);
    expect((await depot.lire(anglais.id)).niveau, 'B2');
    await tester.tap(find.text('Annuler'));
    await attendreBase(tester);
    expect((await depot.lire(anglais.id)).niveau, 'B1');
    expect(dansLigne('Niveau', 'B1'), findsOneWidget);
  });

  testWidgets('US-49 CA-5 : le bloc « Intelligence artificielle » et son modèle, sur un cours « Ressources » aussi', (
    tester,
  ) async {
    await ouvrirFiche(tester);
    await deplier(tester, 'Intelligence artificielle');
    expect(dansLigne('Intelligence artificielle', 'Comme dans Paramètres'), findsOneWidget);
    await choisir(tester, 'Intelligence artificielle', 'Économique');
    expect(dansLigne('Intelligence artificielle', 'Économique'), findsOneWidget);
    expect(find.text('Intelligence artificielle : Économique, pour les prochaines générations.'), findsOneWidget);
    expect((await depot.lire(anglais.id)).modele?.name, 'economique');
  });

  testWidgets('US-49 CA-5 : avec une clé, le volet nomme les modèles ; l’équilibré est conseillé pour une langue', (
    tester,
  ) async {
    await tester.runAsync(
      () => DepotCle(
        coffre: coffre,
        base: base,
        verificateur: VerificateurFactice(),
      ).enregistrer('sk-ant-cle-essai-1234'),
    );
    await depot.reglerLangueApprise(anglais.id, 'en');
    await ouvrirFiche(tester);
    await ouvrirVoletDe(tester, 'Intelligence artificielle');
    expect(dansVolet('Comme dans Paramètres'), findsOneWidget);
    expect(dansVolet('Sonnet 5.5 · Suffit pour des mots'), findsOneWidget);
    expect(dansVolet('Haiku 5.5'), findsOneWidget);
  });

  testWidgets('US-49 CA-6 : sur « Nouveau cours », le type choisi est enregistré avec le cours', (tester) async {
    await tester.pumpWidget(StrataApp(base: base, coffre: coffre));
    await attendreBase(tester);
    await ouvrirNouveauCours(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Nom du cours'), 'Espagnol');
    await tester.pump();
    await choisir(tester, 'Type', 'Langue');
    expect(find.text('LANGUE'), findsOneWidget);
    await choisir(tester, 'Langue apprise', 'Espagnol');
    await tester.tap(bouton('Enregistrer'));
    await attendreBase(tester);
    final cree = (await depot.lister()).firstWhere((c) => c.nom == 'Espagnol');
    expect(cree.langueApprise, 'es');
  });

  testWidgets('US-81 CA-1 : « Nouveau cours » de langue montre les cartes par jour dans « Autres réglages »', (
    tester,
  ) async {
    await tester.pumpWidget(StrataApp(base: base, coffre: coffre));
    await attendreBase(tester);
    await ouvrirNouveauCours(tester);
    await choisir(tester, 'Type', 'Langue');
    await deplier(tester, 'Autres réglages');
    expect(find.text('Cartes par jour'), findsOneWidget);
    expect(find.text('Mots nouveaux par jour, au moins'), findsOneWidget);
    expect(find.text('Environ 4 min par jour.'), findsOneWidget);
  });

  testWidgets('US-49 CA-8 : chaque ligne se lit avec sa valeur', (tester) async {
    await ouvrirFiche(tester);
    expect(find.bySemanticsLabel('Type, Ressources'), findsOneWidget);
  });
}
