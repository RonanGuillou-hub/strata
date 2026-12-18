// US-87 : générer en différé les cartes de mots et de sujets depuis la fiche du module : le choix dans la fenêtre
// « Générer », l'attente et « Annuler ». Le service par lot et la tâche de fond sont des doublures.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/ecrans/fiche_module.dart';
import 'package:strata/regles/generateur.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';
import '../aides/service_ia.dart';
import '../aides/service_lot.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotModules modules;
  late Module module;
  late ServiceIaFactice service;
  late ServiceLotFactice lots;
  late Generateur generateur;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    modules = DepotModules(base);
    final depot = DepotCours(base);
    final cours = (await depot.reglerLangueApprise((await depot.creer(nom: 'Anglais')).id, 'en')).id;
    await depot.reglerNiveau(cours, 'B1');
    module = await modules.creer(coursId: cours, nom: 'Semaine 1');
    await DepotMots(base).ajouter(module.id, 'to wear');
    await DepotMots(base).ajouter(module.id, 'present perfect', sujet: true);
    service = ServiceIaFactice();
    lots = ServiceLotFactice();
    final depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    generateur = Generateur(base: base, service: service, depotCle: depotCle, lots: lots, fond: TacheDeFondFactice());
  });
  tearDown(() => base.close());

  Future<void> ouvrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranFicheModule(
          module: module,
          depotModules: modules,
          depotRessources: DepotRessources(base),
          generateur: generateur,
        ),
      ),
    );
    await attendreBase(tester);
  }

  Finder dansLaFenetre(Finder f) => find.descendant(of: find.byType(AlertDialog), matching: f);

  Future<void> ouvrirLaFenetre(WidgetTester tester) async {
    await tester.tap(bouton('Générer'));
    await attendreQue(tester, () => find.byType(AlertDialog).evaluate().isNotEmpty);
    await tester.pumpAndSettle();
  }

  Future<void> confirmer(WidgetTester tester) async {
    await tester.tap(dansLaFenetre(bouton('Générer')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('US-87 CA-1 : la fenêtre « Générer » des mots propose « Maintenant » ou « En différé », moitié prix', (
    tester,
  ) async {
    await ouvrir(tester);
    await ouvrirLaFenetre(tester);
    expect(dansLaFenetre(find.text('Maintenant')), findsOneWidget);
    expect(dansLaFenetre(find.text('En différé')), findsOneWidget);
    await tester.tap(dansLaFenetre(find.text('En différé')));
    await tester.pumpAndSettle();
    expect(dansLaFenetre(find.textContaining('moitié prix')), findsOneWidget);
    expect(dansLaFenetre(find.textContaining('1 mot')), findsOneWidget, reason: 'le compte reste dit');
  });

  testWidgets('US-87 CA-1 : « En différé » envoie le lot, et le choix est retenu, le même que pour les ressources', (
    tester,
  ) async {
    await ouvrir(tester);
    await ouvrirLaFenetre(tester);
    await tester.tap(dansLaFenetre(find.text('En différé')));
    await tester.pumpAndSettle();
    await confirmer(tester);
    await attendreQue(tester, () => lots.envois.isNotEmpty);
    expect(service.appels, isEmpty);
    expect(lots.envois.single.demandes, hasLength(2), reason: 'le mot et le sujet');
    await tester.runAsync(() async {
      expect(await DepotParametres(base).generationDifferee(), isTrue);
    });
  });

  testWidgets('US-87 CA-1 : le dernier choix « En différé » est proposé d’emblée', (tester) async {
    await tester.runAsync(() => DepotParametres(base).reglerGenerationDifferee(differee: true));
    await ouvrir(tester);
    await ouvrirLaFenetre(tester);
    expect(dansLaFenetre(find.textContaining('moitié prix')), findsOneWidget);
    await confirmer(tester);
    await attendreQue(tester, () => lots.envois.isNotEmpty);
  });

  testWidgets('US-87 CA-5 : la fiche montre l’attente avec « Arrêter », sans « Ajouter » ni « Générer »', (
    tester,
  ) async {
    await tester.runAsync(() => DepotParametres(base).reglerGenerationDifferee(differee: true));
    await ouvrir(tester);
    await ouvrirLaFenetre(tester);
    await confirmer(tester);
    await attendreQue(tester, () => find.textContaining('Génération en différé').evaluate().isNotEmpty);
    expect(bouton('Générer'), findsNothing);
    expect(bouton('Ajouter'), findsNothing);
    await tester.tap(bouton('Arrêter'));
    await attendreQue(tester, () => lots.annulations.isNotEmpty);
    await tester.pumpAndSettle();
    expect(find.textContaining('Génération en différé'), findsNothing);
    expect(bouton('Générer'), findsOneWidget, reason: 'les mots attendent toujours leurs cartes');
  });
}
