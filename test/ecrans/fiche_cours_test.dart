// US-25 : modifier un cours, côté écrans (« ⋮ » de l'onglet Cours, volet du cours, fiche du cours). Base en mémoire.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/ecrans/fiche_cours.dart';
import 'package:strata/ecrans/modules_du_cours.dart';

import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotCours depot;
  late Cours python;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotCours(base);
    python = await depot.creer(nom: 'Python', description: 'Bases du langage', origine: 'Un cours écrit');
    await depot.creer(nom: 'SQL');
  });
  tearDown(() => base.close());

  Finder champ(String libelle) => find.widgetWithText(TextField, libelle);

  Future<void> ouvrirVolet(WidgetTester tester, {String nom = 'Python'}) async {
    await tester.pumpWidget(StrataApp(base: base));
    await attendreBase(tester);
    await ongletCours(tester);
    await tester.tap(find.byTooltip('Plus d’actions pour $nom'));
    await tester.pumpAndSettle();
  }

  Future<void> ouvrirFiche(WidgetTester tester) async {
    await ouvrirVolet(tester);
    await tester.tap(find.text('Modifier'));
    await attendreBase(tester);
  }

  testWidgets('US-25 CA-1 : « ⋮ » ouvre le volet du cours, « Archiver » y est grisé avec « Bientôt »', (tester) async {
    final semantique = tester.ensureSemantics();
    await ouvrirVolet(tester);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.descendant(of: find.byType(BottomSheet), matching: find.text('Python')), findsOneWidget);
    expect(find.text('Le nom, la description et l’origine du cours.'), findsOneWidget);
    expect(find.text('Bientôt'), findsOneWidget);
    expect(
      tester.getSemantics(find.ancestor(of: find.text('Archiver'), matching: find.byType(Semantics)).first),
      isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
      reason: '« Archiver » annoncé désactivé',
    );

    await tester.tap(find.text('Archiver'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget, reason: '« Archiver » ne fait rien encore');

    await tester.tap(find.byTooltip('Fermer'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(EcranFicheCours), findsNothing);
    semantique.dispose();
  });

  testWidgets('US-25 CA-1 : toucher la ligne ouvre toujours les modules ; « ⋮ » est en haut à droite', (tester) async {
    await tester.pumpWidget(StrataApp(base: base));
    await attendreBase(tester);
    await ongletCours(tester);
    final ligne = tester.getRect(find.byKey(ValueKey('cours-${python.id}')));
    final points = tester.getRect(find.byTooltip('Plus d’actions pour Python'));
    expect(points.top - ligne.top, lessThanOrEqualTo(4), reason: 'en haut');
    expect(ligne.right - points.right, lessThanOrEqualTo(4), reason: 'à droite');
    expect(
      tester
          .getSize(
            find.descendant(
              of: find.byKey(ValueKey('cours-${python.id}')),
              matching: find.byKey(const ValueKey('plus-actions')),
            ),
          )
          .width,
      greaterThanOrEqualTo(48),
      reason: 'cible de 48 dp',
    );

    await tester.tap(find.text('Python'));
    await attendreBase(tester);
    expect(find.byType(EcranModulesDuCours), findsOneWidget);
  });

  testWidgets('US-25 CA-2 : « Modifier » ouvre la fiche du cours, sans clavier, avec ses informations', (tester) async {
    await creerModuleValide(base, python.id, 'Bases');
    await ouvrirFiche(tester);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(EcranFicheCours), findsOneWidget);
    expect(tester.widget<TextField>(champ('Nom du cours')).controller!.text, 'Python');
    expect(tester.widget<TextField>(champ('Description (facultatif)')).controller!.text, 'Bases du langage');
    expect(tester.widget<TextField>(champ('Origine (facultatif)')).controller!.text, 'Un cours écrit');
    expect(find.text('Organisme, site, livre…'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse, reason: 'pas de clavier à l’ouverture');
    final infos = find.byKey(const ValueKey('informations'));
    expect(find.descendant(of: infos, matching: find.text('Créé le')), findsOneWidget);
    expect(find.descendant(of: infos, matching: find.text('1, dont 1 validé')), findsOneWidget);
    expect(find.descendant(of: infos, matching: find.text('3 actives')), findsOneWidget);
    expect(bouton('Enregistrer'), findsNothing, reason: 'rien n’a changé');
  });

  testWidgets('US-25 CA-2 : « Modules », à contour, ouvre la liste des modules ; le retour ramène à la fiche', (
    tester,
  ) async {
    await ouvrirFiche(tester);
    expect(tester.widget(bouton('Modules')), isA<OutlinedButton>());
    await tester.tap(bouton('Modules'));
    await attendreBase(tester);
    expect(find.byType(EcranModulesDuCours), findsOneWidget);
    await tester.binding.handlePopRoute(); // retour d'Android
    await attendreBase(tester);
    expect(find.byType(EcranFicheCours), findsOneWidget);
  });

  testWidgets('US-25 CA-3 : un champ change, « Annuler » et « Enregistrer » remplacent « Modules » ; « Annuler » '
      'remet les valeurs', (tester) async {
    await ouvrirFiche(tester);
    await tester.enterText(champ('Description (facultatif)'), 'Objets et classes');
    await tester.pump();
    expect(bouton('Annuler'), findsOneWidget);
    expect(bouton('Enregistrer'), findsOneWidget);
    expect(bouton('Modules'), findsNothing);

    await tester.tap(bouton('Annuler'));
    await tester.pump();
    expect(tester.widget<TextField>(champ('Description (facultatif)')).controller!.text, 'Bases du langage');
    expect(bouton('Modules'), findsOneWidget);
  });

  testWidgets('US-25 CA-3 : quitter avec un changement demande « Abandonner les modifications ? »', (tester) async {
    await ouvrirFiche(tester);
    await tester.enterText(champ('Nom du cours'), 'Python 3');
    await tester.pump();
    await tester.binding.handlePopRoute(); // retour d'Android
    await tester.pumpAndSettle();
    expect(find.text('Abandonner les modifications ?'), findsOneWidget);
    await tester.tap(bouton('Continuer'));
    await tester.pumpAndSettle();
    expect(find.byType(EcranFicheCours), findsOneWidget);

    await tester.binding.handlePopRoute(); // retour d'Android
    await tester.pumpAndSettle();
    await tester.tap(bouton('Abandonner'));
    await attendreBase(tester);
    expect(find.byType(EcranFicheCours), findsNothing);
    expect((await depot.lire(python.id)).nom, 'Python', reason: 'rien n’est enregistré');
  });

  testWidgets('US-25 CA-4 : un nom vide ou déjà pris est refusé, l’erreur sous le champ', (tester) async {
    await ouvrirFiche(tester);
    await tester.enterText(champ('Nom du cours'), '  ');
    await tester.pump();
    await tester.tap(bouton('Enregistrer'));
    await attendreBase(tester);
    expect(find.text('Le nom du cours est obligatoire.'), findsOneWidget);

    await tester.enterText(champ('Nom du cours'), 'sql');
    await tester.pump();
    expect(find.text('Le nom du cours est obligatoire.'), findsNothing, reason: 'l’erreur s’efface à la frappe');
    await tester.tap(bouton('Enregistrer'));
    await attendreBase(tester);
    expect(find.text('Un cours porte déjà ce nom. Choisissez-en un autre.'), findsOneWidget);
    expect((await depot.lire(python.id)).nom, 'Python');
  });

  testWidgets('US-25 CA-6 : « Enregistrer » le dit, et le nouveau nom s’affiche sur la fiche et l’onglet Cours', (
    tester,
  ) async {
    await ouvrirFiche(tester);
    await tester.enterText(champ('Nom du cours'), 'Python 3');
    await tester.pump();
    await tester.tap(bouton('Enregistrer'));
    await attendreBase(tester);
    expect(find.text('Cours enregistré'), findsOneWidget);
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Python 3')), findsOneWidget);
    expect(bouton('Modules'), findsOneWidget, reason: '« Modules » revient une fois enregistré');

    await tester.tap(find.byType(BackButton)); // la flèche (pageBack cherche celle de Flutter)
    await attendreBase(tester);
    expect(find.byType(EcranFicheCours), findsNothing, reason: 'plus rien à abandonner');
    expect(find.text('Python 3'), findsOneWidget);
    expect(find.byTooltip('Plus d’actions pour Python 3'), findsOneWidget);
  });

  testWidgets('US-25 CA-6 : la touche du clavier sur le dernier champ enregistre', (tester) async {
    await ouvrirFiche(tester);
    await tester.enterText(champ('Origine (facultatif)'), 'Un livre');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await attendreBase(tester);
    expect((await depot.lire(python.id)).origine, 'Un livre');
  });
}
