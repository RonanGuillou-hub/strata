// US-12 : répondre à un QCM dans l'écran de séance (maquette de la séance, validée le 29/11/2026). Le module
// d'essai a un QCM (palier intermédiaire), puis deux questions ouvertes. Heure fixe : 29 novembre 2026, 8 h.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/signalement.dart';
import 'package:strata/ecrans/composants_carte.dart';
import 'package:strata/ecrans/feu_artifice.dart';
import 'package:strata/ecrans/seance.dart';
import 'package:strata/ecrans/signalement.dart';
import 'package:strata/regles/repetition_espacee.dart' show RepetitionEspacee;
import 'package:strata/theme/couleurs_strata.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';

final maintenant = DateTime(2026, 11, 29, 8);
const bonne = 'Avant toute transformation';
const mauvaise = 'Jamais';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotSeances depot;
  late Cours cours;
  // L'heure du dépôt : fixe, sauf quand un test la fait avancer (US-72 CA-3).
  late DateTime heure;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    heure = maintenant;
    depot = DepotSeances(base, horloge: () => heure, fsrs: RepetitionEspacee(flou: false));
    cours = await DepotCours(base).creer(nom: 'Machine learning');
    await creerModuleValide(base, cours.id, 'Preprocessing');
  });
  tearDown(() => base.close());

  Future<void> lancer(
    WidgetTester tester, {
    Random? hasard,
    Random? melange,
    Signalement? signalement,
    AjouterMot? ajouterMot,
  }) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final seance = await tester.runAsync(() async {
      if (await depot.seanceDuJour(cours.id) == null) {
        await depot.commencer(cours.id, await depot.serieDuJour(cours.id));
      }
      return depot.seanceDuJour(cours.id);
    });
    final navigateur = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigateur,
        theme: themeStrata(),
        builder: signalement == null
            ? null
            : (context, enfant) => PorteSignalement(signalement: signalement, child: enfant!),
        home: const Scaffold(body: Text('Accueil')),
      ),
    );
    navigateur.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => EcranSeance(
          cours: cours,
          depot: depot,
          seance: seance!,
          hasard: hasard,
          melange: melange,
          ajouterMot: ajouterMot,
        ),
      ),
    );
    await attendreBase(tester);
  }

  Future<void> choisir(WidgetTester tester, String proposition) async {
    await tester.tap(find.text(proposition));
    await attendreBase(tester);
  }

  /// Passe le QCM (réponse fausse) pour arriver à la première question ouverte.
  Future<void> versOuverte(WidgetTester tester) async {
    await lancer(tester);
    await choisir(tester, mauvaise);
    await tester.tap(bouton('Suivante'));
    await attendreBase(tester);
  }

  Future<void> reveler(WidgetTester tester) async {
    await tester.tap(bouton('Révéler'));
    await tester.pumpAndSettle();
  }

  Future<void> noter(WidgetTester tester, String niveau) async {
    await tester.tap(find.text(niveau));
    await attendreBase(tester);
  }

  Finder proposition(String texte) => find.ancestor(of: find.text(texte), matching: find.byType(PropositionQcm));

  testWidgets('US-12 CA-1 : tant que rien n’est choisi, la bonne réponse reste cachée', (tester) async {
    await lancer(tester);
    expect(find.text('Bonne réponse'), findsNothing);
    expect(find.byKey(const ValueKey('juste')), findsNothing);
    expect(find.text('Touchez une proposition.'), findsOneWidget);
    expect(bouton('Suivante'), findsNothing);
    expect(find.text('EN SAVOIR PLUS'), findsNothing, reason: 'US-23 CA-3');
    expect(find.text('Section d’origine'), findsNothing, reason: 'US-14 CA-2');
  });

  group('US-20 : changements d’état annoncés pendant la séance', () {
    // Le QCM de Preprocessing est retenu (2 sur 4 : 50 %) : la série ne garde que les deux questions ouvertes, et la
    // première carte notée débloque Linear regressions.
    setUp(() async {
      await creerModuleValide(base, cours.id, 'Linear regressions');
      final qcm = (await base.query('carte', orderBy: 'carte_id', limit: 1)).single['carte_id'];
      await base.update(
        'carte',
        {
          'etat_memorisation': 'revision',
          'date_revision': maintenant.subtract(const Duration(days: 1)).toUtc().toIso8601String(),
          'date_echeance': maintenant.add(const Duration(days: 30)).toUtc().toIso8601String(),
          'stabilite': 30.0,
          'difficulte': 5.0,
        },
        where: 'carte_id = ?',
        whereArgs: [qcm],
      );
    });

    testWidgets(
      'US-20 CA-1 : le déblocage passe sur une deuxième ligne de la notification du verdict, 6 secondes (CA-3)',
      (tester) async {
        await lancer(tester);
        await reveler(tester);
        await noter(tester, 'Acquis');
        expect(find.byType(SnackBar), findsOneWidget, reason: 'un seul message à la fois');
        expect(find.text('Acquis : elle reviendra dans 3 jours.'), findsOneWidget);
        final complement = find.byKey(const ValueKey('complement-notification'));
        expect(find.descendant(of: complement, matching: find.text('Linear regressions débloqué')), findsOneWidget);
        expect(find.descendant(of: complement, matching: find.byIcon(Icons.lock_open)), findsOneWidget);
        expect(tester.widget<SnackBar>(find.byType(SnackBar)).duration, const Duration(seconds: 6));
      },
    );

    testWidgets('US-20 CA-4 : un déblocage fait éclater le feu d’artifice, qui ne capte aucun appui', (tester) async {
      await lancer(tester);
      expect(find.byKey(const ValueKey('feu-artifice')), findsNothing);
      await reveler(tester);
      await noter(tester, 'Acquis');
      final feu = find.byKey(const ValueKey('feu-artifice'));
      expect(feu, findsOneWidget);
      expect(find.ancestor(of: feu, matching: find.byType(IgnorePointer)), findsWidgets);
      expect(
        find.descendant(of: feu, matching: find.byIcon(Icons.celebration)),
        findsNothing,
        reason: 'il s’éteint',
      );
    });

    testWidgets('US-20 CA-7 : un médaillon sous le feu dit le module débloqué, sans capter d’appui', (tester) async {
      await lancer(tester);
      await reveler(tester);
      await noter(tester, 'Acquis');
      final medaillon = find.byType(MedaillonChangement);
      expect(medaillon, findsOneWidget);
      expect(tester.widget<MedaillonChangement>(medaillon).changements.single.phrase, 'Linear regressions débloqué');
      expect(find.ancestor(of: find.byType(Stack).last, matching: find.byType(IgnorePointer)), findsWidgets);
      expect(tester.widget<MedaillonChangement>(medaillon).haut, greaterThan(150 + 195), reason: 'sous le feu');
    });

    testWidgets('US-20 CA-7 : pas de médaillon si le téléphone demande de réduire les animations', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await lancer(tester);
      await reveler(tester);
      await noter(tester, 'Acquis');
      expect(find.byKey(const ValueKey('medaillon')), findsNothing);
    });

    testWidgets('US-20 CA-4 : pas de feu si le téléphone demande de réduire les animations', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await lancer(tester);
      await reveler(tester);
      await noter(tester, 'Acquis');
      expect(find.byKey(const ValueKey('feu-artifice')), findsNothing);
      expect(find.byIcon(Icons.celebration), findsNothing);
      expect(find.text('Linear regressions débloqué'), findsOneWidget);
    });

    testWidgets('US-20 CA-3 : sans changement, la notification garde une ligne et sa durée courte, sans feu', (
      tester,
    ) async {
      await lancer(tester);
      await reveler(tester);
      await noter(tester, 'Acquis'); // débloque
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      await reveler(tester);
      await noter(tester, 'Acquis'); // plus rien à débloquer
      expect(find.byKey(const ValueKey('complement-notification')), findsNothing);
      // 2,5 s depuis l'essai du 2/12 (« un peu trop longue ») ; 4 s auparavant.
      expect(tester.widget<SnackBar>(find.byType(SnackBar)).duration, const Duration(milliseconds: 2500));
    });
  });

  group('US-12 CA-10 : les propositions sont mélangées à chaque affichage', () {
    const stockees = ['Après l’imputation', 'Avant toute transformation', 'Après la standardisation', 'Jamais'];
    List<String> affichees(WidgetTester tester) => [
      for (final p in tester.widgetList<PropositionQcm>(find.byType(PropositionQcm))) p.texte,
    ];

    testWidgets('US-12 CA-10 : l’ordre affiché est celui du hasard, pas celui de l’IA', (tester) async {
      await lancer(tester, hasard: Random(7));
      expect(affichees(tester), [...stockees]..shuffle(Random(7)));
      expect(affichees(tester).toSet(), stockees.toSet());
    });

    test('US-12 CA-10 : la bonne réponse occupe chacune des quatre places, sans changer la carte', () {
      const carte = CarteDeSeance(id: 1, question: 'Q', qcm: true, reponse: 'B', propositions: ['B', 'A', 'C', 'D']);
      final hasard = Random(3);
      final places = <int>{};
      for (var i = 0; i < 40; i++) {
        final melangee = carte.melangee(hasard);
        expect(melangee.reponse, 'B');
        expect(melangee.propositions.toSet(), {'A', 'B', 'C', 'D'});
        places.add(melangee.propositions.indexOf('B'));
      }
      expect(places, {0, 1, 2, 3});
      expect(carte.propositions, ['B', 'A', 'C', 'D'], reason: 'la carte d’origine ne bouge pas');
    });

    test('US-12 CA-10 : une question ouverte reste telle quelle', () {
      const ouverte = CarteDeSeance(id: 2, question: 'Q', qcm: false, reponse: 'R');
      expect(identical(ouverte.melangee(Random(1)), ouverte), isTrue);
    });
  });

  testWidgets('US-12 CA-6 : la carte a la forme de la vérification : étiquettes, question, propositions à cocher', (
    tester,
  ) async {
    await lancer(tester);
    expect(find.text('QCM'), findsOneWidget);
    expect(find.text('Intermédiaire'), findsOneWidget, reason: 'US-23 CA-1 : le palier');
    expect(find.text('PROPOSITIONS'), findsOneWidget);
    expect(find.byType(PropositionQcm), findsNWidgets(4));
    for (final p in tester.widgetList<PropositionQcm>(find.byType(PropositionQcm))) {
      expect(
        tester.getSize(find.byWidget(p)).height,
        greaterThanOrEqualTo(48),
        reason: 'zone d’appui avec l’espacement',
      );
    }
    expect(find.text('À quel moment faut-il faire le train/test split ?'), findsOneWidget);
    expect(bouton('Pause'), findsOneWidget);
  });

  testWidgets('US-12 CA-9 : une ligne de contexte, au-dessus de la question, donne le module et la section', (
    tester,
  ) async {
    await lancer(tester);
    final contexte = find.byKey(const ValueKey('contexte'));
    expect(find.descendant(of: contexte, matching: find.text('Preprocessing · Train-test splitting')), findsOneWidget);
    expect(
      tester.getRect(contexte).bottom,
      lessThan(tester.getRect(find.text('À quel moment faut-il faire le train/test split ?')).top),
    );
    expect(find.byType(LigneContexte), findsOneWidget, reason: 'le même composant qu’à la vérification');
  });

  testWidgets('US-12 CA-2 : la bonne proposition, d’un seul appui : correction, notification verte, « bien »', (
    tester,
  ) async {
    await lancer(tester);
    await choisir(tester, bonne);
    expect(
      find.descendant(of: proposition(bonne), matching: find.text('Bonne réponse · votre réponse')),
      findsOneWidget,
    );
    expect(find.text('Juste : elle reviendra dans 3 jours.'), findsOneWidget);
    expect(tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor, CouleursStrata.vertVif);
    expect(bouton('Suivante'), findsOneWidget);
    expect(find.text('1 juste · 0 fausse'), findsOneWidget);
    final r = await tester.runAsync(() => base.query('revision'));
    expect(r!.single['resultat'], 'bien');
  });

  testWidgets('US-12 CA-3 : une mauvaise proposition montre la bonne et la mienne, en ambre, « à revoir »', (
    tester,
  ) async {
    await lancer(tester);
    await choisir(tester, mauvaise);
    expect(find.descendant(of: proposition(mauvaise), matching: find.text('Votre réponse')), findsOneWidget);
    expect(find.descendant(of: proposition(bonne), matching: find.text('Bonne réponse')), findsOneWidget);
    expect(tester.widget<PropositionQcm>(proposition(mauvaise)).etat, EtatProposition.fausse);
    expect(find.text('Fausse : elle reviendra à la prochaine séance.'), findsOneWidget);
    expect(tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor, CouleursStrata.ambre);
    final r = await tester.runAsync(() => base.query('revision'));
    expect([r!.single['resultat'], r.single['reponse_choisie']], ['a_revoir', mauvaise]);
  });

  testWidgets('US-12 CA-7 : la correction ne repose pas sur la couleur seule, et n’emploie pas de rouge', (
    tester,
  ) async {
    await lancer(tester);
    await choisir(tester, mauvaise);
    expect(find.byIcon(Icons.cancel), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsWidgets);
    final materiaux = tester.widgetList<Material>(
      find.descendant(of: find.byType(PropositionQcm), matching: find.byType(Material)),
    );
    expect(materiaux.map((m) => m.color), isNot(contains(CouleursStrata.danger)));
    expect(materiaux.map((m) => m.color), contains(CouleursStrata.etatAmbre));
  });

  testWidgets('US-12 CA-8 : la correction, l’éclaircissement et la section repliée tiennent sur un écran', (
    tester,
  ) async {
    await lancer(tester);
    await choisir(tester, bonne);
    expect(find.text('EN SAVOIR PLUS'), findsOneWidget, reason: 'US-23 CA-2');
    expect(find.text('Section d’origine'), findsOneWidget, reason: 'US-14 CA-1');
    final basSection = tester.getRect(find.text('Section d’origine')).bottom;
    expect(basSection, lessThan(tester.getRect(find.byKey(const ValueKey('barre-seance'))).top));
  });

  testWidgets('US-12 CA-4 : « Suivante » passe à la carte suivante ; à la fin de la série, retour à l’accueil', (
    tester,
  ) async {
    await lancer(tester);
    expect(find.bySemanticsLabel('Carte 1 sur 3'), findsOneWidget);
    await choisir(tester, mauvaise);
    await tester.tap(bouton('Suivante'));
    await attendreBase(tester);
    expect(find.bySemanticsLabel('Carte 2 sur 3'), findsOneWidget);
    expect(find.text('Question ouverte'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await reveler(tester);
      await noter(tester, 'Acquis');
    }
    expect(find.byType(EcranSeance), findsNothing);
    expect(find.text('Accueil'), findsOneWidget);
    final r = await tester.runAsync(() => base.query('revision'));
    expect(r, hasLength(3), reason: 'la carte ratée n’est pas revenue dans la séance');
  });

  testWidgets('US-15 CA-11 : sur la dernière carte, le bouton dit « Terminer » et ramène à l’accueil', (tester) async {
    // Une série d'un seul QCM : les deux questions ouvertes sont rejetées, donc hors des séances.
    await base.rawUpdate(
      "UPDATE carte SET decision = 'rejetee', motif_rejet_id = (SELECT MIN(motif_rejet_id) FROM motif_rejet) "
      "WHERE type_carte_id != (SELECT type_carte_id FROM type_carte WHERE code = 'qcm')",
    );
    await lancer(tester);
    expect(find.bySemanticsLabel('Carte 1 sur 1'), findsOneWidget);
    await choisir(tester, bonne);
    expect(bouton('Suivante'), findsNothing);
    expect(bouton('Terminer'), findsOneWidget);
    expect(find.descendant(of: bouton('Terminer'), matching: find.byIcon(Icons.check)), findsOneWidget);
    await tester.tap(bouton('Terminer'));
    await attendreBase(tester);
    expect(find.byType(EcranSeance), findsNothing);
    expect(find.text('Accueil'), findsOneWidget);
  });

  Finder dansFeuille(Finder f) => find.descendant(of: find.byType(BottomSheet), matching: f);

  testWidgets('US-15 CA-3 : « Pause » ouvre la feuille ; « Continuer » la ferme, « Pause » ramène à l’accueil', (
    tester,
  ) async {
    await lancer(tester);
    await tester.tap(bouton('Pause'));
    await tester.pumpAndSettle();
    expect(find.text('Faire une pause ?'), findsOneWidget);
    expect(find.textContaining('déjà révisées sont enregistrées'), findsOneWidget);
    await tester.tap(dansFeuille(bouton('Continuer')));
    await tester.pumpAndSettle();
    expect(find.text('Faire une pause ?'), findsNothing);
    expect(find.byType(EcranSeance), findsOneWidget);
    await tester.tap(bouton('Pause'));
    await tester.pumpAndSettle();
    await tester.tap(dansFeuille(bouton('Pause')));
    await attendreBase(tester);
    expect(find.byType(EcranSeance), findsNothing);
    expect(find.text('Accueil'), findsOneWidget);
  });

  testWidgets('US-15 CA-3 : le retour d’Android ouvre aussi la feuille, même pendant le choix du niveau', (
    tester,
  ) async {
    await versOuverte(tester);
    await reveler(tester);
    expect(bouton('Pause'), findsNothing);
    final dynamic app = tester.state(find.byType(WidgetsApp));
    await app.didPopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Faire une pause ?'), findsOneWidget);
    expect(find.byType(EcranSeance), findsOneWidget);
  });

  testWidgets('US-15 CA-6 : « Reprendre » continue la même séance, à la première carte non notée', (tester) async {
    await lancer(tester);
    await choisir(tester, mauvaise);
    await tester.tap(bouton('Pause'));
    await tester.pumpAndSettle();
    await tester.tap(dansFeuille(bouton('Pause')));
    await attendreBase(tester);
    await lancer(tester);
    expect(find.bySemanticsLabel('Carte 2 sur 3'), findsOneWidget);
    expect(find.text('Question ouverte'), findsOneWidget);
    expect(find.byKey(const ValueKey('barre-fausses')), findsOneWidget);
    expect(find.byKey(const ValueKey('barre-justes')), findsNothing);
    expect(find.text('0 juste · 1 fausse'), findsOneWidget);
  });

  testWidgets('US-15 CA-4 : la dernière carte notée termine la séance', (tester) async {
    await lancer(tester);
    await choisir(tester, bonne);
    await tester.tap(bouton('Suivante'));
    await attendreBase(tester);
    await reveler(tester);
    await noter(tester, 'Acquis');
    expect(await tester.runAsync(() async => (await depot.seanceDuJour(cours.id))!.terminee), isFalse);
    await reveler(tester);
    await noter(tester, 'Évident');
    final fin = await tester.runAsync(() => depot.seanceDuJour(cours.id));
    expect(
      [fin!.terminee, fin.resultats],
      [
        true,
        [true, true, true],
      ],
    );
    expect(find.byType(EcranSeance), findsNothing);
  });

  testWidgets('US-14 CA-1 : après la correction, la section d’origine se déplie et se replie', (tester) async {
    await lancer(tester);
    await choisir(tester, bonne);
    // La notification du verdict recouvre un moment le bas de l'écran : on attend qu'elle parte.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Before doing any preprocessing…'), findsNothing);
    await tester.tap(find.text('Section d’origine'));
    await tester.pumpAndSettle();
    expect(find.text('Before doing any preprocessing…'), findsOneWidget);
    await tester.tap(find.text('Section d’origine'));
    await tester.pumpAndSettle();
    expect(find.text('Before doing any preprocessing…'), findsNothing);
  });

  testWidgets('US-15 CA-1 : la barre montre la répartition des réponses et le reste de la séance', (tester) async {
    await lancer(tester);
    double largeur(String bloc) {
      final f = find.byKey(ValueKey('barre-$bloc'));
      return f.evaluate().isEmpty ? 0 : tester.getSize(f).width;
    }

    final barre = tester.getSize(find.byKey(const ValueKey('barre-avancement'))).width;
    expect([largeur('justes'), largeur('fausses')], [0, 0]);
    expect(largeur('reste'), barre);
    await choisir(tester, bonne);
    expect(largeur('justes'), moreOrLessEquals(barre / 3, epsilon: 4));
    await tester.tap(bouton('Suivante'));
    await attendreBase(tester);
    await reveler(tester);
    await noter(tester, 'Non acquis');
    expect(largeur('justes'), moreOrLessEquals(barre / 3, epsilon: 4));
    expect(largeur('fausses'), moreOrLessEquals(barre / 3, epsilon: 4));
    expect(largeur('reste'), moreOrLessEquals(barre / 3, epsilon: 4));
    expect(find.byKey(const ValueKey('marqueur-moitie')), findsOneWidget);
  });

  group('US-14 et US-23 : section d’origine et éclaircissement', () {
    Future<void> allonger(WidgetTester tester, {String? section, String? eclaircissement}) async {
      await tester.runAsync(() async {
        const question = 'À quel moment faut-il faire le train/test split ?';
        if (section != null) {
          await base.rawUpdate(
            'UPDATE section SET contenu = ? WHERE section_id = (SELECT section_id FROM carte WHERE question = ?)',
            [section, question],
          );
        }
        if (eclaircissement != null) {
          await base.rawUpdate('UPDATE carte SET eclaircissement = ? WHERE question = ?', [eclaircissement, question]);
        }
      });
    }

    final long = List.filled(40, 'Une ligne du cours, assez longue pour occuper la largeur de l’écran.').join('\n');

    testWidgets('US-14 CA-1 : déplier la section l’amène en haut de l’écran ; les boutons restent en bas', (
      tester,
    ) async {
      await allonger(tester, section: long);
      await lancer(tester);
      await choisir(tester, bonne);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      final section = find.text('Section d’origine');
      expect(tester.getRect(section).top, greaterThan(400), reason: 'repliée, sous la carte');
      await tester.tap(section);
      await tester.pumpAndSettle();
      expect(tester.getRect(section).top, lessThan(260), reason: 'juste sous le bandeau');
      expect(tester.getRect(find.byKey(const ValueKey('barre-seance'))).bottom, moreOrLessEquals(891, epsilon: 1));
      expect(bouton('Pause'), findsOneWidget);
      expect(bouton('Suivante'), findsOneWidget);
    });

    testWidgets('US-14 CA-3 : la section repliée, on retrouve la carte', (tester) async {
      await allonger(tester, section: long);
      await lancer(tester);
      await choisir(tester, bonne);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Section d’origine'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Section d’origine'));
      await tester.pumpAndSettle();
      final question = tester.getRect(find.text('À quel moment faut-il faire le train/test split ?'));
      expect(question.top, greaterThan(0));
      expect(question.bottom, lessThan(tester.getRect(find.byKey(const ValueKey('barre-seance'))).top));
    });

    testWidgets('US-14 CA-1 : la section suit aussi la réponse révélée d’une question ouverte', (tester) async {
      await versOuverte(tester);
      expect(find.text('Section d’origine'), findsNothing, reason: 'US-14 CA-2');
      await reveler(tester);
      expect(find.text('Model training'), findsWidgets);
      await tester.tap(find.text('Section d’origine'));
      await tester.pumpAndSettle();
      expect(find.text('model.fit(X_train, Y_train)'), findsOneWidget);
    });

    testWidgets('US-23 CA-2 : le code de l’éclaircissement est en police à espacement fixe, sans défilement latéral', (
      tester,
    ) async {
      await versOuverte(tester);
      await reveler(tester);
      await noter(tester, 'Acquis');
      await reveler(tester);
      final code = find.text('train_test_split(X, Y, random_state=0)');
      expect(code, findsOneWidget);
      expect(tester.widget<Text>(code).style?.fontFamily, 'monospace');
      final lateral = find.ancestor(
        of: code,
        matching: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.right),
      );
      expect(lateral, findsNothing);
    });

    testWidgets('US-23 CA-4 : un éclaircissement long fait défiler la carte ; les boutons restent fixés en bas', (
      tester,
    ) async {
      await allonger(tester, eclaircissement: long);
      await lancer(tester);
      await choisir(tester, bonne);
      final defilement = tester.state<ScrollableState>(
        find.descendant(of: find.byType(SingleChildScrollView), matching: find.byType(Scrollable)).first,
      );
      expect(defilement.position.maxScrollExtent, greaterThan(0));
      await tester.dragFrom(const Offset(200, 450), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(defilement.position.pixels, greaterThan(0));
      expect(tester.getRect(find.byKey(const ValueKey('barre-seance'))).bottom, moreOrLessEquals(891, epsilon: 1));
      expect(bouton('Suivante'), findsOneWidget);
    });
  });

  group('US-13 : question ouverte', () {
    testWidgets('US-13 CA-1 : tant qu’on ne l’a pas révélée, la réponse est floutée à sa place', (tester) async {
      await versOuverte(tester);
      expect(find.descendant(of: find.byType(ImageFiltered), matching: find.text('Réponse 2')), findsOneWidget);
      expect(find.text('Touchez pour révéler'), findsOneWidget);
      expect(find.bySemanticsLabel('Réponse masquée, touchez pour révéler'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Réponse 2')), findsNothing, reason: 'le lecteur d’écran ne la lit pas');
      expect(bouton('Révéler'), findsOneWidget);
      expect(bouton('Pause'), findsOneWidget);
      expect(find.text('Vous la connaissiez ?'), findsNothing);
      expect(find.text('EN SAVOIR PLUS'), findsNothing, reason: 'US-23 CA-3');
      expect(find.text('Section d’origine'), findsNothing, reason: 'US-14 CA-2');
    });

    testWidgets('US-13 CA-1 : effets coupés sur le téléphone, un cache uni remplace le flou', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await versOuverte(tester);
      expect(find.byType(ImageFiltered), findsNothing);
      expect(find.byKey(const ValueKey('cache-reponse')), findsOneWidget);
      expect(find.bySemanticsLabel('Réponse masquée, touchez pour révéler'), findsOneWidget);
    });

    testWidgets('US-13 CA-6 : toucher le flou révèle la réponse', (tester) async {
      await versOuverte(tester);
      await tester.tap(find.text('Touchez pour révéler'));
      await tester.pumpAndSettle();
      expect(find.byType(ImageFiltered), findsNothing);
      expect(find.text('Réponse 2'), findsOneWidget);
      expect(find.text('Vous la connaissiez ?'), findsOneWidget);
    });

    testWidgets('US-13 CA-2 : quatre niveaux avec nom et définition, fixés en bas sous le pouce (CA-5)', (
      tester,
    ) async {
      await versOuverte(tester);
      await reveler(tester);
      expect(find.byType(ImageFiltered), findsNothing);
      expect(find.text('Vous la connaissiez ?'), findsOneWidget);
      const niveaux = {
        'Non acquis': 'Je ne savais pas, ou je me suis trompé.',
        'Hésitant': 'Retrouvée avec effort, ou en partie.',
        'Acquis': 'Je saurais l’expliquer sans regarder.',
        'Évident': 'Venue tout de suite, sans effort.',
      };
      final barre = tester.getRect(find.byKey(const ValueKey('barre-seance')));
      expect(barre.bottom, moreOrLessEquals(891, epsilon: 1), reason: 'fixée en bas');
      expect(barre.top, greaterThan(891 / 2), reason: 'dans la moitié basse, à portée de pouce');
      var etoiles = 1;
      for (final MapEntry(key: nom, value: definition) in niveaux.entries) {
        expect(find.text(definition), findsOneWidget);
        final niveau = find.ancestor(of: find.text(nom), matching: find.byKey(ValueKey('niveau-$etoiles')));
        expect(tester.getSize(niveau).height, greaterThanOrEqualTo(48));
        expect(find.bySemanticsLabel('$etoiles ${etoiles > 1 ? 'étoiles' : 'étoile'}, $nom : $definition'), findsOne);
        etoiles++;
      }
      expect(bouton('Pause'), findsNothing, reason: 'maquette, cas S5');
      expect(find.text('EN SAVOIR PLUS'), findsOneWidget, reason: 'US-23 CA-2');
      expect(find.text('Section d’origine'), findsOneWidget, reason: 'US-14 CA-1');
    });

    testWidgets('US-13 CA-3 : un niveau enregistre la note et passe à la suivante, notification verte (CA-7)', (
      tester,
    ) async {
      await versOuverte(tester);
      await reveler(tester);
      await noter(tester, 'Acquis');
      expect(find.bySemanticsLabel('Carte 3 sur 3'), findsOneWidget);
      expect(find.text('Acquis : elle reviendra dans 3 jours.'), findsOneWidget);
      expect(tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor, CouleursStrata.vertVif);
      expect(find.text('1 juste · 1 fausse'), findsOneWidget);
      expect(find.byType(ImageFiltered), findsOneWidget, reason: 'la carte suivante arrive floutée');
      final r = await tester.runAsync(() => base.query('revision', orderBy: 'revision_id'));
      expect([r!.last['resultat'], r.last['reponse_choisie']], ['bien', null]);
    });

    testWidgets('US-13 CA-7 : ★ donne la notification ambre et compte comme une fausse', (tester) async {
      await versOuverte(tester);
      await reveler(tester);
      await noter(tester, 'Non acquis');
      expect(find.text('Non acquis : elle reviendra à la prochaine séance.'), findsOneWidget);
      expect(tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor, CouleursStrata.ambre);
      expect(find.text('0 juste · 2 fausses'), findsOneWidget);
      final r = await tester.runAsync(() => base.query('revision', orderBy: 'revision_id'));
      expect(r!.last['resultat'], 'a_revoir');
    });
  });

  group('US-73 : les cartes de la séance sont mélangées', () {
    // Ce hasard-ci tire toujours 0 : la série [QCM, ouverte 1, ouverte 2] passe dans l'ordre [ouverte 1, ouverte 2, QCM],
    // et, à la reprise, [QCM, ouverte 2] passe dans l'ordre [ouverte 2, QCM].
    Future<List<String>> questions(WidgetTester tester) async {
      final cartes = await tester.runAsync(() => base.query('carte', orderBy: 'carte_id'));
      return [for (final c in cartes!) c['question']! as String];
    }

    testWidgets('US-73 CA-1 : la séance ne suit plus l’ordre de la série : le QCM passe ici en dernier', (
      tester,
    ) async {
      final q = await questions(tester);
      await lancer(tester, melange: _ToujoursZero());
      expect(find.bySemanticsLabel('Carte 1 sur 3'), findsOneWidget);
      expect(find.text(q[1]), findsOneWidget);
      expect(find.text('Question ouverte'), findsOneWidget);
    });

    testWidgets('US-73 CA-3 : à la reprise, les cartes restantes sont mélangées de nouveau, sans revoir la notée', (
      tester,
    ) async {
      final q = await questions(tester);
      await lancer(tester, melange: _ToujoursZero());
      await reveler(tester);
      await noter(tester, 'Acquis');
      await tester.tap(bouton('Pause'));
      await tester.pumpAndSettle();
      await tester.tap(dansFeuille(bouton('Pause')));
      await attendreBase(tester);
      await lancer(tester, melange: _ToujoursZero());
      expect(find.bySemanticsLabel('Carte 2 sur 3'), findsOneWidget);
      expect(find.text(q[2]), findsOneWidget);
      expect(find.text(q[1]), findsNothing);
    });
  });

  group('US-72 : signaler un problème pendant une séance', () {
    late int captures;
    late Signalement signalement;
    setUp(() {
      captures = 0;
      signalement = Signalement(
        adresse: 'retour@exemple.fr',
        capturer: () async {
          captures++;
          return null;
        },
        version: () async => 'Strata 1.1.0 (6)',
        appareil: () async => 'Android 15, samsung SM-A556B',
        envoyer: (_) async {},
      );
    });
    final drapeau = find.byTooltip('Signaler');

    Future<void> fermerVolet(WidgetTester tester) async {
      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();
    }

    testWidgets('US-72 CA-1 : le drapeau est à droite du nom du cours, dans le bandeau, en blanc', (tester) async {
      await lancer(tester, signalement: signalement);
      expect(drapeau, findsOneWidget);
      final nom = tester.getRect(find.text('Machine learning'));
      final rect = tester.getRect(drapeau);
      expect(rect.left, greaterThan(nom.left), reason: 'à droite du nom');
      expect((rect.center.dy - nom.center.dy).abs(), lessThan(24), reason: 'sur la même ligne');
      expect(tester.getRect(find.byType(Scaffold)).right - rect.right, lessThan(24), reason: 'tout à droite');
      final icone = tester.widget<Icon>(find.descendant(of: drapeau, matching: find.byType(Icon)));
      expect(icone.color, CouleursStrata.blanc);
    });

    testWidgets('US-72 CA-2 : le drapeau capture la carte et ouvre le volet ; fermé, la séance est intacte', (
      tester,
    ) async {
      await lancer(tester, signalement: signalement);
      await choisir(tester, mauvaise);
      await tester.tap(drapeau);
      await tester.pumpAndSettle();
      expect(captures, 1);
      expect(find.byType(VoletSignalement), findsOneWidget);
      await fermerVolet(tester);
      expect(find.byType(VoletSignalement), findsNothing);
      expect(find.bySemanticsLabel('Carte 1 sur 3'), findsOneWidget);
      expect(find.text('Votre réponse'), findsOneWidget, reason: 'la correction reste affichée');
    });

    testWidgets('US-72 CA-3 : le temps passé dans le volet ne compte pas dans la durée de la carte', (tester) async {
      await lancer(tester, signalement: signalement);
      heure = maintenant.add(const Duration(seconds: 10));
      await tester.tap(drapeau);
      await tester.pumpAndSettle();
      heure = heure.add(const Duration(minutes: 5));
      await fermerVolet(tester);
      heure = heure.add(const Duration(seconds: 3));
      await choisir(tester, bonne);
      final r = await tester.runAsync(() => base.query('revision'));
      expect(r!.single['duree_secondes'], 13);
    });

    testWidgets('US-72 CA-4 : sans adresse de retour, pas de drapeau dans la séance', (tester) async {
      await lancer(tester);
      expect(drapeau, findsNothing);
    });
  });

  group('US-76 : ajouter un mot lu dans une carte', () {
    late List<(String, String?)> ajouts;
    Future<String?> ajouterMot(BuildContext context, String mot, String? phrase) async {
      ajouts.add((mot, phrase));
      heure = heure.add(const Duration(minutes: 2));
      return '« $mot » ajouté à Semaine 1';
    }

    setUp(() async {
      ajouts = [];
      cours = await DepotCours(base).reglerLangueApprise(cours.id, 'en');
    });

    Future<void> versReponse(WidgetTester tester) async {
      await lancer(tester, ajouterMot: ajouterMot);
      await choisir(tester, mauvaise);
      await tester.tap(bouton('Suivante'));
      await attendreBase(tester);
      await reveler(tester);
    }

    Future<void> appuyerLongtemps(WidgetTester tester, Finder texte) async {
      await tester.longPress(texte);
      await tester.pumpAndSettle();
    }

    testWidgets('US-76 CA-1 : un appui long sur l’éclaircissement sélectionne ; CA-2 : le menu propose d’ajouter', (
      tester,
    ) async {
      await versReponse(tester);
      await appuyerLongtemps(tester, find.textContaining('Éclaircissement 2', findRichText: true));
      expect(find.text('Ajouter aux mots'), findsOneWidget);
      expect(find.text('Copy'), findsOneWidget, reason: 'le menu d’Android garde « Copier »');
      await tester.tap(find.text('Ajouter aux mots'));
      await attendreBase(tester);
      expect(ajouts.single.$1, 'Éclaircissement');
      expect(ajouts.single.$2, 'Éclaircissement 2');
      expect(find.text('« Éclaircissement » ajouté à Semaine 1'), findsOneWidget, reason: 'la notification');
      expect(find.text('Réponse 2'), findsOneWidget, reason: 'la carte telle qu’on l’avait laissée');
    });

    testWidgets('US-76 CA-1 : la réponse révélée se sélectionne aussi', (tester) async {
      await versReponse(tester);
      await appuyerLongtemps(tester, find.textContaining('Réponse 2', findRichText: true));
      expect(find.text('Ajouter aux mots'), findsOneWidget);
    });

    testWidgets('US-76 CA-3 : le temps passé à ajouter le mot ne compte pas dans la durée de la carte', (tester) async {
      await lancer(tester, ajouterMot: ajouterMot);
      await choisir(tester, mauvaise);
      await tester.tap(bouton('Suivante'));
      await attendreBase(tester);
      heure = heure.add(const Duration(seconds: 10));
      await reveler(tester);
      await appuyerLongtemps(tester, find.textContaining('Réponse 2', findRichText: true));
      await tester.tap(find.text('Ajouter aux mots'));
      await attendreBase(tester);
      heure = heure.add(const Duration(seconds: 4));
      await noter(tester, 'Acquis');
      final r = await tester.runAsync(() => base.query('revision', orderBy: 'revision_id'));
      expect(r!.last['duree_secondes'], 14);
    });

    testWidgets('US-76 CA-4 : la question n’est pas sélectionnable', (tester) async {
      await versReponse(tester);
      await appuyerLongtemps(tester, find.byType(QuestionCarte));
      expect(find.text('Ajouter aux mots'), findsNothing);
    });

    testWidgets('US-76 CA-1 : hors d’un cours de langue, rien ne se sélectionne', (tester) async {
      cours = await tester.runAsync(() => DepotCours(base).reglerLangueApprise(cours.id, null)) as Cours;
      await versReponse(tester);
      await appuyerLongtemps(tester, find.textContaining('Éclaircissement 2', findRichText: true));
      expect(find.text('Ajouter aux mots'), findsNothing);
    });
  });
}

/// Un hasard qui tire toujours le plus petit nombre : l'ordre mélangé se prévoit.
class _ToujoursZero implements Random {
  @override
  int nextInt(int max) => 0;
  @override
  double nextDouble() => 0;
  @override
  bool nextBool() => false;
}
