// US-90 : un cours de langue et un cours de ressources se distinguent dans l'onglet Cours, par leur icône et le début
// de leur ligne.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/donnees/lecture_ressources.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotCours cours;
  late int python, londres;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    cours = DepotCours(base);
    python = (await cours.creer(nom: 'Python')).id;
    londres = (await cours.reglerLangueApprise((await cours.creer(nom: 'Londres')).id, 'en')).id;
    await cours.reglerNiveau(londres, 'B2');
  });
  tearDown(() => base.close());

  Future<void> lancer(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(StrataApp(base: base, coffre: CoffreMemoire()));
    await attendreBase(tester);
    await ongletCours(tester);
  }

  Finder dans(String cle, Finder f) => find.descendant(of: find.byKey(ValueKey(cle)), matching: f);

  /// Deux ressources dans un module de Python, et un mot dans un module de Londres, qui n'est pas une ressource.
  Future<void> remplir() async {
    final module = await DepotModules(base).creer(coursId: python, nom: 'Numpy');
    for (final nom in ['cours.pdf', 'exercices.pdf']) {
      await DepotRessources(base).ajouter(
        module.id,
        RessourceLue(
          codeType: 'pdf',
          nomFichier: nom,
          contenu: 'Le cours',
          sections: const [SectionLue(rang: 1, niveau: 1, titre: 'Tableaux', contenu: 'Un tableau.')],
        ),
      );
    }
    final semaine = await DepotModules(base).creer(coursId: londres, nom: 'Semaine 1');
    await DepotMots(base).ajouter(semaine.id, 'to wear');
  }

  testWidgets('US-90 CA-1 : chaque sorte de cours a son icône : traduction pour la langue, livre pour les ressources', (
    tester,
  ) async {
    await lancer(tester);
    expect(dans('cours-$londres', find.byIcon(Icons.translate)), findsOneWidget);
    expect(dans('cours-$python', find.byIcon(Icons.menu_book)), findsOneWidget);
    for (final cle in ['cours-$londres', 'cours-$python']) {
      expect(dans(cle, find.byIcon(Icons.school)), findsNothing, reason: 'la toque n’est plus sur les cartes de cours');
    }
  });

  testWidgets('US-90 CA-2 : la ligne commence par la langue et le niveau, ou par le nombre de ressources', (
    tester,
  ) async {
    await remplir();
    await lancer(tester);
    expect(dans('cours-$londres', find.text('Anglais B2 · 1 module')), findsOneWidget);
    expect(dans('cours-$python', find.text('2 ressources · 1 module')), findsOneWidget);
  });

  testWidgets('US-90 CA-2 : un cours de ressources sans ressource le dit', (tester) async {
    await lancer(tester);
    expect(dans('cours-$python', find.text('Aucune ressource · Aucun module')), findsOneWidget);
  });

  testWidgets('US-90 CA-3 : un cours de langue archivé garde son icône et sa langue', (tester) async {
    await cours.archiver(londres);
    await lancer(tester);
    await tester.tap(find.byKey(const ValueKey('filtre-archives')));
    await tester.pumpAndSettle();
    expect(dans('cours-archive-$londres', find.byIcon(Icons.translate)), findsOneWidget);
    expect(dans('cours-archive-$londres', find.text('Anglais B2 · Aucun module')), findsOneWidget);
  });

  testWidgets('US-90 CA-4 : le lecteur d’écran dit la langue et le niveau avec le reste de la carte', (tester) async {
    final semantique = tester.ensureSemantics();
    await lancer(tester);
    expect(find.bySemanticsLabel(RegExp(r'^Londres, anglais B2, Aucun module')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Python, aucune ressource, Aucun module')), findsOneWidget);
    semantique.dispose();
  });
}
