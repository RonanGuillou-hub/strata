// US-77 : traduire un mot tapé dans sa langue depuis l'écran « Mots » (maquette du 14/12/2026, version B : les
// traductions dans un volet). Le service d'IA est une doublure.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/ecrans/mots.dart';
import 'package:strata/regles/generateur.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';
import '../aides/service_ia.dart';

String reponse(List<(String, String)> traductions, {String precision = ''}) => jsonEncode({
  'precision': precision,
  'traductions': [
    for (final (m, n) in traductions) {'mot': m, 'nuance': n},
  ],
});

void main() {
  sqfliteFfiInit();
  late Database base;
  late Module semaine1;
  late DepotMots mots;
  late ServiceIaFactice service;
  late Generateur generateur;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    final depot = DepotCours(base);
    final anglais = await depot.reglerLangueApprise((await depot.creer(nom: 'Anglais')).id, 'en');
    semaine1 = await DepotModules(base).creer(coursId: anglais.id, nom: 'Semaine 1');
    mots = DepotMots(base);
    service = ServiceIaFactice();
    final depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    generateur = Generateur(base: base, service: service, depotCle: depotCle);
  });
  tearDown(() => base.close());

  Future<void> ouvrir(WidgetTester tester, {bool avecService = true}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranMots(
          moduleId: semaine1.id,
          nomModule: 'Semaine 1',
          nomCours: 'Anglais',
          langue: 'anglais',
          depot: mots,
          generateur: avecService ? generateur : null,
        ),
      ),
    );
    await attendreBase(tester);
  }

  /// Tape [mot], « Traduire », et le service répond [json].
  Future<void> traduire(WidgetTester tester, String json, {String mot = 'louche'}) async {
    await tester.enterText(find.byKey(const ValueKey('champ-mot')), mot);
    await tester.pump();
    await tester.tap(bouton('Traduire'));
    await tester.pump();
    expect(find.text('Strata traduit « $mot »…'), findsOneWidget);
    service.repondre(json);
    await attendreBase(tester);
  }

  testWidgets('US-77 CA-1 : « Traduire » à côté de « Ajouter », actif dès qu’un mot est tapé, pas pour la grammaire', (
    tester,
  ) async {
    await ouvrir(tester);
    expect(find.text('Un mot dans votre langue ? « Traduire » le donne en anglais.'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(find.byKey(const ValueKey('traduire'))).onPressed, isNull);
    await tester.enterText(find.byKey(const ValueKey('champ-mot')), 'louche');
    await tester.pump();
    expect(tester.widget<OutlinedButton>(find.byKey(const ValueKey('traduire'))).onPressed, isNotNull);
    expect(service.appels, isEmpty, reason: 'rien n’est détecté seul');
    await tester.tap(find.text('Grammaire'));
    await tester.pump();
    expect(find.byKey(const ValueKey('traduire')), findsNothing);
  });

  testWidgets('US-77 CA-1 : sans service d’IA, pas de « Traduire »', (tester) async {
    await ouvrir(tester, avecService: false);
    expect(find.byKey(const ValueKey('traduire')), findsNothing);
  });

  testWidgets('US-77 CA-3 : le volet des traductions ; le choix remplit le mot, le mot tapé devient le sens', (
    tester,
  ) async {
    await mots.ajouter(semaine1.id, 'shady', sens: 'douteux');
    await ouvrir(tester);
    await traduire(tester, reponse([('a ladle', 'l’ustensile de cuisine'), ('shady', 'douteux')]));
    expect(find.text('Traduire « louche »'), findsOneWidget);
    expect(find.text('l’ustensile de cuisine'), findsOneWidget);
    expect(find.text('douteux · Déjà dans le cours'), findsOneWidget);
    await tester.tap(find.text('a ladle'));
    await attendreBase(tester);
    expect(tester.widget<TextField>(find.byKey(const ValueKey('champ-mot'))).controller!.text, 'a ladle');
    expect(tester.widget<TextField>(find.byKey(const ValueKey('champ-sens'))).controller!.text, 'louche');
    expect((await mots.lister(semaine1.id)).map((m) => m.mot), ['shady'], reason: 'rien n’est ajouté seul');
    await tester.tap(bouton('Ajouter'));
    await attendreBase(tester);
    final ladle = (await mots.lister(semaine1.id)).firstWhere((m) => m.mot == 'a ladle');
    expect(ladle.sens, 'louche');
  });

  testWidgets('US-77 CA-4 : un mot inconnu est dit sous le champ, sans volet', (tester) async {
    await ouvrir(tester);
    await traduire(tester, reponse([], precision: '« lovche » n’existe pas ; peut-être « louche » ?'), mot: 'lovche');
    expect(find.text('« lovche » n’existe pas ; peut-être « louche » ?'), findsOneWidget);
    expect(find.text('Traduire « lovche »'), findsNothing);
  });

  testWidgets('US-77 CA-2 : « Arrêter » coupe l’appel, le mot tapé reste', (tester) async {
    await ouvrir(tester);
    await tester.enterText(find.byKey(const ValueKey('champ-mot')), 'louche');
    await tester.pump();
    await tester.tap(bouton('Traduire'));
    await tester.pump();
    await tester.tap(bouton('Arrêter'));
    await attendreBase(tester);
    expect(find.text('Strata traduit « louche »…'), findsNothing);
    expect(tester.widget<TextField>(find.byKey(const ValueKey('champ-mot'))).controller!.text, 'louche');
  });
}
