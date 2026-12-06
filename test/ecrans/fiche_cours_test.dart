// US-25 : modifier un cours, côté écrans (« ⋮ » de l'onglet Cours, volet du cours, fiche du cours). Base en mémoire.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/ecrans/cartes_du_module.dart';
import 'package:strata/ecrans/fiche_cours.dart';
import 'package:strata/ecrans/fiche_module.dart';
import 'package:strata/ecrans/modules_du_cours.dart';
import 'package:strata/ecrans/verification.dart';

import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';
import '../aides/module_genere.dart';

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

  testWidgets('US-25 CA-1 : « ⋮ » ouvre le volet du cours ; « Archiver » y est actif depuis US-36', (tester) async {
    final semantique = tester.ensureSemantics();
    await ouvrirVolet(tester);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.descendant(of: find.byType(BottomSheet), matching: find.text('Python')), findsOneWidget);
    expect(find.text('Le nom, la description et l’origine du cours.'), findsOneWidget);
    expect(find.text('Bientôt'), findsNothing, reason: 'US-36 CA-1');
    expect(
      tester.getSemantics(find.ancestor(of: find.text('Archiver'), matching: find.byType(Semantics)).first),
      isSemantics(isButton: true, hasEnabledState: true, isEnabled: true),
    );

    await tester.tap(find.byTooltip('Fermer'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(EcranFicheCours), findsNothing);
    semantique.dispose();
  });

  testWidgets('US-25 CA-1 : toucher la ligne ouvre toujours les modules ; « ⋮ » est à droite (US-47 CA-10)', (
    tester,
  ) async {
    await tester.pumpWidget(StrataApp(base: base));
    await attendreBase(tester);
    await ongletCours(tester);
    final ligne = tester.getRect(find.byKey(ValueKey('cours-${python.id}')));
    final points = tester.getRect(find.byTooltip('Plus d’actions pour Python'));
    expect(points.center.dy, moreOrLessEquals(ligne.center.dy, epsilon: 4), reason: 'centré en hauteur (US-47 CA-10)');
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

  testWidgets('US-19 CA-10 : la fiche du cours dit la fiabilité des cartes ; pas encore mesurable avant 50', (
    tester,
  ) async {
    await creerModuleValide(base, python.id, 'Bases');
    await ouvrirFiche(tester);
    final fiabilite = find.byKey(const ValueKey('fiabilite'));
    expect(find.text('FIABILITÉ DES CARTES'), findsOneWidget);
    expect(find.descendant(of: fiabilite, matching: find.text('Acceptées à la vérification')), findsOneWidget);
    expect(find.descendant(of: fiabilite, matching: find.text('3 vérifiées sur 50')), findsOneWidget);
    expect(find.text('Mesurable à partir de 50 cartes vérifiées.'), findsOneWidget);
    expect(tester.getTopLeft(fiabilite).dy, lessThan(tester.getTopLeft(find.byKey(const ValueKey('informations'))).dy));
  });

  testWidgets('US-19 CA-10 : à partir de 50 cartes vérifiées, « 59 sur 64 · 92 % » comme la fiche d’un module', (
    tester,
  ) async {
    final m = await creerModuleValide(base, python.id, 'Bases');
    await reglerCartes(base, m, nouvelles: 64);
    final rejetees = await base.query('carte', columns: ['carte_id'], where: 'module_id = ?', whereArgs: [m], limit: 5);
    for (final r in rejetees) {
      await base.update(
        'carte',
        {'decision': 'rejetee', 'motif_rejet_id': (await base.query('motif_rejet', limit: 1)).single['motif_rejet_id']},
        where: 'carte_id = ?',
        whereArgs: [r['carte_id']],
      );
    }
    await ouvrirFiche(tester);
    final fiabilite = find.byKey(const ValueKey('fiabilite'));
    expect(find.descendant(of: fiabilite, matching: find.text('59 sur 64 · 92\u00a0%')), findsOneWidget);
    expect(find.text('Mesurable à partir de 50 cartes vérifiées.'), findsNothing);
  });

  testWidgets('US-19 CA-10 : sans carte vérifiée, pas de section « Fiabilité des cartes »', (tester) async {
    await ouvrirFiche(tester);
    expect(find.byKey(const ValueKey('fiabilite')), findsNothing);
  });

  testWidgets(
    'US-38 CA-6 : (et US-25 CA-2) « 1 module », à contour, ouvre la liste des modules ; le retour ramène à la '
    'fiche',
    (tester) async {
      await creerModuleValide(base, python.id, 'Bases');
      await ouvrirFiche(tester);
      expect(tester.widget(bouton('1 module')), isA<OutlinedButton>());
      await tester.tap(bouton('1 module'));
      await attendreBase(tester);
      expect(find.byType(EcranModulesDuCours), findsOneWidget);
      await tester.binding.handlePopRoute(); // retour d'Android
      await attendreBase(tester);
      expect(find.byType(EcranFicheCours), findsOneWidget);
    },
  );

  testWidgets('US-25 CA-3 : un champ change, « Annuler » et « Enregistrer » remplacent le bouton du bas ; « Annuler » '
      'remet les valeurs', (tester) async {
    await ouvrirFiche(tester);
    await tester.enterText(champ('Description (facultatif)'), 'Objets et classes');
    await tester.pump();
    expect(bouton('Annuler'), findsOneWidget);
    expect(bouton('Enregistrer'), findsOneWidget);
    expect(bouton('Ajouter module'), findsNothing);

    await tester.tap(bouton('Annuler'));
    await tester.pump();
    expect(tester.widget<TextField>(champ('Description (facultatif)')).controller!.text, 'Bases du langage');
    expect(bouton('Ajouter module'), findsOneWidget);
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
    expect(bouton('Ajouter module'), findsOneWidget, reason: 'le bouton du bas revient une fois enregistré');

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

  group('US-25 CA-7 : le cours sur les écrans d’un module', () {
    /// Onglet Cours, puis Python, puis le module [nom] : sa fiche.
    Future<void> ouvrirModule(WidgetTester tester, String nom) async {
      await tester.pumpWidget(StrataApp(base: base));
      await attendreBase(tester);
      await ongletCours(tester);
      await tester.tap(find.text('Python'));
      await attendreBase(tester);
      await tester.tap(find.text(nom));
      await attendreBase(tester);
      expect(find.byType(EcranFicheModule), findsOneWidget);
    }

    Finder sousTitre(Type ecran) =>
        find.descendant(of: find.byType(ecran), matching: find.byKey(const ValueKey('sous-titre-cours')));

    testWidgets('US-25 CA-7 : la fiche d’un module dit son cours en sous-titre, lu avec le nom du module', (
      tester,
    ) async {
      final semantique = tester.ensureSemantics();
      await creerModuleValide(base, python.id, 'Bases');
      await ouvrirModule(tester, 'Bases');
      expect(tester.widget<Text>(sousTitre(EcranFicheModule)).data, 'Python');
      expect(find.bySemanticsLabel('Bases, cours Python'), findsOneWidget);
      semantique.dispose();
    });

    testWidgets('US-25 CA-7 : la ligne « Cours » ouvre la fiche du cours ; au retour, le nouveau nom', (tester) async {
      await creerModuleValide(base, python.id, 'Bases');
      await ouvrirModule(tester, 'Bases');
      final ligne = find.byKey(const ValueKey('ligne-cours'));
      expect(find.descendant(of: ligne, matching: find.text('Python')), findsOneWidget);
      final crayon = find.byTooltip('Modifier le cours');
      expect(tester.getSize(crayon).width, greaterThanOrEqualTo(48), reason: 'cible de 48 dp');
      expect(
        tester.getTopLeft(find.text('Cours')).dy,
        lessThan(tester.getTopLeft(find.text('Préparation')).dy),
        reason: 'en tête du bloc « Informations »',
      );

      await tester.tap(crayon);
      await attendreBase(tester);
      expect(find.byType(EcranFicheCours), findsOneWidget);
      expect(bouton('1 module'), findsNothing, reason: 'ouverte depuis un module : le retour y ramène');
      expect(find.byKey(const ValueKey('premier-module')), findsNothing);
      await tester.enterText(champ('Nom du cours'), 'Python 3');
      await tester.pump();
      await tester.tap(bouton('Enregistrer'));
      await attendreBase(tester);
      expect(bouton('1 module'), findsNothing);

      await tester.tap(find.byType(BackButton));
      await attendreBase(tester);
      expect(find.byType(EcranFicheModule), findsOneWidget);
      expect(tester.widget<Text>(sousTitre(EcranFicheModule)).data, 'Python 3');
      expect(find.descendant(of: ligne, matching: find.text('Python 3')), findsOneWidget);
    });

    testWidgets('US-25 CA-7 : les cartes du module et une carte ouverte disent aussi le cours', (tester) async {
      await creerModuleValide(base, python.id, 'Bases');
      await ouvrirModule(tester, 'Bases');
      await tester.tap(bouton('Cartes'));
      await attendreBase(tester);
      expect(tester.widget<Text>(sousTitre(EcranCartesDuModule)).data, 'Python');

      await tester.tap(find.byType(LigneCarte).first);
      await attendreBase(tester);
      expect(tester.widget<Text>(sousTitre(EcranCarteChoisie)).data, 'Python');
    });

    testWidgets('US-25 CA-7 : la vérification dit aussi le cours', (tester) async {
      await creerModuleGenere(base, python.id, 'Objets');
      await ouvrirModule(tester, 'Objets');
      await tester.tap(bouton('Vérifier'));
      await attendreBase(tester);
      expect(tester.widget<Text>(sousTitre(EcranVerification)).data, 'Python');
    });
  });
}
