// US-47 : bloquer ou débloquer un module à la main, depuis le volet du module (« ⋮ »), sans maquette.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/ecrans/modules_du_cours.dart';

import '../aides/cle.dart';
import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late int cours;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    cours = (await DepotCours(base).creer(nom: 'Certification')).id;
    await creerModuleValide(base, cours, 'Module 1');
    await creerModuleValide(base, cours, 'Module 2');
  });
  tearDown(() => base.close());

  Future<void> ouvrirCours(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(StrataApp(base: base, coffre: CoffreMemoire()));
    await attendreBase(tester);
    await ongletCours(tester);
    await tester.tap(find.text('Certification'));
    await attendreBase(tester);
  }

  Finder ligne(String nom) => find.ancestor(of: find.text(nom), matching: find.byType(LigneModule));
  Finder plus(String nom) => find.byTooltip('Plus d’actions pour $nom');
  Finder dansVolet(Finder f) => find.descendant(of: find.byType(BottomSheet), matching: f);

  Future<void> volet(WidgetTester tester, String nom) async {
    await tester.tap(plus(nom));
    await tester.pumpAndSettle();
  }

  Future<String> etat(String nom) async =>
      (await base.query('module', where: 'nom = ?', whereArgs: [nom])).single['etat_progression']! as String;

  testWidgets('US-47 CA-1 : un module bloqué propose « Débloquer » entre « Modifier » et « Archiver »', (tester) async {
    await ouvrirCours(tester);
    await volet(tester, 'Module 2');
    final libelles = [
      for (final t in tester.widgetList<Text>(dansVolet(find.byType(Text))))
        if (['Modifier', 'Débloquer', 'Bloquer', 'Archiver'].contains(t.data)) t.data,
    ];
    expect(libelles, ['Modifier', 'Débloquer', 'Archiver']);
    expect(
      dansVolet(
        find.text(
          'Ses cartes nouvelles entrent dans la série du jour, à tour de rôle avec celles des autres '
          'modules.',
        ),
      ),
      findsOneWidget,
    );
    expect(dansVolet(find.byIcon(Icons.lock_open)), findsOneWidget);
  });

  testWidgets('US-47 CA-2 : un module débloqué, pas maîtrisé, propose « Bloquer »', (tester) async {
    await ouvrirCours(tester);
    await volet(tester, 'Module 1');
    expect(dansVolet(find.text('Bloquer')), findsOneWidget);
    expect(dansVolet(find.text('Débloquer')), findsNothing);
    expect(
      dansVolet(find.text('Ses cartes nouvelles ne sont plus proposées ; les cartes déjà vues continuent de revenir.')),
      findsOneWidget,
    );
    expect(dansVolet(find.byIcon(Icons.lock_outline)), findsOneWidget);
  });

  testWidgets('US-47 CA-3 : « Débloquer » agit sans confirmation ; la notification propose « Annuler » (CA-9)', (
    tester,
  ) async {
    await ouvrirCours(tester);
    await volet(tester, 'Module 2');
    await tester.tap(dansVolet(find.text('Débloquer')));
    await attendreBase(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(await etat('Module 2'), 'debloque');
    expect(find.text('Module débloqué'), findsOneWidget);
    expect(find.descendant(of: ligne('Module 2'), matching: find.byIcon(Icons.lock_outline)), findsNothing);
    await tester.tap(find.descendant(of: find.byType(SnackBar), matching: bouton('Annuler')));
    await attendreBase(tester);
    expect(await etat('Module 2'), 'bloque');
    expect(find.descendant(of: ligne('Module 2'), matching: find.byIcon(Icons.lock_outline)), findsOneWidget);
  });

  testWidgets('US-47 CA-3 : « Bloquer » agit sans confirmation et la notification le dit', (tester) async {
    await ouvrirCours(tester);
    await volet(tester, 'Module 1');
    await tester.tap(dansVolet(find.text('Bloquer')));
    await attendreBase(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(await etat('Module 1'), 'bloque');
    expect(find.text('Module bloqué'), findsOneWidget);
  });

  testWidgets('US-47 CA-7 : bloqué à la main, la ligne montre le cadenas, lu « bloqué à la main »', (tester) async {
    await ouvrirCours(tester);
    await volet(tester, 'Module 1');
    await tester.tap(dansVolet(find.text('Bloquer')));
    await attendreBase(tester);
    final cadenas = find.descendant(of: ligne('Module 1'), matching: find.byIcon(Icons.lock_outline));
    expect(cadenas, findsOneWidget);
    expect(tester.widget<Icon>(cadenas).semanticLabel, 'bloqué à la main');
    final autre = find.descendant(of: ligne('Module 2'), matching: find.byIcon(Icons.lock_outline));
    expect(tester.widget<Icon>(autre).semanticLabel, 'bloqué', reason: 'bloqué par la règle : inchangé');
  });

  testWidgets('US-47 CA-10 : le cadenas est à gauche du « ⋮ », centré sur la même hauteur, pas dessous', (
    tester,
  ) async {
    await ouvrirCours(tester);
    final cadenas = find.descendant(of: ligne('Module 2'), matching: find.byIcon(Icons.lock_outline));
    final menu = plus('Module 2');
    expect(tester.getRect(cadenas).right, lessThanOrEqualTo(tester.getRect(menu).left));
    expect(tester.getCenter(cadenas).dy, moreOrLessEquals(tester.getCenter(menu).dy, epsilon: 2));
    expect(tester.getCenter(menu).dy, moreOrLessEquals(tester.getCenter(ligne('Module 2')).dy, epsilon: 4));
  });
}
