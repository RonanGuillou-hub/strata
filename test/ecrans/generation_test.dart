// US-05 : générer les cartes depuis la fiche du module (maquette de l'écran Module, états A3, A7, A8, A9 ;
// maquette de la ligne de module, « Génération en cours »). Le service d'IA est une doublure.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/donnees/lecture_ressources.dart';
import 'package:strata/donnees/service_ia.dart';
import 'package:strata/ecrans/fiche_module.dart';
import 'package:strata/ecrans/modules_du_cours.dart';
import 'package:strata/regles/generateur.dart';
import 'package:strata/theme/couleurs_strata.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';
import '../aides/service_ia.dart';

String reponse(int bonnes, {int ecartees = 0}) => jsonEncode({
  'cartes': [
    for (var i = 1; i <= bonnes + ecartees; i++)
      {
        'section': i <= bonnes ? 1 : 99,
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
  late Module module;
  late Cours cours;
  late ServiceIaFactice service;
  late Generateur generateur;
  late int parametres;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    modules = DepotModules(base);
    cours = await DepotCours(base).creer(nom: 'Python');
    module = await modules.creer(coursId: cours.id, nom: 'Preprocessing');
    service = ServiceIaFactice();
    final depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    generateur = Generateur(base: base, service: service, depotCle: depotCle);
    parametres = 0;
  });
  tearDown(() => base.close());

  Future<void> ressource() => DepotRessources(base).ajouter(
    module.id,
    const RessourceLue(
      codeType: 'pdf',
      nomFichier: 'cours.pdf',
      contenu: 'Le cours',
      sections: [
        SectionLue(rang: 1, niveau: 1, titre: 'Split', contenu: 'On sépare les données.'),
        SectionLue(rang: 2, niveau: 1, titre: 'Encodage', contenu: 'On encode les catégories.'),
      ],
    ),
  );

  Widget fiche() => EcranFicheModule(
    module: module,
    depotModules: modules,
    depotRessources: DepotRessources(base),
    generateur: generateur,
    parametres: () async => parametres++,
  );

  Future<GlobalKey<NavigatorState>> ouvrir(WidgetTester tester) async {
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
    navigateur.currentState!.push(MaterialPageRoute<void>(builder: (_) => fiche()));
    await attendreBase(tester);
    return navigateur;
  }

  Future<void> lancer(WidgetTester tester) async {
    await tester.tap(bouton('Générer'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: bouton('Générer')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300)); // fermeture de la fenêtre (le rouet empêche pumpAndSettle)
    await attendreQue(tester, () => service.enAttente);
  }

  testWidgets('US-05 CA-5 : un module sans ressource ne peut pas être généré', (tester) async {
    await ouvrir(tester);
    expect(bouton('Générer'), findsNothing);
  });

  testWidgets(
    'US-05 CA-9 : « Générer » prévient que les ressources ne pourront plus changer ; « Annuler » ne fait rien',
    (tester) async {
      await ressource();
      await ouvrir(tester);
      expect(bouton('Générer'), findsOneWidget, reason: 'la barre porte l’action du moment (A3)');

      await tester.tap(bouton('Générer'));
      await tester.pumpAndSettle();
      final fenetre = find.byType(AlertDialog);
      expect(find.descendant(of: fenetre, matching: find.text('Générer les cartes ?')), findsOneWidget);
      expect(
        find.descendant(
          of: fenetre,
          matching: find.text('Après la génération, les ressources de ce module ne pourront plus changer.'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: fenetre,
          matching: find.text('1 ressource, 2 sections · 30 cartes au plus · une à deux minutes.'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.descendant(of: fenetre, matching: bouton('Annuler')));
      await tester.pumpAndSettle();
      expect(fenetre, findsNothing);
      expect(service.appels, isEmpty);
    },
  );

  testWidgets('US-05 CA-1 : pendant la génération, l’étape en cours, le compteur de cartes et « Arrêter »', (
    tester,
  ) async {
    await ressource();
    await ouvrir(tester);
    final semantique = tester.ensureSemantics();
    await lancer(tester);

    expect(find.text('Intelligence artificielle'), findsOneWidget);
    expect(find.text('Préparation des 2 sections'), findsOneWidget);
    expect(find.text('Rédaction des cartes…'), findsOneWidget);
    expect(find.byKey(const ValueKey('temps-ecoule')), findsOneWidget, reason: 'US-56 CA-10');
    expect(find.text('Contrôles automatiques'), findsOneWidget);
    expect(bouton('Arrêter'), findsOneWidget);
    expect(bouton('Ajouter'), findsNothing, reason: 'les ressources ne changent plus pendant la génération');
    expect(find.byType(TextField), findsNothing, reason: 'le nom s’affiche en simple texte');
    // Remarque de l'essai du 27/11 : la ligne « Cartes » ne dit pas « Aucune » pendant que le compteur avance.
    expect(find.text('Génération en cours'), findsOneWidget);
    expect(find.text('Aucune'), findsNothing);

    service.recevoir('{"cartes": [{"question": "Q1"}, {"question": "Q2"');
    await tester.pump();
    expect(find.text('Rédaction des cartes… 2'), findsOneWidget);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantique.dispose();

    service.repondre(reponse(1));
    await attendreQue(tester, () => find.byType(SnackBar).evaluate().isNotEmpty);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'US-05 CA-2 : une génération réussie annonce les cartes, passe le module à « généré » et propose « Vérifier »',
    (tester) async {
      await ressource();
      await ouvrir(tester);
      await lancer(tester);
      service.repondre(reponse(3, ecartees: 1));
      await attendreQue(tester, () => find.text('3 cartes générées, 1 écartée').evaluate().isNotEmpty);
      await attendreBase(tester);

      expect(find.text('3 à vérifier'), findsOneWidget, reason: 'pastille, à côté de « Cartes »');
      await deplier(tester, 'Informations');
      expect(find.text('Généré'), findsOneWidget, reason: 'l’étiquette ; pas de résumé déplié (US-63)');
      expect(find.text('Généré le'), findsOneWidget);
      expect(find.textContaining('On ne peut plus les changer'), findsOneWidget);
      expect(bouton('Vérifier'), findsOneWidget);
      expect(bouton('Générer'), findsNothing);
      expect(bouton('Ajouter'), findsNothing);
      expect(find.text('Réglages du module'), findsOneWidget, reason: 'US-80 CA-4 : un module généré se renomme');
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('US-05 CA-10 : « Arrêter » interrompt la génération et le module reste prêt à relancer', (tester) async {
    await ressource();
    await ouvrir(tester);
    await lancer(tester);
    await tester.tap(bouton('Arrêter'));
    await attendreQue(tester, () => find.text('Génération arrêtée').evaluate().isNotEmpty);
    await attendreBase(tester);
    expect(find.text('Intelligence artificielle'), findsNothing);
    expect(bouton('Générer'), findsOneWidget);
    expect(find.text('En préparation'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'US-05 CA-6 : une erreur s’affiche dans la fiche, renvoie vers les Paramètres pour la clé, et se relance',
    (tester) async {
      await ressource();
      await ouvrir(tester);
      await lancer(tester);
      service.echouer(const CleRefuseeParLeService());
      await attendreQue(tester, () => find.text(const CleRefuseeParLeService().message).evaluate().isNotEmpty);
      expect(find.text('En préparation'), findsOneWidget);
      expect(bouton('Générer'), findsOneWidget, reason: 'on peut relancer');

      await tester.tap(bouton('Paramètres'));
      await tester.pump();
      expect(parametres, 1);

      await tester.tap(find.byTooltip('Fermer le message'));
      await tester.pump();
      expect(find.text(const CleRefuseeParLeService().message), findsNothing);
    },
  );

  testWidgets('US-05 CA-11 : quitter la fiche ne coupe pas la génération ; la liste montre « Génération en cours »', (
    tester,
  ) async {
    await ressource();
    final navigateur = await ouvrir(tester);
    await lancer(tester);

    navigateur.currentState!.pop();
    // Le rouet de la ligne tourne sans fin : on attend l'élément plutôt que la fin des animations.
    await attendreQue(tester, () => find.bySemanticsLabel(RegExp('Génération en cours')).evaluate().isNotEmpty);
    await tester.pump(const Duration(milliseconds: 400));
    final bande = tester.widget<Container>(find.byKey(const ValueKey('bande')));
    expect(bande.color, CouleursStrata.ambre);
    expect(service.enAttente, isTrue, reason: 'la génération continue');

    // On revient sur la fiche : l'étape en cours est là.
    navigateur.currentState!.push(MaterialPageRoute<void>(builder: (_) => fiche()));
    await attendreQue(tester, () => find.text('Intelligence artificielle').evaluate().isNotEmpty);
    await tester.pump(const Duration(milliseconds: 400));

    service.repondre(reponse(2));
    await attendreQue(tester, () => find.text('2 cartes générées').evaluate().isNotEmpty);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('US-80 CA-5 : pendant la génération, la ligne n’a pas de poignée et la fiche ne renomme pas', (
    tester,
  ) async {
    await ressource();
    final navigateur = await ouvrir(tester);
    await lancer(tester);
    expect(find.text('Réglages du module'), findsNothing, reason: 'pas de champ du nom');

    navigateur.currentState!.pop();
    await attendreQue(tester, () => find.bySemanticsLabel(RegExp('Génération en cours')).evaluate().isNotEmpty);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byIcon(Icons.drag_indicator), findsNothing);

    service.repondre(reponse(2));
    await attendreQue(tester, () => find.text('2 cartes générées').evaluate().isNotEmpty);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.drag_indicator), findsOneWidget, reason: 'un module généré se déplace');
  });

  testWidgets('US-05 CA-6 : après une génération échouée, la ligne du module a une bande rouge', (tester) async {
    await ressource();
    final navigateur = await ouvrir(tester);
    await lancer(tester);
    service.echouer(const SansConnexion());
    await attendreQue(tester, () => find.text(const SansConnexion().message).evaluate().isNotEmpty);
    navigateur.currentState!.pop();
    await attendreBase(tester);
    expect(tester.widget<Container>(find.byKey(const ValueKey('bande'))).color, CouleursStrata.danger);
    expect(find.bySemanticsLabel(RegExp('Génération échouée : pas de connexion')), findsOneWidget);
    // Maquette de la ligne de module, cas 4 : la cause en rouge sous le nom, l'icône « error » en rouge à droite.
    final cause = tester.widget<Icon>(find.byKey(const ValueKey('cause')));
    expect((cause.icon, cause.color), (Icons.wifi_off, CouleursStrata.danger));
    final droite = tester.widget<Icon>(find.byKey(const ValueKey('droite')));
    expect((droite.icon, droite.color), (Icons.error_outline, CouleursStrata.danger));
  });
}
