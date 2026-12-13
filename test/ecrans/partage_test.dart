// US-55 : « Ajouter un mot » depuis une autre application (maquette validée, variante A). Le partage d'Android est
// simulé : le canal rend un texte, une fois.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/ecrans/partage.dart';
import 'package:strata/regles/generation_mots.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  const canal = MethodChannel('strata/partage');
  const phrase = 'She wandered through the empty streets.';
  late Database base;
  late DepotCours cours;
  late DepotMots mots;
  late int anglais, semaine1;
  late List<String?> fermes;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    cours = DepotCours(base);
    mots = DepotMots(base);
    anglais = (await cours.reglerLangueApprise((await cours.creer(nom: 'Anglais')).id, 'en')).id;
    semaine1 = (await DepotModules(base).creer(coursId: anglais, nom: 'Semaine 1')).id;
    fermes = [];
  });
  tearDown(() => base.close());

  Future<void> partager(WidgetTester tester, String texte) async {
    String? reste = texte;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (appel) async {
      if (appel.method == 'prendre') {
        final t = reste;
        reste = null;
        return t;
      }
      fermes.add((appel.arguments as Map)['message'] as String?);
      return true;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, null));
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(StrataApp(base: base, coffre: CoffreMemoire()));
    await attendreBase(tester);
    expect(find.byType(EcranPartage), findsOneWidget);
  }

  Finder champ() => find.byKey(const ValueKey('champ-mot'));
  String tape(WidgetTester tester) => tester.widget<TextField>(champ()).controller!.text;
  Finder bouton() => find.widgetWithText(FilledButton, 'Ajouter');
  bool actif(WidgetTester tester) => tester.widget<FilledButton>(bouton()).onPressed != null;

  testWidgets('US-55 CA-2 : une phrase, j’y touche le mot ; CA-3 : il attend avec sa phrase, et Strata se ferme', (
    tester,
  ) async {
    await partager(tester, '"$phrase"\n https://a.example');
    expect(actif(tester), isFalse);
    await tester.tap(find.text('wandered'));
    await tester.pump();
    expect(tape(tester), 'wandered');
    await tester.tap(find.text('through'));
    await tester.pump();
    expect(tape(tester), 'wandered through');
    await tester.tap(find.text('through'));
    await tester.pump();
    await tester.enterText(champ(), 'to wander');
    await tester.pump();
    await tester.tap(bouton());
    await attendreBase(tester);
    expect(find.byType(EcranPartage), findsNothing);
    expect(fermes, ['« to wander » ajouté à Semaine 1']);
    final m = (await mots.lister(semaine1)).single;
    expect((m.mot, m.sens, m.phrase, m.enAttente), ('to wander', null, phrase, true));
  });

  testWidgets('US-55 CA-2 : un texte court est déjà dans le champ, sans phrase', (tester) async {
    await partager(tester, 'lawyer');
    expect(tape(tester), 'lawyer');
    expect(find.text('La phrase'), findsNothing);
    await tester.tap(bouton());
    await attendreBase(tester);
    expect((await mots.lister(semaine1)).single.phrase, isNull);
  });

  testWidgets('US-55 CA-6 : « Mot / Grammaire » : un mot par défaut, changé en sujet de grammaire', (tester) async {
    await partager(tester, 'reported speech');
    expect(find.text('Mot ou expression'), findsOneWidget);
    await tester.tap(find.text('Grammaire'));
    await attendreBase(tester);
    expect(find.text('Sujet de grammaire'), findsOneWidget);
    expect(tape(tester), 'reported speech');
    await tester.tap(bouton());
    await attendreBase(tester);
    expect(fermes, ['« reported speech » ajouté à Semaine 1']);
    expect((await mots.lister(semaine1)).single.sujet, isTrue);
  });

  testWidgets('US-55 CA-6 : « seem vs look » s’ouvre sur « Grammaire », et se change en mot', (tester) async {
    await partager(tester, 'seem vs look');
    expect(find.text('Sujet de grammaire'), findsOneWidget);
    expect(tape(tester), 'seem vs look');
    expect(find.text('La phrase'), findsNothing);
    await tester.tap(find.text('Mot'));
    await attendreBase(tester);
    expect(find.text('Mot ou expression'), findsOneWidget);
    await tester.tap(bouton());
    await attendreBase(tester);
    expect((await mots.lister(semaine1)).single.sujet, isFalse);
  });

  testWidgets('US-55 CA-6 : un sujet long remplit le champ ; changé en mot, ses mots se touchent', (tester) async {
    await partager(tester, 'present perfect vs past simple');
    expect(tape(tester), 'present perfect vs past simple');
    await tester.tap(find.text('Mot'));
    await attendreBase(tester);
    expect(tape(tester), '');
    expect(find.bySemanticsLabel('perfect'), findsOneWidget, reason: 'un mot de la phrase, à toucher');
    await tester.tap(find.text('Grammaire'));
    await attendreBase(tester);
    expect(tape(tester), 'present perfect vs past simple');
    await tester.tap(bouton());
    await attendreBase(tester);
    final m = (await mots.lister(semaine1)).single;
    expect((m.mot, m.sujet, m.phrase), ('present perfect vs past simple', true, null));
  });

  testWidgets('US-55 CA-2 : le cours et le module du dernier mot sont proposés, et se changent', (tester) async {
    final semaine2 = (await DepotModules(base).creer(coursId: anglais, nom: 'Semaine 2')).id;
    await mots.ajouter(semaine2, 'bank');
    await partager(tester, 'lawyer');
    expect(find.text('Semaine 2'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('reglage-Module')));
    await attendreBase(tester);
    expect(find.text('Nouveau module.'), findsOneWidget);
    await tester.tap(find.text('Semaine 3'));
    await attendreBase(tester);
    await tester.tap(bouton());
    await attendreBase(tester);
    expect(fermes, ['« lawyer » ajouté à Semaine 3']);
  });

  testWidgets('US-55 CA-3 : un mot déjà dans le cours est refusé, comme une saisie', (tester) async {
    await mots.ajouter(semaine1, 'wandered');
    await partager(tester, phrase);
    await tester.tap(find.text('wandered'));
    await tester.pump();
    await tester.tap(bouton());
    await attendreBase(tester);
    expect(find.text('Déjà dans le cours, module Semaine 1.'), findsOneWidget);
    expect(fermes, isEmpty);
  });

  testWidgets('US-55 CA-2 : ✕ ferme sans rien ajouter', (tester) async {
    await partager(tester, 'lawyer');
    await tester.tap(find.byType(CloseButton));
    await attendreBase(tester);
    expect(fermes, [null]);
    expect(await mots.lister(semaine1), isEmpty);
  });

  testWidgets('US-55 CA-4 : aucun cours de langue, l’écran le dit et mène aux cours', (tester) async {
    await cours.reglerLangueApprise(anglais, null);
    await partager(tester, 'lawyer');
    expect(find.text('Aucun cours de langue'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Cours'));
    await attendreBase(tester);
    expect(find.byType(EcranPartage), findsNothing);
    expect(fermes, isEmpty, reason: 'on reste dans Strata');
  });

  testWidgets('US-55 CA-5 : chaque mot de la phrase se lit comme un bouton, choisi ou non', (tester) async {
    final lecture = tester.ensureSemantics();
    await partager(tester, phrase);
    await tester.tap(find.text('wandered'));
    await tester.pump();
    expect(
      tester.getSemantics(find.bySemanticsLabel('wandered').first),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    lecture.dispose();
  });

  test('US-55 CA-3 : la phrase lue part avec le mot à la génération', () async {
    final m = await mots.ajouter(semaine1, 'wander', phrase: phrase);
    expect(
      messageMots(langueApprise: 'en', langueApprenant: 'fr', niveau: 'B1', mots: [m]),
      contains('>wander<phrase_lue>$phrase</phrase_lue></mot>'),
    );
    expect(() => mots.ajouter(semaine1, 'Wander'), throwsA(isA<MotDejaPresent>()));
  });

  test('US-55 CA-1 : Strata se déclare au partage et au menu de sélection d’un texte', () {
    final manifeste = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifeste, contains('android.intent.action.SEND"'));
    expect(manifeste, contains('android.intent.action.PROCESS_TEXT"/>\n                <category'));
  });

  group('US-76 : la feuille ouverte depuis une carte', () {
    testWidgets('US-76 CA-3 : remplie du mot, du cours et de son module ; « Ajouter » garde la phrase', (tester) async {
      final espagnol = (await cours.reglerLangueApprise((await cours.creer(nom: 'Espagnol')).id, 'es')).id;
      final semana = (await DepotModules(base).creer(coursId: espagnol, nom: 'Semana 1')).id;
      tester.view.physicalSize = const Size(411 * 3, 891 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final navigateur = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigateur,
          home: const Scaffold(body: Text('Carte')),
        ),
      );
      final rendu = navigateur.currentState!.push(
        MaterialPageRoute<String>(
          builder: (_) => EcranPartage(
            texte: 'paseaba',
            phrase: 'Ella paseaba por la calle.',
            coursId: espagnol,
            depotCours: cours,
            depotModules: DepotModules(base),
            ouvrirCours: () {},
          ),
        ),
      );
      await attendreBase(tester);
      expect(find.text('Depuis une carte'), findsOneWidget);
      expect(tape(tester), 'paseaba');
      expect(find.text('Espagnol'), findsOneWidget);
      expect(find.text('Semana 1'), findsOneWidget);
      expect(find.text('La phrase'), findsNothing, reason: 'le mot est déjà choisi');
      await tester.tap(bouton());
      await attendreBase(tester);
      expect(await tester.runAsync(() => rendu), '« paseaba » ajouté à Semana 1');
      final mot = (await tester.runAsync(() => mots.lister(semana)))!.single;
      expect((mot.mot, mot.phrase, mot.enAttente), ('paseaba', 'Ella paseaba por la calle.', true));
      expect(find.text('Carte'), findsOneWidget, reason: 'retour à la carte');
      expect(semaine1, isNot(semana));
    });
  });
}
