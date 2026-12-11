// US-65 : lire une phrase à voix haute, en séance. La reconnaissance vocale d'Android est simulée.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/ecoute.dart';
import 'package:strata/ecrans/seance.dart';
import 'package:strata/theme/theme_strata.dart';

import '../../tool/jeu_langue.dart';
import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  const canal = MethodChannel('strata/ecoute');
  const phrase = 'The farmer has forty sheep on the hill.';
  final matin = DateTime(2026, 12, 14, 8);
  late Database base;
  late DepotSeances seances;
  late Cours cours;
  late List<MethodCall> appels;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    seances = DepotSeances(base, horloge: () => matin);
    await ajouterLangue(base, maintenant: matin, enTete: ['lecture']);
    cours = (await DepotCours(base).lister()).first;
    await seances.commencer(cours.id, await seances.serieDuJour(cours.id));
    appels = [];
  });
  tearDown(() {
    ecouteImpossible = false;
    languesSansEcoute.clear();
    return base.close();
  });

  /// Ouvre la séance sur la carte à voix haute ; le téléphone comprend [entendus], l'un après l'autre (« ! » : un échec).
  Future<void> ouvrir(WidgetTester tester, List<String> entendus) async {
    var n = 0;
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (appel) async {
      appels.add(appel);
      if (appel.method == 'rejouer') return true;
      if (appel.method != 'ecouter') return null;
      final t = entendus[n++];
      return t.startsWith('!') ? {'erreur': t.substring(1)} : {'texte': t, 'son': '$n.wav'};
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, null));
    final seance = await tester.runAsync(() => seances.seanceDuJour(cours.id));
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(c).push(
                MaterialPageRoute<void>(
                  builder: (_) => EcranSeance(cours: cours, depot: seances, seance: seance!),
                ),
              ),
              child: const Text('Ouvrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Ouvrir'));
    await attendreQue(tester, () => find.text('Lire').evaluate().isNotEmpty, quoi: 'la carte à lire');
    await tester.pumpAndSettle();
  }

  Future<void> toucher(WidgetTester tester, String libelle) async {
    final f = find.text(libelle);
    await attendreQue(tester, () => f.evaluate().isNotEmpty, quoi: libelle);
    await tester.ensureVisible(f);
    await tester.tap(f);
    await attendreBase(tester);
    await tester.pumpAndSettle();
  }

  Future<List<Map<String, Object?>>> revisions() => base.query('revision');

  testWidgets('US-65 CA-3 : une lecture à quatre étoiles ou plus rend la carte juste', (tester) async {
    await ouvrir(tester, ['the farmer has 40 sheep on the hill']);
    expect(find.text('À voix haute'), findsOneWidget);
    expect(find.textContaining(phrase), findsOneWidget);
    expect(find.text('Le fermier a quarante moutons sur la colline.'), findsOneWidget);
    await toucher(tester, 'Lire');
    expect(find.text('Tous les mots compris !'), findsOneWidget);
    expect((await revisions()).single['resultat'], isNot('a_revoir'));
    expect(find.textContaining('5 étoiles : elle reviendra'), findsOneWidget);
    expect(find.text('Suivante'), findsOneWidget);
  });

  testWidgets('US-65 CA-3 : trois essais, puis la carte est fausse, et « Compter juste » la rattrape', (tester) async {
    await ouvrir(tester, ['hello', 'the farmer has a ship on it', 'the farmer']);
    await toucher(tester, 'Lire');
    await toucher(tester, 'Relire');
    expect(await revisions(), isEmpty);
    await toucher(tester, 'Relire');
    expect((await revisions()).single['reponse_choisie'], 'the farmer has a ship on it', reason: 'le meilleur essai');
    expect(find.text('Relire'), findsNothing);
    final avant = (await revisions()).single['resultat'];
    await toucher(tester, 'Compter juste');
    expect((await revisions()).single['resultat'], isNot(avant));
  });

  testWidgets('US-65 CA-3 : « Suivante » sans réussir note la carte fausse et continue', (tester) async {
    await ouvrir(tester, ['hello']);
    await toucher(tester, 'Lire');
    await toucher(tester, 'Suivante');
    await attendreQue(tester, () => find.textContaining(phrase).evaluate().isEmpty, quoi: 'la carte suivante');
    expect(await revisions(), hasLength(1));
    expect(find.textContaining(phrase), findsNothing);
    expect(find.text('Lire'), findsNothing);
  });

  testWidgets('US-65 CA-4 : les mots non compris sont marqués, soulignés', (tester) async {
    await ouvrir(tester, ['the farmer has 14 sheep on the eel']);
    await toucher(tester, 'Lire');
    expect(find.text('COMPRIS : 6 MOTS SUR 8'), findsOneWidget);
    final marques = <String>[];
    for (final cle in ['question', 'compris']) {
      tester.widget<Text>(find.byKey(ValueKey(cle))).textSpan!.visitChildren((s) {
        if (s is TextSpan && s.style?.decoration == TextDecoration.underline) marques.add(s.text!);
        return true;
      });
    }
    expect(marques, ['forty', 'hill.', '14', 'eel']);
  });

  testWidgets('US-65 CA-5 : chaque essai se réécoute ; les enregistrements s’effacent ensuite', (tester) async {
    await ouvrir(tester, ['hello', phrase]);
    await toucher(tester, 'Lire');
    await toucher(tester, 'Relire');
    await tester.tap(find.byKey(const ValueKey('essai-1')));
    await tester.pump();
    expect(appels.last.arguments, {'son': '1.wav'});
    await tester.tap(find.byKey(const ValueKey('essai-3')));
    await tester.pump();
    expect(appels.where((a) => a.method == 'rejouer'), hasLength(1), reason: 'pas encore lu');
    await toucher(tester, 'Suivante');
    await attendreQue(tester, () => find.textContaining(phrase).evaluate().isEmpty, quoi: 'la carte suivante');
    expect(appels.last.method, 'effacer');
  });

  testWidgets('US-65 CA-6 : « Passer » retire de la séance les cartes à voix haute, sans les noter', (tester) async {
    await ouvrir(tester, []);
    final avant = (await tester.runAsync(() => seances.seanceDuJour(cours.id)))!.serie.length;
    expect(tester.getCenter(find.text('Passer')).dy, tester.getCenter(find.text('Pause')).dy, reason: 'à côté');
    await toucher(tester, 'Passer');
    await attendreQue(tester, () => find.textContaining(phrase).evaluate().isEmpty, quoi: 'la carte suivante');
    expect(await revisions(), isEmpty);
    expect(find.textContaining(phrase), findsNothing);
    final serie = (await tester.runAsync(() => seances.seanceDuJour(cours.id)))!.serie;
    expect(serie, hasLength(avant - 1));
    expect(find.text('sur ${avant - 1}', findRichText: true, skipOffstage: false), findsNothing);
    expect(find.textContaining('sur ${avant - 1}', findRichText: true), findsOneWidget);
  });

  testWidgets('US-65 CA-7 : un silence ne compte pas ; sans micro, la séance continue sans cette carte', (
    tester,
  ) async {
    await ouvrir(tester, ['!rien', '!micro']);
    await toucher(tester, 'Lire');
    expect(find.textContaining('Je n’ai rien entendu.'), findsOneWidget);
    expect(find.text('à venir'), findsNWidgets(3));
    await toucher(tester, 'Lire');
    expect(find.textContaining('Sans micro'), findsOneWidget);
    expect(find.textContaining(phrase), findsNothing);
    expect(await revisions(), isEmpty);
    final serie = await tester.runAsync(() => seances.serieDuJour(cours.id));
    final types = await tester.runAsync(() => seances.cartes(serie!.ids));
    expect(types!.where((c) => c.aVoixHaute), isEmpty, reason: 'plus proposée');
  });

  testWidgets('US-65 CA-8 : le lecteur d’écran dit les étoiles d’un essai, et « s’écouter »', (tester) async {
    final semantique = tester.ensureSemantics();
    await ouvrir(tester, ['the farmer has 14 sheep on the eel']);
    await toucher(tester, 'Lire');
    expect(find.bySemanticsLabel('Essai 1, 3 étoiles sur 5, s’écouter'), findsOneWidget);
    expect(find.bySemanticsLabel('Essai 2, à venir'), findsOneWidget);
    semantique.dispose();
  });
}
