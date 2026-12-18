// US-51 : générer les cartes des mots depuis l'écran « Mots » et la fiche du module, puis vérifier les cartes de
// nouveaux mots d'un module validé. Le service d'IA est une doublure. Pas de maquette : écrans existants.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/ecrans/fiche_module.dart';
import 'package:strata/ecrans/modules_du_cours.dart';
import 'package:strata/ecrans/mots.dart';
import 'package:strata/ecrans/verification.dart';
import 'package:strata/regles/generateur.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';
import '../aides/service_ia.dart';

String reponse(Iterable<int> mots) => jsonEncode({
  'cartes': [
    for (final m in mots)
      {
        'mot': m,
        'type': 'reconnaissance',
        'palier': 'simple',
        'question': 'mot $m',
        'reponse': 'sens $m',
        'propositions': <String>[],
        'eclaircissement': 'Usage.',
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
    final depot = DepotCours(base);
    cours = await depot.reglerLangueApprise((await depot.creer(nom: 'Anglais')).id, 'en');
    service = ServiceIaFactice();
    final depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    generateur = Generateur(base: base, service: service, depotCle: depotCle);
  });
  tearDown(() => base.close());

  Future<void> ouvrirFiche(WidgetTester tester, int moduleId) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final navigateur = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigateur,
        theme: themeStrata(),
        home: EcranModulesDuCours(cours: cours, depotModules: modules, generateur: generateur),
      ),
    );
    await attendreBase(tester);
    final module = (await modules.lister(cours.id)).firstWhere((m) => m.id == moduleId);
    navigateur.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => EcranFicheModule(
          module: module,
          depotModules: modules,
          depotRessources: DepotRessources(base),
          generateur: generateur,
        ),
      ),
    );
    await attendreBase(tester);
  }

  Future<void> confirmer(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: bouton('Générer')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await attendreQue(tester, () => service.enAttente);
  }

  testWidgets('US-51 CA-1 : « Générer » de la fiche dit le nombre de mots et de cartes, puis lance la génération', (
    tester,
  ) async {
    final id = (await modules.creer(coursId: cours.id, nom: 'Semaine 1')).id;
    final bank = await DepotMots(base).ajouter(id, 'bank');
    final go = await DepotMots(base).ajouter(id, 'go');
    await ouvrirFiche(tester, id);
    await tester.tap(bouton('Générer'));
    await tester.pumpAndSettle();
    expect(find.text('2 mots · environ 6 cartes à vérifier · moins d’une minute.'), findsOneWidget);
    await confirmer(tester);
    expect(bouton('Arrêter'), findsOneWidget);
    service.repondre(reponse([bank.id, go.id]));
    await attendreBase(tester);
    expect(find.text('2 cartes générées'), findsWidgets);
    expect(bouton('Ajouter'), findsNothing, reason: 'les cartes attendent leur vérification');
    expect(bouton('Vérifier'), findsOneWidget, reason: 'premier lot : le module est généré');
  });

  testWidgets('US-51 CA-1 : « Générer » ramène la fiche en haut, où s’affiche l’avancement', (tester) async {
    final id = (await modules.creer(coursId: cours.id, nom: 'Semaine 1')).id;
    final bank = await DepotMots(base).ajouter(id, 'bank');
    await ouvrirFiche(tester, id);
    tester.view.physicalSize = const Size(1080, 1100);
    await tester.pumpAndSettle();
    await deplier(tester, 'Informations');
    final liste = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;
    await tester.drag(liste, const Offset(0, -600));
    await tester.pumpAndSettle();
    double position() => tester.state<ScrollableState>(liste).position.pixels;
    expect(position(), greaterThan(0), reason: 'la fiche a défilé');
    await tester.tap(bouton('Générer'));
    await confirmer(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(position(), 0);
    service.repondre(reponse([bank.id]));
    await attendreBase(tester);
  });

  testWidgets('US-51 CA-1 : « Générer » de l’écran « Mots » ferme l’écran et la fiche suit la génération', (
    tester,
  ) async {
    final id = (await modules.creer(coursId: cours.id, nom: 'Semaine 1')).id;
    await DepotMots(base).ajouter(id, 'bank');
    await ouvrirFiche(tester, id);
    await tester.tap(bouton('Ajouter'));
    await attendreBase(tester);
    expect(find.byType(EcranMots), findsOneWidget);
    await tester.tap(bouton('Générer'));
    await confirmer(tester);
    // Pas de `pumpAndSettle` : le rouet de la génération tourne, il attendrait dix minutes de temps simulé (T-19).
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(EcranMots), findsNothing);
    expect(bouton('Arrêter'), findsOneWidget);
    service.repondre(reponse([(await DepotMots(base).lister(id)).single.id]));
    await attendreBase(tester);
  });

  testWidgets('US-51 CA-1 : un module validé qui reçoit des mots montre sa génération, dans la liste et sur sa fiche', (
    tester,
  ) async {
    final id = await creerModuleValide(base, cours.id, 'Semaine 1');
    final bank = await DepotMots(base).ajouter(id, 'bank');
    await ouvrirFiche(tester, id);
    for (final b in ['Cartes', 'Ajouter', 'Générer']) {
      expect(bouton(b), findsOneWidget, reason: b);
    }
    await tester.tap(bouton('Générer'));
    await confirmer(tester);
    expect(find.text('Intelligence artificielle'), findsOneWidget);
    expect(find.text('Préparation des mots'), findsOneWidget);
    // « Cartes » à contour reste, « Arrêter » est plein, l'action du moment (retours du 18/12).
    expect(bouton('Cartes'), findsOneWidget);
    expect(tester.widget(bouton('Arrêter')), isA<FilledButton>());
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(EcranFicheModule), findsNothing);
    expect(
      find.descendant(of: find.byType(LigneModule), matching: find.byType(CircularProgressIndicator)),
      findsOneWidget,
    );
    service.repondre(reponse([bank.id]));
    await attendreQue(
      tester,
      () => find
          .descendant(of: find.byType(LigneModule), matching: find.byType(CircularProgressIndicator))
          .evaluate()
          .isEmpty,
    );
  });

  testWidgets('US-51 CA-4 : un module validé avec des cartes de nouveaux mots montre « Vérifier », sans « Valider »', (
    tester,
  ) async {
    final id = await creerModuleValide(base, cours.id, 'Semaine 1');
    final bank = await DepotMots(base).ajouter(id, 'bank');
    final fin = generateur.lancerMots(id);
    await attendreQue(tester, () => service.enAttente);
    service.repondre(reponse([bank.id]));
    await tester.runAsync(() => fin);
    await ouvrirFiche(tester, id);
    expect(bouton('Vérifier'), findsOneWidget);
    await tester.tap(bouton('Vérifier'));
    await attendreBase(tester);
    expect(find.byType(EcranVerification), findsOneWidget);
    expect(find.bySemanticsLabel('Carte 1 sur 1'), findsOneWidget, reason: 'seulement les cartes du nouveau mot');
    await tester.tap(bouton('Accepter'));
    await attendreBase(tester);
    expect(find.text('Les cartes acceptées entrent en révision dès maintenant.'), findsOneWidget);
    expect(bouton('Valider'), findsNothing);
    await tester.tap(bouton('Terminer'));
    await attendreBase(tester);
    expect(find.byType(EcranVerification), findsNothing);
    expect(bouton('Vérifier'), findsNothing);
  });
}
