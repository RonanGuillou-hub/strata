// US-92 : les flammes sur l'accueil (maquette « us-92-flammes », version 2). Heure fixe : dimanche 29 novembre
// 2026, 8 h. Les cartes du module valent 2 points (palier intermédiaire).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/ecrans/accueil.dart';
import 'package:strata/ecrans/barre_seance.dart';
import 'package:strata/ecrans/flamme.dart';
import 'package:strata/theme/couleurs_strata.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';

final maintenant = DateTime(2026, 11, 29, 8);

void main() {
  sqfliteFfiInit();
  late Database base;
  late int cours;
  late List<int> cartes;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    cours = (await DepotCours(base).creer(nom: 'Machine learning')).id;
    final m = await creerModuleValide(base, cours, 'Preprocessing');
    await base.update('carte', {'palier': 'intermediaire'}, where: 'module_id = ?', whereArgs: [m]);
    cartes = [
      for (final l in await base.query('carte', where: 'module_id = ?', whereArgs: [m], orderBy: 'carte_id'))
        l['carte_id']! as int,
    ];
  });
  tearDown(() => base.close());

  /// Une séance terminée le [jour] de novembre, sur la première carte (2 points).
  Future<void> seance(int jour) async {
    final date = '2026-11-${jour.toString().padLeft(2, '0')}';
    final id = await base.insert('seance', {
      'cours_id': cours,
      'date_jour': date,
      'date_debut': '${date}T07:00:00.000Z',
      'date_fin': '${date}T07:10:00.000Z',
      'serie': '[${cartes[0]}]',
      'nb_cartes_prevues': 1,
      'nb_cartes_revisees': 1,
      'comptee': 1,
    });
    await base.insert('revision', {'carte_id': cartes[0], 'seance_id': id, 'resultat': 'bien', 'duree_secondes': 20});
  }

  Future<void> lancer(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    DateTime horloge() => maintenant;
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranAccueil(
          depotCours: DepotCours(base),
          depotModules: DepotModules(base, horloge: horloge),
          depotSeances: DepotSeances(base, horloge: horloge),
          depotCle: DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice()),
          depotParametres: DepotParametres(base),
          horloge: horloge,
        ),
      ),
    );
    await attendreBase(tester);
  }

  Finder flamme() => find.byKey(const ValueKey('flamme'));
  String nombre(WidgetTester t) =>
      t.widget<Text>(find.descendant(of: flamme(), matching: find.byType(Text)).first).data!;

  testWidgets('US-92 CA-4 : la flamme et son nombre en haut, sur les trois onglets ; le bandeau ne change pas', (
    tester,
  ) async {
    // Du 22 au 28 : 6 jours à ×1 (12), le 7e à ×2 (4).
    for (var j = 22; j <= 28; j++) {
      await seance(j);
    }
    await lancer(tester);
    expect(find.descendant(of: find.byType(AppBar), matching: flamme()), findsOneWidget);
    expect(nombre(tester), '16');
    expect(find.byKey(const ValueKey('grace-prise')), findsNothing);
    expect(find.bySemanticsLabel(RegExp('séances? ces 7 derniers jours')), findsWidgets);
    final place = tester.getRect(flamme());
    for (final onglet in ['onglet-cours', 'onglet-progression']) {
      await tester.tap(find.byKey(ValueKey(onglet)));
      await tester.pumpAndSettle();
      expect(tester.getRect(flamme()), place, reason: '$onglet : toujours à la même place');
    }
    await tester.tap(find.byKey(const ValueKey('onglet-cours')));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byTooltip('Chercher dans les cartes')).right, lessThanOrEqualTo(place.left));
  });

  testWidgets('US-92 CA-5 : la séance à faire montre ses flammes à gagner, l’historique celles gagnées', (
    tester,
  ) async {
    for (var j = 22; j <= 28; j++) {
      await seance(j);
    }
    await lancer(tester);
    // Série de 3 cartes à 2 points, le 8e jour de suite : ×2.
    final carte = find.byKey(const ValueKey('carte-du-jour'));
    final gain = find.descendant(of: carte, matching: find.byKey(const ValueKey('gain-flammes')));
    expect(find.descendant(of: gain, matching: find.text('+12')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'12 flammes à gagner')), findsOneWidget);
    // La séance d'hier, dans le fil : 2 points au 7e jour, ×2.
    final hier = find.byKey(const ValueKey('seance-0'));
    final gainHier = find.descendant(of: hier, matching: find.text('+4'));
    expect(gainHier, findsOneWidget);
    // Sous l'œil, au-dessus de la barre de la séance, pas en gras (essai du 16/12).
    final oeil = tester.getRect(find.descendant(of: hier, matching: find.byKey(const ValueKey('revoir-seance'))));
    final barre = tester.getRect(find.descendant(of: hier, matching: find.byType(BarreSeance)));
    final g = tester.getRect(gainHier);
    expect(g.top, greaterThanOrEqualTo(oeil.bottom - 8));
    expect(g.bottom, lessThanOrEqualTo(barre.top));
    expect(g.right, greaterThan(oeil.left), reason: 'à droite, sous l’œil');
    expect(tester.widget<Text>(gainHier).style?.fontWeight, isNot(FontWeight.w700));
  });

  testWidgets('US-92 CA-8 : toucher la flamme ouvre le volet : total, règle, multiplicateur, palier suivant, record', (
    tester,
  ) async {
    for (var j = 22; j <= 28; j++) {
      await seance(j);
    }
    await lancer(tester);
    await tester.tap(flamme());
    await tester.pumpAndSettle();
    expect(find.text('Vos flammes'), findsOneWidget);
    expect(find.text('16 flammes'), findsNWidgets(2), reason: 'le total et le record');
    expect(find.text('7 jours de suite'), findsOneWidget);
    expect(find.text('×2'), findsOneWidget);
    expect(find.text('Triplé dans'), findsOneWidget);
    expect(find.text('22 jours'), findsOneWidget);
    expect(find.textContaining('simple 1, intermédiaire 2, expert 3'), findsOneWidget);
  });

  testWidgets('US-92 CA-11 : le lecteur d’écran lit la flamme', (tester) async {
    for (var j = 26; j <= 28; j++) {
      await seance(j);
    }
    await lancer(tester);
    expect(find.bySemanticsLabel('6 flammes, 3 jours de suite, séance du jour à faire'), findsOneWidget);
  });

  testWidgets('US-92 CA-7 : le lendemain d’un jour de grâce, un « ! » et une bulle quelques secondes', (tester) async {
    for (var j = 22; j <= 27; j++) {
      await seance(j);
    }
    await lancer(tester);
    expect(find.byKey(const ValueKey('grace-prise')), findsOneWidget);
    expect(find.text('Jour de grâce utilisé'), findsOneWidget);
    expect(find.textContaining('votre suite continue'), findsOneWidget);
    await tester.pump(dureeAnnonce + const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bulle-flamme')), findsNothing);
    expect(find.byKey(const ValueKey('grace-prise')), findsOneWidget, reason: 'le « ! » reste');
  });

  testWidgets('US-92 CA-3 : deux jours sans séance, la flamme à 0 sur fond rouge clair et une bulle', (tester) async {
    for (var j = 20; j <= 26; j++) {
      await seance(j);
    }
    await lancer(tester);
    expect(nombre(tester), '0');
    expect(tester.widget<Material>(flamme()).color, CouleursStrata.alerteFond);
    expect(find.text('Flamme repartie de 0'), findsOneWidget);
    expect(find.textContaining('2 jours sans séance'), findsOneWidget);
    // La séance rapporte de nouveau au tarif simple : 3 cartes à 2 points.
    expect(find.text('+6'), findsOneWidget);
    await tester.pump(dureeAnnonce + const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bulle-flamme')), findsNothing);
  });

  testWidgets('US-92 CA-9 : sans aucune séance, la flamme est à 0, sans rouge ni bulle', (tester) async {
    await lancer(tester);
    expect(nombre(tester), '0');
    expect(tester.widget<Material>(flamme()).color, isNot(CouleursStrata.alerteFond));
    expect(find.byKey(const ValueKey('bulle-flamme')), findsNothing);
  });

  testWidgets('US-92 CA-6 : la séance terminée montre ses flammes gagnées ; le nombre du haut a monté', (tester) async {
    for (var j = 23; j <= 29; j++) {
      await seance(j);
    }
    await lancer(tester);
    expect(find.byKey(const ValueKey('seance-terminee')), findsOneWidget);
    final carte = find.byKey(const ValueKey('carte-du-jour'));
    final gagne = find.descendant(of: carte, matching: find.text('+4'));
    expect(gagne, findsOneWidget);
    expect(tester.widget<Text>(gagne).style?.fontWeight, FontWeight.w400, reason: 'gagné : pas en gras');
    expect(find.bySemanticsLabel(RegExp('4 flammes gagnées')), findsOneWidget);
    expect(nombre(tester), '16');
  });

  testWidgets(
    'US-93 CA-1 : au retour sur l’accueil après la séance, le gain s’anime en haut, puis la bulle du ×2 (CA-3)',
    (tester) async {
      for (var j = 23; j <= 28; j++) {
        await seance(j);
      }
      await lancer(tester);
      expect(nombre(tester), '12');
      await seance(29); // la séance du jour, 7e jour de suite : 2 points × 2
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      // L'accueil relit la base au retour (vraies entrées-sorties) ; pas de pumpAndSettle, qui finirait l'animation.
      // Le « +4 » part du bouton « Révisions » (demande du 18/12), puis la flamme du haut s'anime.
      final envol = find.byKey(const ValueKey('gain-qui-s-envole'));
      await attendreQue(
        tester,
        () => find.byWidgetPredicate((w) => w is GainFlammes && !w.aGagner).evaluate().isNotEmpty,
        quoi: 'la séance faite sur la carte du jour',
      );
      final carte = find.byKey(const ValueKey('onglet-revisions'));
      await tester.pump(delaiGainFlammes); // l'écran de la séance se ferme
      await tester.pump(const Duration(milliseconds: 50));
      expect(envol, findsOneWidget);
      expect((tester.getCenter(envol) - tester.getCenter(carte)).distance, lessThan(40));
      final haut = find.byType(AppBar);
      await tester.pump(dureeGainFlammes * (partVolGainFlammes + 0.1));
      expect(find.descendant(of: haut, matching: find.byKey(const ValueKey('eclat-flamme'))), findsOneWidget);
      await tester.pump(dureeGainFlammes);
      await tester.pump(); // la bulle s'ouvre à l'image qui suit la fin
      expect(nombre(tester), '16');
      expect(find.byKey(const ValueKey('gain-qui-s-envole')), findsNothing);
      expect(find.text('7 jours de suite'), findsOneWidget);
      await tester.pump(dureeAnnonce);
    },
  );
}
