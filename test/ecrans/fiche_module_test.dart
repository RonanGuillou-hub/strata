// US-03 et US-04 : ajouter et retirer une ressource depuis la fiche du module (maquette de l'écran Module validée le 25/11/2026).
// Le sélecteur de fichiers d'Android et la lecture en arrière-plan sont remplacés par des doublures.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/donnees/lecture_ressources.dart';
import 'package:strata/ecrans/fiche_module.dart';
import 'package:strata/ecrans/selecteur_fichier.dart';
import 'package:strata/theme/couleurs_strata.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/ecrans.dart';

Uint8List notebook(String titre) => Uint8List.fromList(
  utf8.encode(
    jsonEncode({
      'cells': [
        {
          'cell_type': 'markdown',
          'source': ['# $titre\n', 'Introduction.\n'],
        },
        {
          'cell_type': 'markdown',
          'source': ['## Valeurs manquantes\n', 'On remplace par la moyenne.\n'],
        },
      ],
    }),
  ),
);

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotModules modules;
  late Module module;
  late int ouvertures;
  late FichierChoisi? prochainFichier;
  LireFichier lecture = (type, nom, octets) async => lireRessource(codeType: type, nomFichier: nom, octets: octets);

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    modules = DepotModules(base);
    final cours = await DepotCours(base).creer(nom: 'Python');
    module = await modules.creer(coursId: cours.id, nom: 'Preprocessing');
    ouvertures = 0;
    prochainFichier = FichierChoisi('03-Preprocessing.ipynb', notebook('Préparer les données'));
    lecture = (type, nom, octets) async => lireRessource(codeType: type, nomFichier: nom, octets: octets);
  });
  tearDown(() => base.close());

  Future<void> ouvrir(WidgetTester tester, {Module? autre}) async {
    final navigateur = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigateur,
        theme: themeStrata(),
        home: const Scaffold(body: Text('Liste des modules')),
      ),
    );
    navigateur.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => EcranFicheModule(
          module: autre ?? module,
          depotModules: modules,
          depotRessources: DepotRessources(base),
          choisir: () async {
            ouvertures++;
            return prochainFichier;
          },
          lire: (type, nom, octets) => lecture(type, nom, octets),
        ),
      ),
    );
    await attendreBase(tester);
  }

  Future<void> ajouter(WidgetTester tester) async {
    // Le bandeau de l'ajout précédent (4 s) recouvre le bas de la petite fenêtre de test : on attend qu'il parte.
    if (find.byType(SnackBar).evaluate().isNotEmpty) {
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(
      bouton('Ajouter'),
    ); // l'encart des ressources peut être sous le bas de la fenêtre de test
    await tester.pumpAndSettle();
    await tester.tap(bouton('Ajouter'));
    await attendreBase(tester);
  }

  Finder barre() => find.byKey(const ValueKey('barre-actions'));

  testWidgets('US-03 CA-1 : « Ajouter » ouvre directement le sélecteur de fichiers, sans choisir de type', (
    tester,
  ) async {
    await ouvrir(tester);
    prochainFichier = null;
    await ajouter(tester);
    expect(ouvertures, 1);
    expect(find.text('Ajouter un document'), findsNothing, reason: 'plus de volet par type de ressource');
    expect(find.text('PDF'), findsNothing);
  });

  testWidgets('US-03 CA-2 : le type de ressource se reconnaît à l’extension du fichier choisi', (tester) async {
    final types = <String>[];
    lecture = (type, nom, octets) async {
      types.add(type);
      return lireRessource(codeType: 'notebook', nomFichier: '$nom.ipynb', octets: notebook('Titre'));
    };
    await ouvrir(tester);
    prochainFichier = FichierChoisi('cours.PDF', Uint8List(0));
    await ajouter(tester);
    prochainFichier = FichierChoisi('03-Preprocessing.ipynb', Uint8List(0));
    await ajouter(tester);
    expect(types, ['pdf', 'notebook']);
  });

  testWidgets(
    'US-03 CA-4 : le notebook lu apparaît dans la liste, et un bandeau compte ses sections (comme un PDF, CA-3)',
    (tester) async {
      await ouvrir(tester);
      expect(find.text('Aucun document'), findsOneWidget);
      expect(
        find.text('Ajoutez le cours à réviser : un fichier ou des photos de pages.'),
        findsOneWidget,
        reason: 'US-98 CA-3',
      );
      await ajouter(tester);
      expect(find.text('03-Preprocessing.ipynb'), findsOneWidget);
      expect(find.text('Notebook · 2 sections'), findsOneWidget);
      expect(find.text('Document ajouté : 2 sections'), findsOneWidget);
      expect(find.text('Aucun document'), findsNothing);
    },
  );

  testWidgets(
    'US-03 CA-3 : pendant la lecture, la ressource s’affiche « Lecture du fichier… » et les boutons attendent',
    (tester) async {
      final fin = Completer<RessourceLue>();
      lecture = (type, nom, octets) => fin.future;
      await ouvrir(tester);
      await tester.ensureVisible(bouton('Ajouter'));
      await tester.pumpAndSettle();
      await tester.tap(bouton('Ajouter'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Lecture du fichier…'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(tester.widget<ButtonStyleButton>(bouton('Ajouter')).onPressed, isNull);
      fin.complete(
        lireRessource(codeType: 'notebook', nomFichier: '03-Preprocessing.ipynb', octets: notebook('Titre')),
      );
      await attendreBase(tester);
      expect(find.text('Lecture du fichier…'), findsNothing);
      expect(find.text('Notebook · 2 sections'), findsOneWidget);
    },
  );

  testWidgets('US-03 CA-9 : fermer le sélecteur sans choisir ne change rien, sans message', (tester) async {
    await ouvrir(tester);
    prochainFichier = null;
    await ajouter(tester);
    expect(find.text('Aucun document'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets(
    'US-03 CA-13 : un fichier refusé (ici d’un autre format, CA-6) prend place dans la liste ; la croix l’efface',
    (tester) async {
      await ouvrir(tester);
      await ajouter(tester);
      prochainFichier = FichierChoisi('cours.docx', Uint8List.fromList([1, 2, 3]));
      await ajouter(tester);
      expect(find.text('cours.docx'), findsOneWidget);
      expect(find.textContaining('format non accepté'), findsOneWidget);
      expect(find.text('03-Preprocessing.ipynb'), findsOneWidget, reason: 'la liste reste là');
      await tester.ensureVisible(find.byTooltip('Fermer le message'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Fermer le message'));
      await tester.pumpAndSettle();
      expect(find.text('cours.docx'), findsNothing);
    },
  );

  testWidgets('US-03 CA-7 : un PDF sans texte exploitable est refusé, avec le conseil', (tester) async {
    lecture = (type, nom, octets) async => throw const SansTexteExploitable();
    prochainFichier = FichierChoisi('scan.pdf', Uint8List(0));
    await ouvrir(tester);
    await ajouter(tester);
    expect(find.textContaining('pas de texte lisible'), findsOneWidget);
    expect(find.textContaining('notebook'), findsOneWidget);
  });

  testWidgets('US-03 CA-8 : un fichier déjà présent est refusé, sans être relu', (tester) async {
    await ouvrir(tester);
    await ajouter(tester);
    var lu = false;
    lecture = (type, nom, octets) async {
      lu = true;
      return lireRessource(codeType: type, nomFichier: nom, octets: octets);
    };
    await ajouter(tester);
    expect(find.textContaining('déjà dans ce module'), findsOneWidget);
    expect(lu, isFalse);
    expect(find.text('Notebook · 2 sections'), findsOneWidget, reason: 'une seule fois');
  });

  testWidgets(
    'US-03 CA-10 : la fiche montre le bloc « Informations » en étiquettes d’état, et la liste des ressources',
    (tester) async {
      await ouvrir(tester);
      expect(find.text('En préparation'), findsOneWidget, reason: 'résumé du bloc replié (US-63 CA-1)');
      await deplier(tester, 'Informations');
      expect(find.text('En préparation'), findsOneWidget);
      expect(find.text('Progression'), findsNothing, reason: 'seulement pour un module validé (US-80 CA-3)');
      expect(find.text('Créé le'), findsOneWidget);
      expect(
        find.textContaining(RegExp(r'\d{1,2} \S+ \d{4}')),
        findsOneWidget,
        reason: 'mois accentués compris (décembre)',
      );
      expect(find.text('Aucune'), findsOneWidget, reason: 'aucune carte');
      // Une étiquette d'état n'est pas un bouton.
      expect(
        find.ancestor(
          of: find.text('En préparation').last,
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        ),
        findsNothing,
      );
    },
  );

  testWidgets('US-03 CA-11 : un module généré ou validé n’a pas de bouton « Ajouter » (RG-06)', (tester) async {
    for (final etat in ['genere', 'valide']) {
      await base.update('module', {'etat_preparation': etat}, where: 'module_id = ?', whereArgs: [module.id]);
      final fige = (await modules.lister(module.coursId)).single;
      await ouvrir(tester, autre: fige);
      expect(bouton('Ajouter'), findsNothing, reason: etat);
      expect(find.byType(TextField), findsNothing, reason: '$etat : le nom ne se modifie plus');
      expect(find.text('Preprocessing'), findsWidgets, reason: '$etat : nom en simple texte');
    }
  });

  testWidgets(
    'US-03 CA-14 : la barre du bas change selon ce qu’on fait ; « Ajouter » est dans l’encart des ressources',
    (tester) async {
      await ouvrir(tester);
      expect(barre(), findsNothing, reason: 'rien à enregistrer, pas encore d’action du moment (Générer : US-05)');
      Finder encart() => find.ancestor(of: find.text('Aucun document'), matching: find.byType(Material)).first;
      expect(tester.widget(bouton('Ajouter')), isA<FilledButton>(), reason: 'plein, comme sous une liste remplie');
      expect(tester.getCenter(bouton('Ajouter')).dx, greaterThan(tester.getCenter(encart()).dx), reason: 'à droite');
      await ajouter(tester);
      expect(tester.widget(bouton('Ajouter')), isA<FilledButton>(), reason: 'dernière ligne de l’encart, pleine');
      expect(tester.getCenter(bouton('Ajouter')).dx, greaterThan(400), reason: 'à droite');
      expect(find.descendant(of: barre(), matching: bouton('Ajouter')), findsNothing);

      await deplier(tester, 'Réglages du module');
      await tester.enterText(find.widgetWithText(TextField, 'Nom du module'), 'Préparer les données');
      await tester.pump();
      expect(find.descendant(of: barre(), matching: bouton('Annuler')), findsOneWidget);
      expect(tester.widget(bouton('Annuler')), isA<OutlinedButton>());
      expect(tester.widget(bouton('Enregistrer')), isA<FilledButton>());
      expect(
        tester.getBottomLeft(barre()).dy,
        greaterThan(tester.view.physicalSize.height / tester.view.devicePixelRatio - 120),
      );

      await tester.tap(bouton('Annuler'));
      await tester.pump();
      expect(find.widgetWithText(TextField, 'Preprocessing'), findsOneWidget, reason: 'valeur d’origine remise');
      expect(barre(), findsNothing);
    },
  );

  testWidgets('US-03 ENF-05 : la fiche respecte les règles d’accessibilité d’Android (48 dp, contraste, étiquettes)', (
    tester,
  ) async {
    final semantique = tester.ensureSemantics();
    await ouvrir(tester);
    await ajouter(tester);
    await tester.pumpAndSettle(const Duration(seconds: 5)); // bandeau parti
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantique.dispose();
  });

  testWidgets(
    'US-03 CA-15 : le nom d’un module en préparation est un champ directement modifiable, sans curseur d’office',
    (tester) async {
      await ouvrir(tester);
      await deplier(tester, 'Réglages du module');
      final champ = tester.widget<TextField>(find.widgetWithText(TextField, 'Nom du module'));
      expect(champ.controller!.text, 'Preprocessing');
      expect(champ.autofocus, isFalse, reason: 'on vient surtout pour les ressources : pas de clavier à l’ouverture');
      await deplier(tester, 'Informations');
      // Pas de crayon pour le nom : le seul crayon de la fiche est celui du cours (US-25 CA-7).
      expect(
        find.byIcon(Icons.edit_outlined),
        findsOneWidget,
        reason: 'plus de crayon pour le nom : seul reste celui de la ligne « Cours »',
      );
      expect(
        find.descendant(of: find.byKey(const ValueKey('ligne-cours')), matching: find.byIcon(Icons.edit_outlined)),
        findsOneWidget,
      );
    },
  );

  testWidgets('US-03 CA-16 : « Enregistrer » ou la touche du clavier enregistre le nom, un bandeau le confirme', (
    tester,
  ) async {
    await ouvrir(tester);
    await deplier(tester, 'Réglages du module');
    await tester.enterText(find.widgetWithText(TextField, 'Nom du module'), 'Les bases');
    await tester.pump();
    await tester.tap(bouton('Enregistrer'));
    await attendreBase(tester);
    expect((await modules.lister(module.coursId)).single.nom, 'Les bases');
    expect(find.text('Nom enregistré'), findsOneWidget);
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Les bases')), findsOneWidget);
    expect(barre(), findsNothing, reason: 'la barre revient à l’action du moment');

    await deplier(tester, 'Réglages du module');
    await tester.enterText(find.widgetWithText(TextField, 'Nom du module'), 'Fonctions');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await attendreBase(tester);
    expect((await modules.lister(module.coursId)).single.nom, 'Fonctions');
  });

  testWidgets('US-03 CA-16 : un nom vide ou déjà pris est refusé, avec l’explication sous le champ (RG-49)', (
    tester,
  ) async {
    await modules.creer(coursId: module.coursId, nom: 'Fonctions');
    await ouvrir(tester);
    await deplier(tester, 'Réglages du module');
    await tester.enterText(find.widgetWithText(TextField, 'Nom du module'), 'fonctions');
    await tester.pump();
    await tester.tap(bouton('Enregistrer'));
    await attendreBase(tester);
    expect(find.text('Un module porte déjà ce nom dans ce cours.'), findsOneWidget);
    await deplier(tester, 'Réglages du module');
    await tester.enterText(find.widgetWithText(TextField, 'Nom du module'), '   ');
    await tester.pump();
    await tester.tap(bouton('Enregistrer'));
    await attendreBase(tester);
    expect(find.text('Le nom du module est obligatoire.'), findsOneWidget);
    expect((await modules.lister(module.coursId)).first.nom, 'Preprocessing');
  });

  testWidgets('US-03 CA-17 : quitter avec un nom modifié demande « Abandonner les modifications ? »', (tester) async {
    await ouvrir(tester);
    await deplier(tester, 'Réglages du module');
    await tester.enterText(find.widgetWithText(TextField, 'Nom du module'), 'Brouillon');
    await tester.pump();
    await tester.tap(find.byType(BackButton)); // bouton retour de material_ui
    await tester.pumpAndSettle();
    expect(find.text('Abandonner les modifications ?'), findsOneWidget);

    await tester.tap(bouton('Continuer'));
    await tester.pumpAndSettle();
    expect(find.byType(EcranFicheModule), findsOneWidget, reason: 'retour à la fiche');
    expect(find.widgetWithText(TextField, 'Brouillon'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(bouton('Abandonner'));
    await tester.pumpAndSettle();
    expect(find.text('Liste des modules'), findsOneWidget, reason: 'fiche quittée');
    expect((await modules.lister(module.coursId)).single.nom, 'Preprocessing', reason: 'rien enregistré');
  });

  testWidgets('US-03 CA-17 : sans modification, le retour quitte la fiche sans rien demander', (tester) async {
    await ouvrir(tester);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Abandonner les modifications ?'), findsNothing);
    expect(find.text('Liste des modules'), findsOneWidget);
  });

  testWidgets('US-04 CA-1 : la poubelle retire la ressource et ses sections de la liste', (tester) async {
    await ouvrir(tester);
    await ajouter(tester);
    prochainFichier = FichierChoisi('Preprocessing.ipynb', notebook('Autre'));
    await ajouter(tester);
    expect(find.byTooltip('Retirer'), findsNWidgets(2), reason: 'une poubelle au bout de chaque ligne');
    final poubelle = tester.widget<IconButton>(find.byKey(const ValueKey('retirer')).first);
    expect(
      poubelle.style?.side?.resolve({})?.color,
      CouleursStrata.marine,
      reason: 'un rond à contour, comme les boutons',
    );
    // Le rond de la poubelle s'aligne à droite sur « Ajouter » (essai du 29/11).
    final rond = find
        .descendant(of: find.byKey(const ValueKey('retirer')).first, matching: find.byType(Material))
        .first;
    expect(tester.getRect(rond).right, moreOrLessEquals(tester.getRect(bouton('Ajouter')).right, epsilon: 0.5));
    await tester.tap(find.byTooltip('Retirer').first);
    await tester.pumpAndSettle();
    expect(find.text('Retirer ce document ?'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: bouton('Retirer')));
    await attendreBase(tester);
    expect(find.text('03-Preprocessing.ipynb'), findsNothing);
    expect(find.text('Preprocessing.ipynb'), findsOneWidget);
    expect(find.text('Document retiré : 03-Preprocessing.ipynb'), findsOneWidget);
    expect(await DepotRessources(base).lister(module.id), hasLength(1));
  });

  testWidgets('US-04 CA-1 : la poubelle est annoncée « Retirer » et suivie du nom de la ressource', (tester) async {
    final semantique = tester.ensureSemantics();
    await ouvrir(tester);
    await ajouter(tester);
    expect(find.bySemanticsLabel(RegExp('Retirer 03-Preprocessing.ipynb')), findsOneWidget);
    semantique.dispose();
  });

  testWidgets('US-04 CA-2 : un module généré ou validé n’a pas de poubelle (RG-06)', (tester) async {
    await ouvrir(tester);
    await ajouter(tester);
    for (final etat in ['genere', 'valide']) {
      await base.update('module', {'etat_preparation': etat}, where: 'module_id = ?', whereArgs: [module.id]);
      final fige = (await modules.lister(module.coursId)).single;
      await ouvrir(tester, autre: fige);
      // La ligne « Cours » (US-25 CA-7) allonge les informations : les ressources peuvent être plus bas.
      await tester.scrollUntilVisible(find.text('03-Preprocessing.ipynb'), 200);
      expect(find.text('03-Preprocessing.ipynb'), findsOneWidget, reason: etat);
      expect(find.byTooltip('Retirer'), findsNothing, reason: etat);
    }
  });

  testWidgets('US-04 CA-3 : une fenêtre demande confirmation ; « Annuler » garde la ressource', (tester) async {
    await ouvrir(tester);
    await ajouter(tester);
    await tester.tap(find.byTooltip('Retirer'));
    await tester.pumpAndSettle();
    expect(find.text('Retirer ce document ?'), findsOneWidget);
    expect(find.textContaining('03-Preprocessing.ipynb sera retiré du module, avec ses 2 sections'), findsOneWidget);
    expect(await DepotRessources(base).lister(module.id), hasLength(1), reason: 'rien n’est retiré avant de confirmer');
    await tester.tap(bouton('Annuler'));
    await attendreBase(tester);
    expect(find.text('Retirer ce document ?'), findsNothing);
    expect(find.text('03-Preprocessing.ipynb'), findsOneWidget);
    expect(await DepotRessources(base).lister(module.id), hasLength(1));
  });
  testWidgets('US-37 CA-1 : un fichier Markdown s’ajoute comme un notebook, avec son icône et « Markdown »', (
    tester,
  ) async {
    await ouvrir(tester);
    prochainFichier = FichierChoisi(
      'Notes de cours.md',
      Uint8List.fromList(utf8.encode('# Régression\nUne droite.\n## Moindres carrés\nLa somme des carrés.')),
    );
    await ajouter(tester);
    expect(find.text('Notes de cours.md'), findsOneWidget);
    expect(find.text('Markdown · 2 sections'), findsOneWidget);
    expect(find.byIcon(Icons.article_outlined), findsOneWidget);
    expect(find.text('Document ajouté : 2 sections'), findsOneWidget);
  });
}
