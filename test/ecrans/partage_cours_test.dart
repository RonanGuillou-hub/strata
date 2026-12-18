// US-86 : partager un cours depuis l'onglet Cours, l'importer par « + », l'aperçu et le refus d'un fichier. Le partage
// d'Android et le sélecteur de fichiers sont des doublures.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/echange_cours.dart';
import 'package:strata/ecrans/fiche_cours.dart';
import 'package:strata/ecrans/import_cours.dart';
import 'package:strata/ecrans/selecteur_fichier.dart';
import 'package:strata/ecrans/volet.dart';

import '../aides/cle.dart';
import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late Directory dossier;

  /// Le fichier « Python.strata » d'un autre Strata : deux modules de trois cartes.
  late Uint8List fichierPython;
  final partages = <(String, Uint8List)>[];
  final messages = <(String, String)>[];
  FichierChoisi? choisi;

  setUpAll(() async {
    dossier = Directory.systemTemp.createTempSync('us86');
    final autre = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: '${dossier.path}/autre.db');
    final python = (await DepotCours(autre).creer(nom: 'Python')).id;
    await creerModuleValide(autre, python, 'Numpy');
    await creerModuleValide(autre, python, 'Preprocessing');
    fichierPython = await exporterCours(autre, python);
    await autre.close();
  });
  tearDownAll(() => dossier.deleteSync(recursive: true));

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    await DepotCours(base).creer(nom: 'Anglais');
    partages.clear();
    messages.clear();
    choisi = null;
  });
  tearDown(() => base.close());

  Future<void> lancer(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      StrataApp(
        base: base,
        coffre: CoffreMemoire(),
        partagerCours: (nom, octets, {required sujet, required texte}) async {
          partages.add((nom, octets));
          messages.add((sujet, texte));
          return true;
        },
        choisirCours: () async => choisi,
      ),
    );
    await attendreBase(tester);
    await ongletCours(tester);
  }

  Future<void> importerPar(WidgetTester tester, Uint8List octets, {String nom = 'Python.strata'}) async {
    choisi = FichierChoisi(nom, octets);
    await tester.tap(find.byTooltip('Ajouter un cours'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Importer un cours'));
    await attendreQue(tester, () => find.byType(EcranImportCours).evaluate().isNotEmpty);
    await attendreBase(tester);
  }

  testWidgets('US-86 CA-1 : « Partager le cours », en tête du volet, envoie « Anglais.strata » au partage', (
    tester,
  ) async {
    await lancer(tester);
    await tester.tap(find.byTooltip('Plus d’actions pour Anglais'));
    await tester.pumpAndSettle();
    final choix = [for (final c in tester.widgetList<ChoixVolet>(find.byType(ChoixVolet))) c.libelle];
    expect(choix.first, 'Partager le cours');
    await tester.tap(find.text('Partager le cours'));
    await attendreQue(tester, () => partages.isNotEmpty);
    final (nom, octets) = partages.single;
    expect(nom, 'Anglais.strata');
    expect((jsonDecode(utf8.decode(octets)) as Map)['format'], 'strata-cours');
  });

  testWidgets('US-86 CA-1 : un courriel reçoit un objet et un message tout prêts, à changer au besoin', (tester) async {
    await tester.runAsync(() async {
      final anglais = (await DepotCours(base).lister()).single.id;
      await creerModuleValide(base, anglais, 'Semaine 1');
    });
    await lancer(tester);
    await tester.tap(find.byTooltip('Plus d’actions pour Anglais'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Partager le cours'));
    await attendreQue(tester, () => messages.isNotEmpty);
    final (sujet, texte) = messages.single;
    expect(sujet, 'Cours Strata : Anglais');
    expect(texte, contains('« Anglais » (1 module, 3 cartes prêtes à réviser)'));
    expect(texte, contains('« Anglais.strata »'));
    // Des étapes numérotées, par le sélecteur de Strata ; plus « touche le fichier », qui échoue sur Samsung (18/12).
    expect(texte, contains('1. Enregistre le fichier joint'));
    expect(texte, contains('2. Ouvre Strata, onglet Cours, touche « + » puis « Importer un cours ».'));
    expect(texte, contains('3. Choisis le fichier'));
    expect(texte, isNot(contains('Ouvrir avec')));
  });

  testWidgets('US-86 CA-3 : « + » propose « Créer un cours » ou « Importer un cours »', (tester) async {
    await lancer(tester);
    await tester.tap(find.byTooltip('Ajouter un cours'));
    await tester.pumpAndSettle();
    expect(find.text('Ajouter un cours'), findsOneWidget);
    await tester.tap(find.text('Créer un cours'));
    await tester.pumpAndSettle();
    expect(find.byType(EcranFicheCours), findsOneWidget);
  });

  testWidgets('US-86 CA-3 : l’aperçu dit ce qui arrive, avant « Importer »', (tester) async {
    await lancer(tester);
    await importerPar(tester, fichierPython);
    expect(find.text('Importer un cours'), findsOneWidget);
    expect(find.text('Python.strata'), findsOneWidget);
    expect(find.text('Python'), findsOneWidget);
    expect(find.textContaining('Cours de ressources · partagé le'), findsOneWidget);
    expect(find.byKey(const ValueKey('import-modules')), findsOneWidget);
    expect(find.text('Numpy'), findsOneWidget);
    expect(find.text('Preprocessing'), findsOneWidget);
    expect(find.textContaining('prêtes à réviser'), findsOneWidget);
    expect(find.textContaining('Le texte des cours n’est pas inclus'), findsOneWidget);
    expect(bouton('Annuler'), findsOneWidget);
    expect(bouton('Importer'), findsOneWidget);
  });

  testWidgets('US-86 CA-4 : « Importer » ajoute le cours, prêt à réviser, et le dit', (tester) async {
    await lancer(tester);
    await importerPar(tester, fichierPython);
    await tester.tap(bouton('Importer'));
    // Le message vient une fois le cours importé ; l'écran se ferme ensuite, le temps de son animation.
    await attendreQue(tester, () => find.textContaining('importé :').evaluate().isNotEmpty);
    await tester.pumpAndSettle();
    expect(find.byType(EcranImportCours), findsNothing);
    expect(find.text('« Python » importé : 2 modules, 6 cartes.'), findsOneWidget);
    expect(find.text('Python'), findsOneWidget, reason: 'dans l’onglet Cours');
    expect(find.byKey(const ValueKey('cours-mis-en-avant')), findsOneWidget, reason: 'entouré de vert');
    await tester.pump(const Duration(seconds: 3));
    expect(find.byKey(const ValueKey('cours-mis-en-avant')), findsNothing, reason: 'un instant seulement');
    await tester.runAsync(() async {
      expect([for (final c in await DepotCours(base).lister()) c.nom], containsAll(['Anglais', 'Python']));
    });
  });

  testWidgets('US-86 CA-3 : « Annuler » n’ajoute rien', (tester) async {
    await lancer(tester);
    await importerPar(tester, fichierPython);
    await tester.tap(bouton('Annuler'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      expect(await DepotCours(base).lister(), hasLength(1));
    });
  });

  testWidgets('US-86 CA-5 : un nom déjà pris est annoncé, et le cours arrive sous « Python (2) »', (tester) async {
    await tester.runAsync(() => DepotCours(base).creer(nom: 'Python'));
    await lancer(tester);
    await importerPar(tester, fichierPython);
    expect(find.text('Python (2)'), findsOneWidget);
    expect(find.textContaining('Vous avez déjà un cours « Python »'), findsOneWidget);
    await tester.tap(bouton('Importer'));
    // Le message vient une fois le cours importé ; l'écran se ferme ensuite, le temps de son animation.
    await attendreQue(tester, () => find.textContaining('importé :').evaluate().isNotEmpty);
    await tester.pumpAndSettle();
    expect(find.byType(EcranImportCours), findsNothing);
    expect(find.text('« Python (2) » importé : 2 modules, 6 cartes.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('US-86 CA-6 : un fichier abîmé est refusé, « Fermer », rien n’est ajouté', (tester) async {
    await lancer(tester);
    await importerPar(tester, Uint8List.fromList(utf8.encode('pas un cours')), nom: 'photo.jpg');
    expect(find.text('Ce fichier ne peut pas être importé.'), findsOneWidget);
    expect(find.textContaining('abîmé'), findsOneWidget);
    expect(find.text('Rien n’a été ajouté.'), findsOneWidget);
    expect(bouton('Importer'), findsNothing);
    await tester.tap(bouton('Fermer'));
    await tester.pumpAndSettle();
    expect(find.byType(EcranImportCours), findsNothing);
  });

  testWidgets('US-86 CA-7 : le lecteur d’écran lit l’aperçu en une phrase', (tester) async {
    final semantique = tester.ensureSemantics();
    await lancer(tester);
    await importerPar(tester, fichierPython);
    expect(
      find.bySemanticsLabel(RegExp(r'^Python, cours de ressources, partagé le .+, 2 modules, 6 cartes$')),
      findsOneWidget,
    );
    semantique.dispose();
  });
}
