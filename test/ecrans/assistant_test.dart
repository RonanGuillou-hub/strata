// US-24 : l'assistant de création d'un module (maquette de l'écran Module, variante B, états B1 à B7).
// Le sélecteur de fichiers et le service d'IA sont des doublures.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/lecture_ressources.dart';
import 'package:strata/ecrans/fiche_module.dart';
import 'package:strata/ecrans/modules_du_cours.dart';
import 'package:strata/ecrans/selecteur_fichier.dart';
import 'package:strata/ecrans/verification.dart';
import 'package:strata/regles/generateur.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';
import '../aides/service_ia.dart';

Uint8List notebook() => Uint8List.fromList(
  utf8.encode(
    jsonEncode({
      'cells': [
        {
          'cell_type': 'markdown',
          'source': ['# Split\n', 'On sépare les données.\n'],
        },
        {
          'cell_type': 'markdown',
          'source': ['## Encodage\n', 'On encode les catégories.\n'],
        },
      ],
    }),
  ),
);

String reponse(int n) => jsonEncode({
  'cartes': [
    for (var i = 1; i <= n; i++)
      {
        'section': 1,
        'type': 'question_ouverte',
        'palier': 'simple',
        'question': 'Question $i ?',
        'reponse': 'Réponse $i',
        'propositions': <String>[],
        'eclaircissement': 'Éclaircissement $i',
      },
  ],
});

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotModules modules;
  late Cours cours;
  late ServiceIaFactice service;
  late Generateur generateur;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    modules = DepotModules(base);
    cours = await DepotCours(base).creer(nom: 'Python');
    service = ServiceIaFactice();
    final depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    generateur = Generateur(base: base, service: service, depotCle: depotCle);
  });
  tearDown(() => base.close());

  Future<List<String>> noms() async => [for (final m in await modules.lister(cours.id)) m.nom];

  /// La liste des modules, puis « + » : l'assistant à l'étape 1.
  Future<void> ouvrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranModulesDuCours(cours: cours, depotModules: modules, generateur: generateur),
      ),
    );
    await attendreBase(tester);
    await tester.tap(find.byTooltip('Ajouter un module'));
    await attendreBase(tester);
  }

  /// La liste des modules, avec un sélecteur qui rend un notebook (US-03), puis « + » : l'assistant à l'étape 1.
  Future<void> ouvrirAssistant(WidgetTester tester, {Future<void> Function()? parametres}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranModulesDuCours(
          cours: cours,
          depotModules: modules,
          generateur: generateur,
          parametres: parametres,
          choisir: () async => FichierChoisi('03-Preprocessing.ipynb', notebook()),
          lire: (type, nom, octets) async => lireRessource(codeType: type, nomFichier: nom, octets: octets),
        ),
      ),
    );
    await attendreBase(tester);
    await tester.tap(find.byTooltip('Ajouter un module'));
    await attendreBase(tester);
  }

  Future<void> nommer(WidgetTester tester, String nom) async {
    await tester.enterText(find.widgetWithText(TextField, 'Nom du module'), nom);
    await tester.pump();
    await tester.tap(bouton('Suivant'));
    await attendreBase(tester);
  }

  Future<void> ajouterRessource(WidgetTester tester) async {
    await tester.tap(bouton('Ajouter'));
    await attendreBase(tester);
  }

  /// Laisse la génération avancer jusqu'à ce que [condition] soit vraie (la base répond hors du temps simulé).
  Future<void> attendreQue(WidgetTester tester, bool Function() condition) async {
    for (var i = 0; i < 60 && !condition(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    expect(condition(), isTrue);
  }

  /// Jusqu'à l'étape 3, récapitulatif affiché.
  Future<void> jusquAGeneration(WidgetTester tester, {Future<void> Function()? parametres}) async {
    await ouvrirAssistant(tester, parametres: parametres);
    await nommer(tester, 'Preprocessing');
    await ajouterRessource(tester);
    await tester.tap(bouton('Suivant'));
    await attendreBase(tester);
  }

  testWidgets('US-24 CA-1 : « + » ouvre l’assistant à l’étape 1, jauge et curseur dans le champ ; accessible', (
    tester,
  ) async {
    final semantique = tester.ensureSemantics();
    await ouvrir(tester);
    expect(find.byType(EcranAssistantModule), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing, reason: 'plus de fenêtre « Nouveau module »');
    expect(find.text('Étape 1 sur 4'), findsOneWidget);
    expect(find.text('Nom du module'), findsWidgets);
    final champ = tester.widget<TextField>(find.byKey(const ValueKey('nom-module')));
    expect(champ.autofocus, isTrue);
    expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, .25);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantique.dispose();
  });

  testWidgets('US-24 CA-9 : un nom vide ou déjà pris est refusé sous le champ ; un nom libre crée le module', (
    tester,
  ) async {
    await modules.creer(coursId: cours.id, nom: 'Bases');
    await ouvrirAssistant(tester);
    await nommer(tester, '  ');
    expect(find.text('Le nom du module est obligatoire.'), findsOneWidget);
    await nommer(tester, 'bases');
    expect(find.text('Un module porte déjà ce nom dans ce cours.'), findsOneWidget);
    expect(await noms(), ['Bases']);
    await nommer(tester, 'Preprocessing');
    expect(find.text('Étape 2 sur 4'), findsOneWidget);
    expect(await noms(), ['Bases', 'Preprocessing'], reason: 'créé à la fin, en préparation');
  });

  testWidgets('US-24 CA-10 : fermer l’assistant à l’étape 1 ne crée rien (croix ou retour d’Android)', (tester) async {
    await ouvrir(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Nom du module'), 'Brouillon');
    await tester.tap(find.byTooltip('Fermer l’assistant'));
    await attendreBase(tester);
    expect(find.byType(EcranAssistantModule), findsNothing);
    expect(await noms(), isEmpty);

    await tester.tap(find.byTooltip('Ajouter un module'));
    await attendreBase(tester);
    await tester.binding.handlePopRoute();
    await attendreBase(tester);
    expect(find.byType(EcranAssistantModule), findsNothing);
    expect(await noms(), isEmpty);
  });

  testWidgets('US-24 CA-2 : l’étape 2 reprend l’encart des ressources ; « Suivant » s’allume à la première', (
    tester,
  ) async {
    await ouvrirAssistant(tester);
    await nommer(tester, 'Preprocessing');
    expect(find.text('Ajout des ressources'), findsOneWidget);
    expect(find.text('Aucune ressource'), findsOneWidget);
    ButtonStyleButton suivant() => tester.widget<ButtonStyleButton>(bouton('Suivant'));
    expect(suivant().onPressed, isNull);
    await ajouterRessource(tester);
    expect(find.text('03-Preprocessing.ipynb'), findsOneWidget);
    expect(suivant().onPressed, isNotNull);
  });

  testWidgets('US-04 CA-1 : à l’étape 2, la poubelle retire la ressource ; « Suivant » s’éteint sans ressource', (
    tester,
  ) async {
    await ouvrirAssistant(tester);
    await nommer(tester, 'Preprocessing');
    await ajouterRessource(tester);
    await tester.tap(find.byTooltip('Retirer'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: bouton('Retirer')));
    await attendreBase(tester);
    expect(find.text('03-Preprocessing.ipynb'), findsNothing);
    expect(find.text('Aucune ressource'), findsOneWidget);
    expect(tester.widget<ButtonStyleButton>(bouton('Suivant')).onPressed, isNull);
  });

  testWidgets('US-24 CA-6 : « Plus tard » à l’étape 2 ramène à la liste, le module y reste en préparation', (
    tester,
  ) async {
    await ouvrirAssistant(tester);
    await nommer(tester, 'Preprocessing');
    await tester.tap(bouton('Plus tard'));
    await attendreBase(tester);
    expect(find.byType(EcranAssistantModule), findsNothing);
    expect(find.byType(EcranModulesDuCours), findsOneWidget);
    expect((await modules.lister(cours.id)).single.etatPreparation, EtatPreparation.enPreparation);
  });

  testWidgets('US-24 CA-8 : le retour d’Android revient à l’étape précédente ; renommer ne crée pas de second module', (
    tester,
  ) async {
    await ouvrirAssistant(tester);
    await nommer(tester, 'Preprocesing');
    await tester.binding.handlePopRoute();
    await attendreBase(tester);
    expect(find.text('Étape 1 sur 4'), findsOneWidget);
    expect(find.text('Preprocesing'), findsOneWidget, reason: 'le nom déjà donné');
    await nommer(tester, 'Preprocessing');
    expect(find.text('Étape 2 sur 4'), findsOneWidget);
    expect(await noms(), ['Preprocessing']);
  });

  testWidgets('US-24 CA-3 : l’étape 3 prévient et récapitule ; « Retour » revient aux ressources', (tester) async {
    await jusquAGeneration(tester);
    expect(find.text('Étape 3 sur 4'), findsOneWidget);
    expect(find.text('Après la génération, les ressources de ce module ne pourront plus changer.'), findsOneWidget);
    expect(find.text('1 ressource, 2 sections · 30 cartes au plus · une à deux minutes.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing, reason: 'la page sert de confirmation');
    await tester.tap(bouton('Retour'));
    await attendreBase(tester);
    expect(find.text('Étape 2 sur 4'), findsOneWidget);
  });

  testWidgets('US-24 CA-4 : la génération réussie, l’étape 4 annonce les cartes ; « Commencer » ouvre la '
      'vérification avec la jauge ; CA-5 : validé, l’assistant se ferme sur la fiche', (tester) async {
    await jusquAGeneration(tester);
    await tester.tap(bouton('Générer'));
    await tester.pump();
    await attendreQue(tester, () => service.enAttente);
    expect(bouton('Arrêter'), findsOneWidget);
    expect(find.text('Génération des cartes'), findsWidgets);
    // L'aide parle de l'assistant, pas de la liste des modules (essai d'US-24).
    expect(find.textContaining('Vous pouvez fermer l’assistant'), findsOneWidget);
    expect(find.textContaining('la liste des modules'), findsNothing);
    service.repondre(reponse(2));
    await attendreQue(tester, () => find.text('Étape 4 sur 4').evaluate().isNotEmpty);
    await attendreBase(tester);
    expect(find.text('2 cartes à vérifier'), findsOneWidget);

    await tester.tap(bouton('Commencer'));
    await attendreBase(tester);
    expect(find.byType(EcranVerification), findsOneWidget);
    expect(find.text('Étape 4 sur 4'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tester.tap(bouton('Accepter'));
      await attendreBase(tester);
    }
    await tester.tap(bouton('Valider'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: bouton('Valider')));
    await attendreBase(tester);
    expect(find.byType(EcranAssistantModule), findsNothing);
    expect(find.byType(EcranFicheModule), findsOneWidget);
    expect(find.text('Module validé : 2 cartes actives'), findsOneWidget);
    expect((await modules.lister(cours.id)).single.etatPreparation, EtatPreparation.valide);
  });

  testWidgets('US-24 CA-6 : fermer pendant la génération mène à la fiche, et la génération continue', (tester) async {
    await jusquAGeneration(tester);
    await tester.tap(bouton('Générer'));
    await tester.pump();
    await attendreQue(tester, () => service.enAttente);
    await tester.tap(find.byTooltip('Fermer l’assistant'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(EcranFicheModule), findsOneWidget);
    expect(service.enAttente, isTrue, reason: 'la génération continue');
    service.repondre(reponse(1));
    await attendreQue(tester, () => find.text('Vérifier').evaluate().isNotEmpty);
  });

  testWidgets('US-24 CA-6 : « Plus tard » à l’étape 4 mène à la fiche ; CA-7 : rouvrir le module ouvre la fiche', (
    tester,
  ) async {
    await jusquAGeneration(tester);
    await tester.tap(bouton('Générer'));
    await tester.pump();
    await attendreQue(tester, () => service.enAttente);
    service.repondre(reponse(1));
    await attendreQue(tester, () => find.text('Étape 4 sur 4').evaluate().isNotEmpty);
    await attendreBase(tester);
    await tester.tap(bouton('Plus tard'));
    await attendreBase(tester);
    expect(find.byType(EcranFicheModule), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await attendreBase(tester);
    await tester.tap(find.text('Preprocessing'));
    await attendreBase(tester);
    expect(find.byType(EcranFicheModule), findsOneWidget);
    expect(find.byType(EcranAssistantModule), findsNothing);
  });

  testWidgets('US-24 CA-3 : « Arrêter » pendant la génération revient à l’étape 2 ; étape 3 accessible', (
    tester,
  ) async {
    final semantique = tester.ensureSemantics();
    await jusquAGeneration(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await tester.tap(bouton('Générer'));
    await tester.pump();
    await attendreQue(tester, () => service.enAttente);
    await tester.tap(bouton('Arrêter'));
    await attendreQue(tester, () => find.text('Étape 2 sur 4').evaluate().isNotEmpty);
    expect(find.text('Génération arrêtée'), findsOneWidget);
    expect((await modules.lister(cours.id)).single.etatPreparation, EtatPreparation.enPreparation);
    semantique.dispose();
  });

  group('US-40 : la clé d’accès à l’étape 3 de l’assistant', () {
    late DepotCle sansCle;
    late int ouvertures;

    setUp(() {
      sansCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
      generateur = Generateur(base: base, service: service, depotCle: sansCle);
      ouvertures = 0;
    });

    /// Paramètres, simulé : la clé y est saisie et enregistrée, puis on revient à l'assistant.
    Future<void> parametres() async {
      ouvertures++;
      await sansCle.enregistrer('sk-ant-cle-essai-1234');
    }

    FilledButton generer(WidgetTester tester) =>
        tester.widget<FilledButton>(find.ancestor(of: find.text('Générer'), matching: find.byType(FilledButton)));

    testWidgets('US-40 CA-2 : sans clé, un cadre « Clé d’accès » et « Saisir » ; « Générer » grisé', (tester) async {
      await jusquAGeneration(tester, parametres: parametres);
      expect(find.text('Étape 3 sur 4'), findsOneWidget);
      expect(find.byKey(const ValueKey('cadre-cle-assistant')), findsOneWidget);
      expect(find.text('Il faut une clé d’accès pour générer les cartes.'), findsOneWidget);
      expect(tester.widget(bouton('Saisir')), isA<OutlinedButton>());
      expect(generer(tester).onPressed, isNull);
    });

    testWidgets('US-40 CA-3 : la clé enregistrée dans Paramètres, le cadre disparaît et « Générer » s’active', (
      tester,
    ) async {
      await jusquAGeneration(tester, parametres: parametres);
      await tester.tap(bouton('Saisir'));
      await attendreBase(tester);
      expect(ouvertures, 1);
      expect(find.text('Étape 3 sur 4'), findsOneWidget, reason: 'l’assistant reste à l’étape 3');
      expect(find.byKey(const ValueKey('cadre-cle-assistant')), findsNothing);
      expect(generer(tester).onPressed, isNotNull);
    });

    testWidgets('US-40 CA-3 : revenu de Paramètres sans clé, le cadre reste et « Générer » aussi grisé', (
      tester,
    ) async {
      await jusquAGeneration(tester, parametres: () async => ouvertures++);
      await tester.tap(bouton('Saisir'));
      await attendreBase(tester);
      expect(find.byKey(const ValueKey('cadre-cle-assistant')), findsOneWidget);
      expect(generer(tester).onPressed, isNull);
    });
  });

  testWidgets('US-40 CA-2 : avec une clé enregistrée, pas de cadre de clé à l’étape 3', (tester) async {
    await jusquAGeneration(tester);
    expect(find.byKey(const ValueKey('cadre-cle-assistant')), findsNothing);
  });
}
