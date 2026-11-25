// US-01 : créer un cours, côté écrans (accueil et formulaire « Nouveau cours »). Base en mémoire sur le PC.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/ecrans/nouveau_cours.dart';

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
    await tester.pumpWidget(StrataApp(base: base));
    await attendreBase(tester);
  }

  Finder champ(String libelle) => find.widgetWithText(TextField, libelle);
  ButtonStyleButton boutonCreer(WidgetTester tester) => tester.widget<ButtonStyleButton>(bouton('Créer'));

  /// Le champ qui a le curseur.
  bool aLeCurseur(WidgetTester tester, String libelle) => tester
      .widget<EditableText>(find.descendant(of: champ(libelle), matching: find.byType(EditableText)))
      .focusNode
      .hasFocus;

  testWidgets('US-01 ENF-05 : la touche du clavier passe au champ suivant, puis crée le cours sur le dernier', (
    tester,
  ) async {
    await lancer(tester);
    await tester.tap(find.byTooltip('Ajouter un cours'));
    await tester.pumpAndSettle();
    expect(aLeCurseur(tester, 'Nom du cours'), isTrue, reason: 'curseur placé à l’ouverture');

    await tester.enterText(champ('Nom du cours'), 'Python');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(aLeCurseur(tester, 'Description (facultatif)'), isTrue);
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(aLeCurseur(tester, 'Origine (facultatif)'), isTrue);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await attendreBase(tester);
    expect(find.byType(EcranNouveauCours), findsNothing, reason: 'cours créé sans toucher « Créer »');
    expect((await depot.lister()).map((c) => c.nom), ['Python']);
  });

  testWidgets('US-01 CA-1 : au premier lancement, l’accueil invite à créer un premier cours', (tester) async {
    await lancer(tester);
    expect(find.text('Créez votre premier cours avec le bouton « + ».'), findsOneWidget);
    expect(find.byTooltip('Ajouter un cours'), findsOneWidget);
  });

  testWidgets('US-01 CA-2 : « + », un nom, « Créer » : le cours est créé et apparaît sur l’accueil', (tester) async {
    await lancer(tester);
    await tester.tap(find.byTooltip('Ajouter un cours'));
    await tester.pumpAndSettle();
    expect(find.byType(EcranNouveauCours), findsOneWidget);

    await tester.enterText(champ('Nom du cours'), 'Python');
    await tester.pump();
    await tester.tap(bouton('Créer'));
    await attendreBase(tester);

    expect(find.byType(EcranNouveauCours), findsNothing);
    expect(find.text('Python'), findsOneWidget);
    expect(find.text('Créez votre premier cours avec le bouton « + ».'), findsNothing);
  });

  testWidgets('US-01 CA-3 : la description et l’origine saisies sont enregistrées avec le cours', (tester) async {
    await lancer(tester);
    await tester.tap(find.byTooltip('Ajouter un cours'));
    await tester.pumpAndSettle();
    await tester.enterText(champ('Nom du cours'), 'Python');
    await tester.enterText(champ('Description (facultatif)'), 'Bases du langage');
    await tester.enterText(champ('Origine (facultatif)'), 'Un cours écrit');
    await tester.tap(bouton('Créer'));
    await attendreBase(tester);

    final cours = (await depot.lister()).single;
    expect([cours.nom, cours.description, cours.origine], ['Python', 'Bases du langage', 'Un cours écrit']);
    expect(find.text('Bases du langage'), findsOneWidget, reason: 'la description s’affiche sous le nom');
  });

  testWidgets('US-01 CA-4 : un nom déjà pris est refusé, avec l’explication', (tester) async {
    await depot.creer(nom: 'Python');
    await lancer(tester);
    await tester.tap(find.byTooltip('Ajouter un cours'));
    await tester.pumpAndSettle();
    await tester.enterText(champ('Nom du cours'), 'python');
    await tester.pump();
    await tester.tap(bouton('Créer'));
    await attendreBase(tester);

    expect(find.byType(EcranNouveauCours), findsOneWidget, reason: 'le formulaire reste ouvert');
    expect(find.text('Un cours porte déjà ce nom. Choisissez-en un autre.'), findsOneWidget);
    expect(await depot.lister(), hasLength(1));

    await tester.enterText(champ('Nom du cours'), 'Python avancé');
    await tester.pump();
    expect(
      find.text('Un cours porte déjà ce nom. Choisissez-en un autre.'),
      findsNothing,
      reason: 'le message disparaît quand on change le nom',
    );
  });

  testWidgets('US-01 CA-5 : tant que le nom est vide, « Créer » est grisé et rien n’est créé', (tester) async {
    await lancer(tester);
    await tester.tap(find.byTooltip('Ajouter un cours'));
    await tester.pumpAndSettle();

    expect(boutonCreer(tester).onPressed, isNull, reason: 'nom vide');
    await tester.enterText(champ('Nom du cours'), '   ');
    await tester.pump();
    expect(boutonCreer(tester).onPressed, isNull, reason: 'nom fait d’espaces');
    await tester.enterText(champ('Nom du cours'), 'Python');
    await tester.pump();
    expect(boutonCreer(tester).onPressed, isNotNull);
    expect(await depot.lister(), isEmpty);
  });
}
