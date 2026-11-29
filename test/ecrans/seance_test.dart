// US-12 : répondre à un QCM dans l'écran de séance (maquette de la séance, validée le 29/11/2026). Le module
// d'essai a un QCM (palier intermédiaire), puis deux questions ouvertes. Heure fixe : 29 novembre 2026, 8 h.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/ecrans/composants_carte.dart';
import 'package:strata/ecrans/seance.dart';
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

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotSeances(base, horloge: () => maintenant, fsrs: RepetitionEspacee(flou: false));
    cours = await DepotCours(base).creer(nom: 'Machine learning');
    await creerModuleValide(base, cours.id, 'Preprocessing');
  });
  tearDown(() => base.close());

  Future<void> lancer(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final (serie, seance) = await tester.runAsync(() async {
      final serie = await depot.serieDuJour(cours.id);
      return (serie, await depot.commencer(cours.id, serie));
    }) as (SerieDuJour, int);
    final navigateur = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigateur,
        theme: themeStrata(),
        home: const Scaffold(body: Text('Accueil')),
      ),
    );
    navigateur.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => EcranSeance(cours: cours, serie: serie, depot: depot, seanceId: seance),
      ),
    );
    await attendreBase(tester);
  }

  Future<void> choisir(WidgetTester tester, String proposition) async {
    await tester.tap(find.text(proposition));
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

  testWidgets('US-12 CA-6 : la carte a la forme de la vérification : étiquettes, question, propositions à cocher', (
    tester,
  ) async {
    await lancer(tester);
    expect(find.text('QCM'), findsOneWidget);
    expect(find.text('Intermédiaire'), findsOneWidget, reason: 'US-23 CA-1 : le palier');
    expect(find.byType(EtiquetteCarte), findsNWidgets(2));
    expect(find.text('PROPOSITIONS'), findsOneWidget);
    expect(find.byType(PropositionQcm), findsNWidgets(4));
    expect(find.byIcon(Icons.radio_button_unchecked), findsNWidgets(4));
    for (final p in tester.widgetList<PropositionQcm>(find.byType(PropositionQcm))) {
      expect(
        tester.getSize(find.byWidget(p)).height,
        greaterThanOrEqualTo(48),
        reason: 'zone d’appui avec l’espacement',
      );
    }
    expect(find.text('À quel moment faut-il faire le train/test split ?'), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('barre-seance'))).height, moreOrLessEquals(77, epsilon: 1));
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
    expect(find.text('Juste : elle reviendra demain.'), findsOneWidget);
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
    expect(bouton('Suivante'), findsOneWidget, reason: 'la question ouverte se passe, en attendant US-13');
    await tester.tap(bouton('Suivante'));
    await attendreBase(tester);
    await tester.tap(bouton('Suivante'));
    await attendreBase(tester);
    expect(find.byType(EcranSeance), findsNothing);
    expect(find.text('Accueil'), findsOneWidget);
    final r = await tester.runAsync(() => base.query('revision'));
    expect(r, hasLength(1), reason: 'seul le QCM est noté ; la carte ratée n’est pas revenue dans la séance');
  });

  testWidgets('US-12 CA-6 : « Pause » ramène à l’accueil', (tester) async {
    await lancer(tester);
    await tester.tap(bouton('Pause'));
    await attendreBase(tester);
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
}
