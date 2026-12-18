// US-84 : générer en différé depuis la fiche du module : le choix dans la fenêtre « Générer », l'attente sur la fiche,
// « Annuler ». Le service par lot et la tâche de fond sont des doublures.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/donnees/lecture_ressources.dart';
import 'package:strata/ecrans/fiche_module.dart';
import 'package:strata/ecrans/modules_du_cours.dart';
import 'package:strata/ecrans/selecteur_fichier.dart';
import 'package:strata/regles/generateur.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';
import '../aides/service_ia.dart';
import '../aides/service_lot.dart';
import 'assistant_test.dart' show notebook;

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotModules modules;
  late Cours cours;
  late Module module;
  late ServiceIaFactice service;
  late ServiceLotFactice lots;
  late TacheDeFondFactice fond;
  late Generateur generateur;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    modules = DepotModules(base);
    cours = await DepotCours(base).creer(nom: 'Python');
    module = await modules.creer(coursId: cours.id, nom: 'Preprocessing');
    await DepotRessources(base).ajouter(
      module.id,
      const RessourceLue(
        codeType: 'pdf',
        nomFichier: 'cours.pdf',
        contenu: 'Le cours',
        sections: [SectionLue(rang: 1, niveau: 1, titre: 'Split', contenu: 'On sépare les données.')],
      ),
    );
    service = ServiceIaFactice();
    lots = ServiceLotFactice();
    fond = TacheDeFondFactice();
    final depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    generateur = Generateur(base: base, service: service, depotCle: depotCle, lots: lots, fond: fond);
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

  Future<void> generer(WidgetTester tester, {String? choix}) async {
    await tester.tap(bouton('Générer'));
    await tester.pumpAndSettle();
    if (choix != null) {
      await tester.tap(dansLaFenetre(find.text(choix)));
      await tester.pumpAndSettle();
    }
    await tester.tap(dansLaFenetre(bouton('Générer')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('US-84 CA-1 : la fenêtre « Générer » propose « Maintenant » ou « En différé », moitié prix', (
    tester,
  ) async {
    await ouvrir(tester);
    await tester.tap(bouton('Générer'));
    await tester.pumpAndSettle();
    expect(dansLaFenetre(find.text('Maintenant')), findsOneWidget);
    expect(dansLaFenetre(find.text('En différé')), findsOneWidget);
    expect(dansLaFenetre(find.textContaining('une à deux minutes')), findsOneWidget);
    await tester.tap(dansLaFenetre(find.text('En différé')));
    await tester.pumpAndSettle();
    expect(dansLaFenetre(find.textContaining('moitié prix')), findsOneWidget);
    expect(dansLaFenetre(find.textContaining('moins d’une heure')), findsOneWidget);
  });

  testWidgets('US-84 CA-1 : « En différé » envoie le lot, et le choix est retenu pour la fois suivante', (
    tester,
  ) async {
    await ouvrir(tester);
    await generer(tester, choix: 'En différé');
    await attendreQue(tester, () => lots.envois.isNotEmpty);
    expect(service.appels, isEmpty);
    await tester.runAsync(() async {
      expect(await DepotParametres(base).generationDifferee(), isTrue);
    });
  });

  testWidgets('US-84 CA-4 : la fiche dit l’heure d’envoi ; « Arrêter », plein, arrête la demande', (tester) async {
    await ouvrir(tester);
    await generer(tester, choix: 'En différé');
    await attendreQue(tester, () => find.textContaining('Génération en différé').evaluate().isNotEmpty);
    final maintenant = TimeOfDay.now();
    expect(find.textContaining('envoyée à ${maintenant.hour} h'), findsOneWidget);
    expect(bouton('Générer'), findsNothing, reason: 'les ressources sont bloquées pendant l’attente');
    expect(tester.widget(bouton('Arrêter')), isA<FilledButton>(), reason: 'seul, plein (retours du 18/12)');
    await tester.tap(bouton('Arrêter'));
    await attendreQue(tester, () => lots.annulations.isNotEmpty);
    await tester.pumpAndSettle();
    expect(find.textContaining('Génération en différé'), findsNothing);
    expect(bouton('Générer'), findsOneWidget);
  });

  testWidgets('US-84 CA-1 : « Maintenant », choisi après « En différé », redevient le choix retenu', (tester) async {
    await tester.runAsync(() => DepotParametres(base).reglerGenerationDifferee(differee: true));
    await ouvrir(tester);
    await generer(tester, choix: 'Maintenant');
    await attendreQue(tester, () => service.enAttente);
    expect(lots.envois, isEmpty);
    await tester.runAsync(() async {
      expect(await DepotParametres(base).generationDifferee(), isFalse);
    });
    generateur.arreter(module.id);
    await tester.pumpAndSettle();
  });

  testWidgets('US-84 CA-1 : l’étape 3 de l’assistant propose aussi « En différé » ; le lot envoyé, il se ferme sur '
      'la fiche, qui montre l’attente', (tester) async {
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
          choisir: () async => FichierChoisi('03-Preprocessing.ipynb', notebook()),
          lire: (type, nom, octets) async => lireRessource(codeType: type, nomFichier: nom, octets: octets),
        ),
      ),
    );
    await attendreBase(tester);
    await tester.tap(find.byTooltip('Ajouter un module'));
    await attendreBase(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Nom du module'), 'Régression');
    await tester.pump();
    await tester.tap(bouton('Suivant'));
    await attendreBase(tester);
    await tester.tap(bouton('Ajouter'));
    await attendreBase(tester);
    await tester.tap(find.text('Un fichier')); // « Ajouter » propose un fichier ou des photos (US-82 CA-1)
    await attendreBase(tester);
    await tester.tap(bouton('Suivant'));
    await attendreBase(tester);
    expect(find.text('Étape 3 sur 4'), findsOneWidget);
    expect(find.textContaining('une à deux minutes'), findsOneWidget);
    await tester.tap(find.text('En différé'));
    await tester.pumpAndSettle();
    expect(find.textContaining('moitié prix'), findsOneWidget);
    await tester.tap(bouton('Générer'));
    await attendreQue(tester, () => find.textContaining('Génération en différé').evaluate().isNotEmpty);
    await tester.pumpAndSettle();
    expect(lots.envois, hasLength(1));
    expect(service.appels, isEmpty);
    expect(find.text('Étape 3 sur 4'), findsNothing, reason: 'l’assistant a passé la main à la fiche');
    expect(bouton('Arrêter'), findsOneWidget);
  });
}
