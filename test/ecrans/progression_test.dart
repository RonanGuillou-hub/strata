// US-17 : la rétention sur la ligne de module (jauge) et dans la fiche (bloc « Progression »), maquette de l'écran
// Module (A10, A11) et de la ligne de module (version 18).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/ecrans/fiche_module.dart';
import 'package:strata/ecrans/modules_du_cours.dart';
import 'package:strata/theme/couleurs_strata.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late int python;
  late int module;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    python = (await DepotCours(base).creer(nom: 'Python')).id;
    module = await creerModuleValide(base, python, 'Preprocessing');
  });
  tearDown(() => base.close());

  /// Le QCM (poids 2) est vu et retenu durablement ; avec [toutes], les deux questions ouvertes aussi, dont une
  /// seulement retenue : 3 sur 4, 75 %.
  Future<void> reviser({bool toutes = false}) async {
    final ids = [
      for (final l in await base.query('carte', where: 'module_id = ?', whereArgs: [module], orderBy: 'carte_id'))
        l['carte_id']! as int,
    ];
    final maintenant = DateTime.now().toUtc();
    for (final (i, id) in (toutes ? ids : ids.take(1)).indexed) {
      await base.update(
        'carte',
        {
          'etat_memorisation': 'revision',
          'date_revision': maintenant.toIso8601String(),
          'date_echeance': maintenant.add(Duration(days: i == 2 ? 3 : 30)).toIso8601String(),
          'stabilite': 30.0,
          'difficulte': 5.0,
        },
        where: 'carte_id = ?',
        whereArgs: [id],
      );
    }
  }

  Future<void> ouvrirFiche(WidgetTester tester) async {
    final modules = DepotModules(base);
    final m = (await modules.lister(python)).single;
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranFicheModule(module: m, depotModules: modules, depotRessources: DepotRessources(base)),
      ),
    );
    await attendreBase(tester);
  }

  testWidgets('US-17 CA-9 : la jauge de la ligne de module se remplit de la rétention, en vert foncé', (tester) async {
    await reviser(); // 50 %
    await tester.pumpWidget(StrataApp(base: base));
    await attendreBase(tester);
    await ongletCours(tester);
    await tester.tap(find.text('Python'));
    await attendreBase(tester);
    final jauge = tester.getSize(find.byKey(const ValueKey('jauge-retention')));
    final remplie = find.byKey(const ValueKey('jauge-remplie'));
    expect(tester.getSize(remplie).width, moreOrLessEquals(jauge.width / 2, epsilon: 1));
    expect(tester.widget<ColoredBox>(remplie).color, CouleursStrata.vertFonce);
    expect(find.bySemanticsLabel(RegExp('Rétention 50 %')), findsOneWidget);
    expect(find.byType(LigneModule), findsOneWidget);
  });

  testWidgets('US-17 CA-10 : le bloc « Progression » montre la rétention, la réglette, les cartes vues et retenues', (
    tester,
  ) async {
    await reviser(toutes: true);
    await ouvrirFiche(tester);
    final bloc = find.byKey(const ValueKey('progression'));
    expect(find.descendant(of: bloc, matching: find.text('75 %  de rétention', findRichText: true)), findsOneWidget);
    expect(find.descendant(of: bloc, matching: find.text('3 sur 3')), findsOneWidget);
    expect(find.descendant(of: bloc, matching: find.text('2')), findsOneWidget);
    expect(find.text('50 % déblocage'), findsOneWidget);
    expect(find.text('80 % maîtrise'), findsOneWidget);
    expect(find.bySemanticsLabel('Rétention 75 %, cartes vues 100 %, seuils 50 % et 80 %'), findsOneWidget);
    final reglette = tester.getSize(find.byKey(const ValueKey('reglette')));
    expect(
      tester.getSize(find.byKey(const ValueKey('reglette-remplie'))).width,
      moreOrLessEquals(reglette.width * .75),
    );
    // Sous le nom, avant les informations et les ressources (maquette, A10).
    expect(tester.getTopLeft(bloc).dy, lessThan(tester.getTopLeft(find.text('INFORMATIONS')).dy));
    expect(find.textContaining('Maîtrisé depuis'), findsNothing);
  });

  testWidgets('US-17 CA-10 : un module maîtrisé dit depuis quand', (tester) async {
    await reviser(toutes: true);
    await base.update('module', {
      'etat_progression': 'maitrise',
      'date_premiere_maitrise': DateTime.utc(2026, 12, 12, 9).toIso8601String(),
    });
    await ouvrirFiche(tester);
    expect(find.text('Maîtrisé depuis le 12 déc.'), findsOneWidget);
  });

  testWidgets('US-17 CA-11 : avant la première carte révisée, « Pas encore révisé » au lieu de 0 %', (tester) async {
    await ouvrirFiche(tester);
    final bloc = find.byKey(const ValueKey('progression'));
    expect(find.descendant(of: bloc, matching: find.text('Pas encore révisé')), findsOneWidget);
    expect(find.text('La rétention s’affichera après la première séance.'), findsOneWidget);
    expect(find.textContaining('de rétention', findRichText: true), findsNothing);
  });

  testWidgets('US-17 CA-13 : dès la première carte révisée, la fiabilité des cartes disparaît de la fiche', (
    tester,
  ) async {
    await ouvrirFiche(tester);
    expect(find.byKey(const ValueKey('fiabilite')), findsOneWidget, reason: 'pas encore révisé');
    await reviser();
    await tester.pumpWidget(const SizedBox());
    await ouvrirFiche(tester);
    expect(find.byKey(const ValueKey('fiabilite')), findsNothing);
    expect(find.text('Fiabilité des cartes'.toUpperCase()), findsNothing);
  });

  testWidgets('US-17 CA-7 : un module « sans carte » n’a pas de bloc « Progression »', (tester) async {
    await base.update('carte', {'decision': 'rejetee', 'motif_rejet_id': 1});
    await ouvrirFiche(tester);
    expect(find.byKey(const ValueKey('progression')), findsNothing);
  });

  group('US-28 : les cartes vues dans la jauge et la réglette', () {
    /// Le QCM (poids 2 sur 4) est vu, mais pas retenu : 50 % de cartes vues, 0 % de rétention.
    Future<void> voirLeQcm() async {
      final id = (await base.query('carte', where: 'module_id = ?', whereArgs: [module], orderBy: 'carte_id')).first;
      final maintenant = DateTime.now().toUtc();
      await base.update(
        'carte',
        {
          'etat_memorisation': 'revision',
          'date_revision': maintenant.toIso8601String(),
          'date_echeance': maintenant.add(const Duration(days: 3)).toIso8601String(),
          'stabilite': 3.0,
          'difficulte': 5.0,
        },
        where: 'carte_id = ?',
        whereArgs: [id['carte_id']],
      );
    }

    testWidgets('US-28 CA-1 : la jauge montre en vert pâle les cartes vues, pondérées (CA-4 : le lecteur les dit)', (
      tester,
    ) async {
      await voirLeQcm();
      await tester.pumpWidget(StrataApp(base: base));
      await attendreBase(tester);
      await ongletCours(tester);
      await tester.tap(find.text('Python'));
      await attendreBase(tester);
      final jauge = tester.getSize(find.byKey(const ValueKey('jauge-retention')));
      final vues = find.byKey(const ValueKey('jauge-vues'));
      expect(tester.getSize(vues).width, moreOrLessEquals(jauge.width / 2, epsilon: 1), reason: 'le QCM compte double');
      expect(tester.widget<ColoredBox>(vues).color, CouleursStrata.vertVues);
      expect(tester.getSize(find.byKey(const ValueKey('jauge-remplie'))).width, 0);
      expect(find.bySemanticsLabel(RegExp('Rétention 0 %, cartes vues 50 %')), findsOneWidget);
    });

    testWidgets('US-28 CA-2 : la réglette montre les deux parts, avec la légende « Vues » et « Retenues »', (
      tester,
    ) async {
      await voirLeQcm();
      await ouvrirFiche(tester);
      final reglette = tester.getSize(find.byKey(const ValueKey('reglette')));
      expect(tester.getSize(find.byKey(const ValueKey('reglette-vues'))).width, moreOrLessEquals(reglette.width / 2));
      expect(tester.getSize(find.byKey(const ValueKey('reglette-remplie'))).width, 0);
      final legende = find.byKey(const ValueKey('legende-reglette'));
      expect(find.descendant(of: legende, matching: find.text('Vues 50 %')), findsOneWidget);
      expect(find.descendant(of: legende, matching: find.text('Retenues 0 %')), findsOneWidget);
      expect(find.bySemanticsLabel('Rétention 0 %, cartes vues 50 %, seuils 50 % et 80 %'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('progression')),
          matching: find.text('0 %  de rétention', findRichText: true),
        ),
        findsOneWidget,
        reason: 'CA-3 : la rétention seule',
      );
    });
  });
}
