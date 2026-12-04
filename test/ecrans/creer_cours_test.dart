// US-01 et US-38 : créer un cours sur sa fiche, puis enchaîner sur l'assistant d'ajout de module (maquette d'US-38,
// version 2 « A guidée », validée le 3/12/2026). Base en mémoire sur le PC.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';

import '../aides/cle.dart';

import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/ecrans/fiche_module.dart';
import 'package:strata/ecrans/fiche_cours.dart';
import 'package:strata/ecrans/modules_du_cours.dart';

import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotCours depot;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotCours(base);
  });
  tearDown(() => base.close());

  Future<void> lancer(WidgetTester tester) async {
    // Un coffre en mémoire : l'assistant lit la clé d'accès (US-40), hors du stockage d'Android.
    await tester.pumpWidget(StrataApp(base: base, coffre: CoffreMemoire()));
    await attendreBase(tester);
  }

  Finder champ(String libelle) => find.widgetWithText(TextField, libelle);
  ButtonStyleButton boutonEnregistrer(WidgetTester tester) => tester.widget<ButtonStyleButton>(bouton('Enregistrer'));
  Finder titre(String texte) => find.descendant(of: find.byType(AppBar), matching: find.text(texte));

  /// Le champ qui a le curseur.
  bool aLeCurseur(WidgetTester tester, String libelle) => tester
      .widget<EditableText>(find.descendant(of: champ(libelle), matching: find.byType(EditableText)))
      .focusNode
      .hasFocus;

  Future<void> creer(WidgetTester tester, String nom) async {
    await ouvrirNouveauCours(tester);
    await tester.enterText(champ('Nom du cours'), nom);
    await tester.pump();
    await tester.tap(bouton('Enregistrer'));
    await attendreBase(tester);
  }

  testWidgets('US-01 CA-1 : au premier lancement, l’accueil invite à créer un premier cours', (tester) async {
    await lancer(tester);
    expect(find.text('Créez un cours et un module.'), findsOneWidget);
    expect(bouton('Créer'), findsOneWidget);
  });

  testWidgets('US-38 CA-1 : « Créer » ouvre la fiche du cours, vide, titrée « Nouveau cours », curseur dans le nom', (
    tester,
  ) async {
    await lancer(tester);
    await ouvrirNouveauCours(tester);
    expect(find.byType(EcranFicheCours), findsOneWidget);
    expect(titre('Nouveau cours'), findsOneWidget);
    expect(aLeCurseur(tester, 'Nom du cours'), isTrue);
    expect(bouton('Annuler'), findsOneWidget);
    expect(boutonEnregistrer(tester).onPressed, isNull, reason: 'nom vide');
    await tester.enterText(champ('Nom du cours'), '   ');
    await tester.pump();
    expect(boutonEnregistrer(tester).onPressed, isNull, reason: 'nom fait d’espaces');
    await tester.enterText(champ('Nom du cours'), 'Python');
    await tester.pump();
    expect(boutonEnregistrer(tester).onPressed, isNotNull);
    expect(bouton('Créer'), findsNothing, reason: 'US-38 CA-8 : plus de bouton « Créer » sous les champs');
    expect(await depot.lister(), isEmpty);
  });

  testWidgets('US-38 CA-1 : le « + » de l’onglet Cours ouvre aussi la fiche « Nouveau cours »', (tester) async {
    await depot.creer(nom: 'SQL');
    await lancer(tester);
    await ouvrirNouveauCours(tester);
    expect(titre('Nouveau cours'), findsOneWidget);
  });

  testWidgets('US-38 CA-1 : (ENF-05) la touche du clavier passe au champ suivant, puis enregistre sur l’origine', (
    tester,
  ) async {
    await lancer(tester);
    await ouvrirNouveauCours(tester);
    await tester.enterText(champ('Nom du cours'), 'Python');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(aLeCurseur(tester, 'Description (facultatif)'), isTrue);
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(aLeCurseur(tester, 'Origine (facultatif)'), isTrue);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await attendreBase(tester);
    expect((await depot.lister()).map((c) => c.nom), ['Python']);
  });

  testWidgets('US-38 CA-3 : « Enregistrer » crée le cours ; la fiche reste ouverte, à son nom, avec « Informations »', (
    tester,
  ) async {
    await lancer(tester);
    await ouvrirNouveauCours(tester);
    await tester.enterText(champ('Nom du cours'), 'Python');
    await tester.enterText(champ('Description (facultatif)'), 'Bases du langage');
    await tester.enterText(champ('Origine (facultatif)'), 'Un cours écrit');
    await tester.pump();
    await tester.tap(bouton('Enregistrer'));
    await attendreBase(tester);

    final cours = (await depot.lister()).single;
    expect([cours.nom, cours.description, cours.origine], ['Python', 'Bases du langage', 'Un cours écrit']);
    expect(find.text('Cours créé'), findsOneWidget);
    expect(find.byType(EcranFicheCours), findsOneWidget);
    expect(titre('Python'), findsOneWidget);
    final infos = find.byKey(const ValueKey('informations'));
    expect(find.descendant(of: infos, matching: find.text('Créé le')), findsOneWidget);
    expect(find.descendant(of: infos, matching: find.text('Aucun')), findsOneWidget);
    expect(bouton('Enregistrer'), findsNothing, reason: 'rien n’a changé depuis');

    await tester.tap(find.byType(BackButton)); // la flèche (pageBack cherche celle de Flutter)
    await attendreBase(tester);
    expect(find.byType(EcranFicheCours), findsNothing, reason: 'pas de question : tout est enregistré');
    expect(find.text('Python'), findsWidgets);
  });

  testWidgets('US-38 CA-3 : enregistré puis quitté par le retour d’Android, le cours paraît dans la liste', (
    tester,
  ) async {
    await lancer(tester);
    await ouvrirNouveauCours(tester);
    await tester.enterText(champ('Nom du cours'), 'Python');
    await tester.pump();
    await tester.tap(bouton('Enregistrer'));
    await attendreBase(tester);

    await tester.binding.handlePopRoute(); // retour d'Android, sans passer par « Ajouter module »
    await attendreBase(tester);
    expect(find.byType(EcranFicheCours), findsNothing);
    expect(find.byKey(const ValueKey('premier-module')), findsNothing);
    expect(find.text('Python'), findsOneWidget, reason: 'la liste des cours est rechargée');
  });

  testWidgets('US-38 CA-2 : un nom déjà pris est refusé sous le champ ; le message part quand on change le nom', (
    tester,
  ) async {
    await depot.creer(nom: 'Python');
    await lancer(tester);
    await creer(tester, 'python');
    expect(titre('Nouveau cours'), findsOneWidget, reason: 'la fiche reste « Nouveau cours »');
    expect(find.text('Un cours porte déjà ce nom. Choisissez-en un autre.'), findsOneWidget);
    expect(await depot.lister(), hasLength(1));
    await tester.enterText(champ('Nom du cours'), 'Python avancé');
    await tester.pump();
    expect(find.text('Un cours porte déjà ce nom. Choisissez-en un autre.'), findsNothing);
  });

  testWidgets('US-38 CA-4 : sans module, l’encart « Premier module » sous « Informations » et « Ajouter module »', (
    tester,
  ) async {
    await lancer(tester);
    await creer(tester, 'Python');
    final encart = find.byKey(const ValueKey('premier-module'));
    expect(encart, findsOneWidget);
    expect(find.descendant(of: encart, matching: find.text('Premier module')), findsOneWidget);
    expect(
      find.descendant(of: encart, matching: find.byType(ButtonStyleButton)),
      findsNothing,
      reason: 'sans bouton',
    );
    expect(tester.getTopLeft(encart).dy, greaterThan(tester.getTopLeft(find.byKey(const ValueKey('informations'))).dy));
    expect(find.widgetWithText(FilledButton, 'Ajouter module'), findsOneWidget);
    expect(bouton('Modules'), findsNothing);
  });

  testWidgets('US-38 CA-4 : (CA-5, CA-6) « Ajouter module » ouvre l’assistant ; au retour, la fiche dit « 1 module »', (
    tester,
  ) async {
    await lancer(tester);
    await creer(tester, 'Python');
    await tester.tap(bouton('Ajouter module'));
    await attendreBase(tester);
    expect(find.byType(EcranAssistantModule), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Nom du module'), 'Bases');
    await tester.tap(bouton('Suivant'));
    await attendreBase(tester);
    await tester.tap(find.byTooltip('Fermer l’assistant'));
    await attendreBase(tester);

    expect(find.byType(EcranFicheCours), findsOneWidget, reason: 'retour sur la fiche du cours');
    expect(find.byKey(const ValueKey('premier-module')), findsNothing);
    final infos = find.byKey(const ValueKey('informations'));
    expect(find.descendant(of: infos, matching: find.text('1, aucun validé')), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '1 module'), findsOneWidget);
    await tester.tap(bouton('1 module'));
    await attendreBase(tester);
    expect(find.byType(EcranModulesDuCours), findsOneWidget);
  });

  testWidgets('US-38 CA-6 : par « Modifier », un cours qui a des modules : le bouton dit leur nombre', (tester) async {
    final python = await depot.creer(nom: 'Python');
    await creerModuleValide(base, python.id, 'Bases');
    await creerModuleValide(base, python.id, 'Fonctions');
    await lancer(tester);
    await ongletCours(tester);
    await tester.tap(find.byTooltip('Plus d’actions pour Python'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Modifier'));
    await attendreBase(tester);
    expect(find.widgetWithText(OutlinedButton, '2 modules'), findsOneWidget);
    expect(find.byKey(const ValueKey('premier-module')), findsNothing);
  });

  testWidgets('US-38 CA-7 : quitter un nouveau cours vide ferme la fiche ; avec une saisie, la question d’abord', (
    tester,
  ) async {
    await lancer(tester);
    await ouvrirNouveauCours(tester);
    await tester.tap(bouton('Annuler'));
    await tester.pumpAndSettle();
    expect(find.byType(EcranFicheCours), findsNothing, reason: 'rien de saisi');

    await ouvrirNouveauCours(tester);
    await tester.enterText(champ('Nom du cours'), 'Pyth');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Abandonner les modifications ?'), findsOneWidget);
    await tester.tap(bouton('Abandonner'));
    await tester.pumpAndSettle();
    expect(find.byType(EcranFicheCours), findsNothing);
    expect(await depot.lister(), isEmpty);
  });
}
