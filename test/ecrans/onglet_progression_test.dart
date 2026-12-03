// US-19 : l'onglet Progression, la progression de chaque cours (maquette « Critères de réussite », version 2
// validée le 2/12/2026, variante A ; carte d'un cours, version 4, et onglet, version 5 validée le 3/12, variante A).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/ecrans/carte_du_jour.dart' show FiligraneFond, vertBarre;
import 'package:strata/ecrans/onglet_progression.dart';
import 'package:strata/theme/couleurs_strata.dart';

import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late int ml;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    ml = (await DepotCours(base).creer(nom: 'Machine learning')).id;
    final m = await creerModuleValide(base, ml, 'Régression');
    for (var j = 1; j <= 12; j++) {
      await base.insert('seance', {
        'cours_id': ml,
        'date_jour': '2026-11-${j.toString().padLeft(2, '0')}',
        'nb_cartes_prevues': 1,
        'nb_cartes_revisees': 1,
        'comptee': 1,
      });
    }
    await base.update(
      'module',
      {'etat_progression': 'maitrise', 'date_premiere_maitrise': DateTime(2026, 11, 12, 9).toUtc().toIso8601String()},
      where: 'module_id = ?',
      whereArgs: [m],
    );
    await DepotCours(base).creer(nom: 'Python');
  });
  tearDown(() => base.close());

  Future<void> ouvrirProgression(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(StrataApp(base: base));
    await attendreBase(tester);
    await tester.tap(find.byKey(const ValueKey('onglet-progression')));
    await attendreBase(tester);
  }

  Finder carte(int coursId) => find.byKey(ValueKey('criteres-$coursId'));
  Finder dans(Finder parent, Finder f) => find.descendant(of: parent, matching: f);

  testWidgets('US-19 CA-1 : un troisième onglet, « Progression », une carte par cours', (tester) async {
    await ouvrirProgression(tester);
    expect(find.byKey(const ValueKey('onglet-progression')), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Progression'), findsOneWidget);
    expect(dans(carte(ml), find.text('Machine learning')), findsOneWidget);
    expect(find.text('Python'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Machine learning')).dy, lessThan(tester.getTopLeft(find.text('Python')).dy));
  });

  testWidgets('US-19 CA-2 : C1 donne les modules maîtrisés, les séances sur 30, et son état en mots', (tester) async {
    await ouvrirProgression(tester);
    final c = carte(ml);
    expect(dans(c, find.text('Progression réelle')), findsNothing, reason: 'plus d’étiquette (remarque du 3/12)');
    expect(dans(c, find.text('1 module maîtrisé · 12 séances sur 30', findRichText: true)), findsOneWidget);
    final etat = dans(c, find.byKey(const ValueKey('etat-c1')));
    expect(dans(etat, find.text('Atteint : 1 module maîtrisé en 12 séances')), findsOneWidget);
    expect(tester.widget<Icon>(dans(etat, find.byType(Icon))).color, vertBarre);
  });

  Future<void> reviserIlYa2Jours(List<String> resultats) async {
    final carte = (await base.query('carte', limit: 1)).single['carte_id']! as int;
    final d = DateTime.now().subtract(const Duration(days: 2));
    final seance = await base.insert('seance', {
      'cours_id': ml,
      'date_jour': '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
      'nb_cartes_prevues': resultats.length,
      'nb_cartes_revisees': resultats.length,
      'comptee': 1,
    });
    for (final r in resultats) {
      await base.insert('revision', {'carte_id': carte, 'seance_id': seance, 'resultat': r, 'duree_secondes': 10});
    }
  }

  testWidgets('US-19 CA-3 : sous C1, trois tuiles : rétention, cartes vues, justes en 7 jours', (tester) async {
    await reviserIlYa2Jours(['bien', 'bien', 'bien', 'a_revoir']);
    await ouvrirProgression(tester);
    final c = carte(ml);
    expect(dans(c, find.text('Fiabilité des cartes')), findsNothing, reason: 'la fiabilité passe dans la fiche');
    String tuile(int coursId, String cle) =>
        tester.getSemantics(dans(carte(coursId), find.byKey(ValueKey('indicateur-$cle')))).label;
    expect(dans(c, find.text('rétention')), findsOneWidget);
    expect(dans(c, find.text('cartes vues')), findsOneWidget);
    expect(dans(c, find.text('justes en 7 jours')), findsOneWidget);
    expect(tuile(ml, 'retention'), 'Rétention pas encore mesurée');
    expect(tuile(ml, 'vues'), '0 carte vue sur 3');
    expect(tuile(ml, 'justes'), '75 % de réponses justes ces 7 derniers jours');
    final py = (await base.query('cours', where: "nom = 'Python'")).single['cours_id']! as int;
    expect(tuile(py, 'justes'), 'Aucune réponse ces 7 derniers jours');
    expect(dans(carte(py), find.text('–')), findsNWidgets(2));
    expect(
      tester.getTopLeft(dans(c, find.byKey(const ValueKey('indicateur-vues')))).dy,
      greaterThan(tester.getTopLeft(dans(c, find.byKey(const ValueKey('etat-c1')))).dy),
    );
  });

  testWidgets('US-19 CA-4 : le « ? » d’un critère ouvre un volet qui dit ce qu’il mesure et son objectif', (
    tester,
  ) async {
    await ouvrirProgression(tester);
    await tester.tap(dans(carte(ml), find.byTooltip('Qu’est-ce que la progression réelle ?')));
    await tester.pumpAndSettle();
    expect(find.textContaining('au moins un module maîtrisé en 30 séances'), findsOneWidget);
    await tester.tap(bouton('Compris'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('US-19 CA-5 : le lecteur d’écran dit C1 en une phrase, puis chaque indicateur', (tester) async {
    await ouvrirProgression(tester);
    expect(find.bySemanticsLabel('Progression réelle, 1 module maîtrisé, 12 séances sur 30, atteint'), findsOneWidget);
    expect(find.bySemanticsLabel('Machine learning, maîtrisé'), findsOneWidget);
    expect(find.bySemanticsLabel('0 carte vue sur 3'), findsOneWidget);
  });

  testWidgets('US-19 CA-1 : le retour d’Android ramène de Progression à Révisions', (tester) async {
    await ouvrirProgression(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Révisions'), findsOneWidget);
  });
  testWidgets(
    'US-19 CA-7 : le bandeau de l’onglet : cours et modules maîtrisés, cartes révisées et justes sur 7 jours',
    (tester) async {
      // Deux révisions ces 7 derniers jours (une juste), une plus ancienne qui ne compte pas.
      final carte = (await base.query('carte', limit: 1)).single['carte_id']! as int;
      final recente = await base.insert('seance', {
        'cours_id': ml,
        // Avant-hier, d'après l'horloge du téléphone, comme l'application.
        'date_jour': () {
          final d = DateTime.now().subtract(const Duration(days: 2));
          return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        }(),
        'nb_cartes_prevues': 2,
        'nb_cartes_revisees': 2,
        'comptee': 1,
      });
      for (final r in ['bien', 'a_revoir']) {
        await base.insert('revision', {'carte_id': carte, 'seance_id': recente, 'resultat': r, 'duree_secondes': 10});
      }
      final ancienne = (await base.query('seance', where: "date_jour = '2026-11-01'")).single['seance_id']! as int;
      await base.insert('revision', {
        'carte_id': carte,
        'seance_id': ancienne,
        'resultat': 'bien',
        'duree_secondes': 10,
      });
      await ouvrirProgression(tester);
      String tuile(int i) => tester.getSemantics(find.byKey(ValueKey('tuile-$i'))).label;
      expect(tuile(0), '1 cours maîtrisé sur 2');
      expect(tuile(1), '1 module maîtrisé sur 1');
      expect(tuile(2), '2 cartes révisées ces 7 derniers jours');
      expect(tuile(3), '50 % de réponses justes ces 7 derniers jours');
    },
  );

  testWidgets('US-19 CA-8 : la carte d’un cours en bleu ardoise, nom en blanc, toque et coupe ambre, filigrane', (
    tester,
  ) async {
    await ouvrirProgression(tester);
    final c = carte(ml);
    final fond = tester.widget<Container>(dans(c, find.byKey(const ValueKey('fond-cours'))));
    expect(((fond.decoration! as BoxDecoration).gradient! as LinearGradient).colors, degradeCours);
    expect(tester.widget<Text>(dans(c, find.text('Machine learning'))).style!.color, CouleursStrata.blanc);
    expect(tester.widget<Icon>(dans(c, find.byIcon(Icons.school))).color, CouleursStrata.ambre);
    expect(tester.widget<Icon>(dans(c, find.byKey(const ValueKey('coupe-cours')))).color, CouleursStrata.ambre);
    expect(dans(c, find.byKey(const ValueKey('filigrane'))), findsOneWidget);
    expect(dans(c, find.byKey(const ValueKey('jauge-retention'))), findsNothing, reason: 'plus de jauge ni d’anneau');
    expect(dans(c, find.textContaining('Rétention')), findsNothing);
    final py = (await base.query('cours', where: "nom = 'Python'")).single['cours_id']! as int;
    expect(dans(carte(py), find.byKey(const ValueKey('coupe-cours'))), findsNothing);
  });

  testWidgets('US-19 CA-9 : le logo en filigrane sur le fond de l’onglet, comme Révisions', (tester) async {
    await ouvrirProgression(tester);
    expect(find.byType(FiligraneFond), findsOneWidget);
  });
}
