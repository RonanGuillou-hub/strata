// US-48 : approfondir une carte avec le service d'IA pendant la révision. Le module d'essai a un QCM (avec
// éclaircissement), puis deux questions ouvertes. Heure fixe : 7 décembre 2026, 8 h. Doublure du service.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/donnees/service_ia.dart';
import 'package:strata/ecrans/seance.dart';
import 'package:strata/ecrans/seance_revue.dart';
import 'package:strata/ecrans/verification.dart';
import 'package:strata/regles/approfondisseur.dart';
import 'package:strata/regles/repetition_espacee.dart' show RepetitionEspacee;
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';
import '../aides/service_ia.dart';

final maintenant = DateTime(2026, 12, 7, 8);
const bonne = 'Avant toute transformation';
const mauvaise = 'Jamais';
const mention = 'Rédigé par l’IA, non vérifié';
const texteIa = 'Découper d’abord : sinon la moyenne du test fuit dans l’entraînement.';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotSeances depot;
  late Cours cours;
  late ServiceIaFactice service;
  late Approfondisseur approfondisseur;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotSeances(base, horloge: () => maintenant, fsrs: RepetitionEspacee(flou: false));
    cours = await DepotCours(base).creer(nom: 'Machine learning');
    await creerModuleValide(base, cours.id, 'Preprocessing');
    service = ServiceIaFactice();
    final depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    approfondisseur = Approfondisseur(base: base, service: service, depotCle: depotCle);
  });
  tearDown(() => base.close());

  Future<int> qcm() async => (await base.query('carte', orderBy: 'carte_id', limit: 1)).single['carte_id']! as int;

  Future<String?> enregistre(int id) async =>
      (await base.query('carte', where: 'carte_id = ?', whereArgs: [id])).single['approfondissement'] as String?;

  Future<void> taille(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  Future<void> lancer(WidgetTester tester) async {
    await taille(tester);
    final seance = await tester.runAsync(() async {
      await depot.commencer(cours.id, await depot.serieDuJour(cours.id));
      return depot.seanceDuJour(cours.id);
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranSeance(cours: cours, depot: depot, seance: seance!, approfondisseur: approfondisseur),
      ),
    );
    await attendreBase(tester);
  }

  /// Répond juste au QCM ([faux] : faux) : la correction et « En savoir plus » s'affichent.
  Future<void> repondre(WidgetTester tester, {bool faux = false}) async {
    await tester.tap(find.text(faux ? mauvaise : bonne));
    await attendreBase(tester);
  }

  Future<void> approfondir(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const ValueKey('approfondir')));
    await tester.tap(find.byKey(const ValueKey('approfondir')));
    await attendreQue(tester, () => service.enAttente, quoi: 'la demande au service');
    await tester.pump();
  }

  Future<void> recevoir(WidgetTester tester, String texte) async {
    service.repondre(jsonEncode({'approfondissement': texte}));
    await attendreBase(tester);
  }

  testWidgets('US-48 CA-1 : « Approfondir » (ampoule, contour) termine « En savoir plus », une fois la réponse vue', (
    tester,
  ) async {
    await lancer(tester);
    expect(find.byKey(const ValueKey('approfondir')), findsNothing, reason: 'réponse pas encore vue');
    await repondre(tester);
    final bouton = find.byKey(const ValueKey('approfondir'));
    expect(bouton, findsOneWidget);
    expect(find.descendant(of: bouton, matching: find.text('Approfondir')), findsOneWidget);
    expect(find.descendant(of: bouton, matching: find.byIcon(Icons.lightbulb_outline)), findsOneWidget);
    expect(tester.widget(bouton), isA<OutlinedButton>());
    final rubrique = tester.getTopLeft(find.text('EN SAVOIR PLUS')).dy;
    expect(tester.getTopLeft(bouton).dy, greaterThan(rubrique));
  });

  testWidgets('US-48 CA-2 : pendant l’attente, une roue tourne et la séance continue (« Suivante » reste permis)', (
    tester,
  ) async {
    await lancer(tester);
    await repondre(tester);
    await approfondir(tester);
    expect(find.byKey(const ValueKey('approfondir-attente')), findsOneWidget);
    expect(tester.widget<OutlinedButton>(find.byKey(const ValueKey('approfondir'))).onPressed, isNull);
    await tester.tap(bouton('Suivante'));
    await attendreBase(tester);
    expect(find.text('Question 2 ?'), findsOneWidget);
    await recevoir(tester, texteIa);
    expect(find.text(texteIa), findsNothing, reason: 'la carte a quitté l’écran');
    expect(await tester.runAsync(() async => enregistre(await qcm())), texteIa, reason: 'enregistré quand même');
  });

  testWidgets('US-48 CA-3 : l’approfondissement arrive sous l’éclaircissement, avec sa mention ; le bouton disparaît', (
    tester,
  ) async {
    await lancer(tester);
    await repondre(tester);
    await approfondir(tester);
    await recevoir(tester, texteIa);
    final bloc = find.byKey(const ValueKey('approfondissement'));
    expect(find.descendant(of: bloc, matching: find.text(mention)), findsOneWidget);
    expect(find.descendant(of: bloc, matching: find.text(texteIa)), findsOneWidget);
    expect(find.byKey(const ValueKey('approfondir')), findsNothing);
    final eclaircissement = find.textContaining('suppressions faites avec pandas');
    expect(tester.getTopLeft(bloc).dy, greaterThan(tester.getTopLeft(eclaircissement).dy));
    expect(service.appels, hasLength(1));
  });

  testWidgets('US-48 CA-3 : la fois suivante, il s’affiche sans nouvelle demande', (tester) async {
    await base.update('carte', {'approfondissement': texteIa}, where: 'carte_id = ?', whereArgs: [await qcm()]);
    await lancer(tester);
    await repondre(tester);
    expect(find.text(texteIa), findsOneWidget);
    expect(find.text(mention), findsOneWidget);
    expect(find.byKey(const ValueKey('approfondir')), findsNothing);
    expect(service.appels, isEmpty);
  });

  testWidgets('US-48 CA-5 : sans connexion, une notification rouge le dit ; rien n’est affiché, le bouton revient', (
    tester,
  ) async {
    await lancer(tester);
    await repondre(tester);
    await approfondir(tester);
    service.echouer(const SansConnexion());
    await attendreBase(tester);
    expect(find.text('Pas de connexion : l’approfondissement n’a pas été demandé.'), findsOneWidget);
    expect(find.byKey(const ValueKey('approfondissement')), findsNothing);
    expect(tester.widget<OutlinedButton>(find.byKey(const ValueKey('approfondir'))).onPressed, isNotNull);
    expect(bouton('Suivante'), findsOneWidget, reason: 'la séance continue');
  });

  testWidgets('US-48 CA-7 : le bouton se lit « Approfondir la carte avec l’IA » ; l’approfondissement s’annonce', (
    tester,
  ) async {
    final semantique = tester.ensureSemantics();
    await lancer(tester);
    await repondre(tester);
    expect(find.bySemanticsLabel('Approfondir la carte avec l’IA'), findsOneWidget);
    await approfondir(tester);
    await recevoir(tester, texteIa);
    final noeud = tester.getSemantics(find.byKey(const ValueKey('approfondissement')));
    expect(noeud.flagsCollection.isLiveRegion, isTrue);
    expect(noeud.label, contains(mention));
    semantique.dispose();
  });

  Future<String?> explication() async =>
      (await base.query('revision', orderBy: 'revision_id DESC', limit: 1)).single['explication'] as String?;

  Future<void> expliquer(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const ValueKey('expliquer')));
    await tester.tap(find.byKey(const ValueKey('expliquer')));
    await attendreQue(tester, () => service.enAttente, quoi: 'la demande au service');
    await tester.pump();
  }

  testWidgets('US-68 CA-1 : « Expliquer » remplace « Approfondir » après une réponse fausse', (tester) async {
    await lancer(tester);
    expect(find.byKey(const ValueKey('expliquer')), findsNothing, reason: 'réponse pas encore vue');
    await repondre(tester, faux: true);
    final b = find.byKey(const ValueKey('expliquer'));
    expect(find.descendant(of: b, matching: find.text('Expliquer')), findsOneWidget);
    expect(find.descendant(of: b, matching: find.byIcon(Icons.lightbulb_outline)), findsOneWidget);
    expect(find.byKey(const ValueKey('approfondir')), findsNothing);
  });

  testWidgets('US-68 CA-1 : une réponse juste garde « Approfondir »', (tester) async {
    await lancer(tester);
    await repondre(tester);
    expect(find.byKey(const ValueKey('expliquer')), findsNothing);
    expect(find.byKey(const ValueKey('approfondir')), findsOneWidget);
  });

  testWidgets('US-68 CA-2 : la carte et ma réponse partent, sans le cours ; la séance continue', (tester) async {
    await lancer(tester);
    await repondre(tester, faux: true);
    await expliquer(tester);
    final appel = service.appels.single;
    expect(appel.message, contains('Réponse fausse de l’apprenant : $mauvaise'));
    expect(appel.message, contains('Avant toute transformation'));
    expect(appel.message, isNot(contains('Before doing any preprocessing')));
    expect(appel.consigne, consigneExplication);
    expect(service.efforts.single, 'low');
    expect(find.byKey(const ValueKey('approfondir-attente')), findsOneWidget);
    await tester.tap(bouton('Suivante'));
    await attendreBase(tester);
    await recevoir(tester, 'Vous confondez.');
    expect(await tester.runAsync(explication), 'Vous confondez.');
  });

  testWidgets('US-68 CA-3 : l’explication remplace le bouton, gardée avec la révision et non la carte', (tester) async {
    await lancer(tester);
    await repondre(tester, faux: true);
    await expliquer(tester);
    await recevoir(tester, 'Vous confondez.');
    final bloc = find.byKey(const ValueKey('explication'));
    expect(
      find.descendant(of: bloc, matching: find.text('Votre erreur, expliquée par l’IA, non vérifié')),
      findsOneWidget,
    );
    expect(find.descendant(of: bloc, matching: find.text('Vous confondez.')), findsOneWidget);
    expect(find.byKey(const ValueKey('expliquer')), findsNothing);
    expect(await tester.runAsync(explication), 'Vous confondez.');
    expect(await tester.runAsync(() async => enregistre(await qcm())), isNull);
  });

  testWidgets('US-68 CA-4 : la séance revue montre l’explication de ce jour-là', (tester) async {
    await lancer(tester);
    await repondre(tester, faux: true);
    await expliquer(tester);
    await recevoir(tester, 'Vous confondez.');
    final revues = (await tester.runAsync(() => depot.cartesRevues(jour: maintenant, coursId: cours.id)))!;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranSeanceRevue(depot: depot, jour: maintenant, coursId: cours.id, nomCours: 'Machine learning'),
      ),
    );
    await attendreBase(tester);
    expect(revues.single.explication, 'Vous confondez.');
    await tester.tap(find.byKey(const ValueKey('ligne-revue-1')));
    await tester.pumpAndSettle();
    expect(find.text('Vous confondez.'), findsOneWidget);
    expect(find.byKey(const ValueKey('expliquer')), findsNothing);
  });

  testWidgets('US-68 CA-6 : sans connexion, la notification le dit ; rien n’est enregistré, le bouton reste', (
    tester,
  ) async {
    await lancer(tester);
    await repondre(tester, faux: true);
    await expliquer(tester);
    service.echouer(const SansConnexion());
    await attendreBase(tester);
    expect(find.text('Pas de connexion : l’explication n’a pas été demandée.'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(find.byKey(const ValueKey('expliquer'))).onPressed, isNotNull);
    expect(await tester.runAsync(explication), isNull);
  });

  testWidgets('US-68 CA-7 : le lecteur d’écran lit le bouton, et annonce l’explication', (tester) async {
    final semantique = tester.ensureSemantics();
    await lancer(tester);
    await repondre(tester, faux: true);
    expect(find.bySemanticsLabel('Expliquer mon erreur avec l’IA'), findsOneWidget);
    await expliquer(tester);
    await recevoir(tester, 'Vous confondez.');
    expect(tester.getSemantics(find.byKey(const ValueKey('explication'))).flagsCollection.isLiveRegion, isTrue);
    semantique.dispose();
  });

  group('US-48 CA-4 et CA-6 : la carte en lecture', () {
    Future<void> carte(WidgetTester tester, CarteDeSeance carte, {VoidCallback? approfondir}) async {
      await taille(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: themeStrata(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: VueCarteSeance(carte: carte, choix: null, repondu: true, approfondir: approfondir),
            ),
          ),
        ),
      );
    }

    testWidgets('US-48 CA-4 : une carte écrite à la main, sans éclaircissement, garde la rubrique et le bouton', (
      tester,
    ) async {
      await carte(
        tester,
        const CarteDeSeance(id: 1, question: 'Que veut dire « thorough » ?', qcm: false, reponse: 'Minutieux'),
        approfondir: () {},
      );
      expect(find.text('EN SAVOIR PLUS'), findsOneWidget);
      expect(find.byKey(const ValueKey('approfondir')), findsOneWidget);
    });

    testWidgets('US-48 CA-4 : sans section d’origine, la mention dit « sans le texte du cours »', (tester) async {
      await carte(
        tester,
        const CarteDeSeance(
          id: 1,
          question: 'Que veut dire « thorough » ?',
          qcm: false,
          reponse: 'Minutieux',
          approfondissement: 'Qui va jusqu’au bout.',
        ),
      );
      expect(find.text('$mention · sans le texte du cours'), findsOneWidget);
      expect(find.byKey(const ValueKey('approfondir')), findsNothing, reason: 'en lecture : pas de bouton');
    });

    testWidgets('US-48 CA-6 : en lecture (séance revue), l’approfondissement s’affiche sans bouton', (tester) async {
      await carte(tester, const CarteDeSeance(id: 1, question: 'Q ?', qcm: false, reponse: 'R'));
      expect(find.text('EN SAVOIR PLUS'), findsNothing, reason: 'rien à montrer, pas de bouton');
    });

    testWidgets('US-48 CA-6 : la carte ouverte depuis la liste des cartes du module montre l’approfondissement', (
      tester,
    ) async {
      final id = await qcm();
      await base.update('carte', {'approfondissement': texteIa}, where: 'carte_id = ?', whereArgs: [id]);
      await taille(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: themeStrata(),
          home: EcranCarteChoisie(carteId: id, nomModule: 'Preprocessing', depot: DepotVerification(base)),
        ),
      );
      await attendreBase(tester);
      expect(find.text(mention), findsOneWidget);
      expect(find.text(texteIa), findsOneWidget);
    });
  });
}
