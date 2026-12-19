// US-52 : « Écouter » en séance, et la voix manquante dite sur la fiche du cours. La voix d'Android est simulée.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/ecrans/seance.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  final maintenant = DateTime(2026, 12, 10, 9);
  const canal = MethodChannel('strata/voix');
  late Database base;
  late DepotSeances depot;
  late Cours cours;
  late List<MethodCall> appels;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotSeances(base, horloge: () => maintenant);
    final depotCours = DepotCours(base);
    cours = await depotCours.reglerLangueApprise((await depotCours.creer(nom: 'Anglais')).id, 'en');
    appels = [];
  });
  tearDown(() => base.close());

  void voix(WidgetTester tester, {required bool presente, bool lit = true}) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (appel) async {
      appels.add(appel);
      return switch (appel.method) {
        'disponible' => presente,
        'lire' => lit,
        _ => null,
      };
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, null));
  }

  List<Map<Object?, Object?>> lus() => [
    for (final a in appels)
      if (a.method == 'lire') a.arguments as Map<Object?, Object?>,
  ];

  /// Une séance d'une seule carte du mot « to wear ».
  Future<void> seance(WidgetTester tester, String type) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final ouverte = await tester.runAsync(() async {
      final module = (await DepotModules(base).creer(coursId: cours.id, nom: 'Semaine 1')).id;
      final mot = await DepotMots(base).ajouter(module, 'to wear');
      final generations = DepotGenerations(base);
      await generations.terminer(
        await generations.commencer(moduleId: module, serviceIa: 'claude', sujet: 'mot'),
        serviceIa: 'claude',
        cartes: [
          CarteGeneree(
            motId: mot.id,
            type: type,
            question: type == 'sens' ? 'porter un vêtement' : 'to wear',
            reponse: type == 'sens' ? 'to wear' : 'porter\nShe wears a hat.\n« Elle porte un chapeau. »',
            palier: 'simple',
            propositions: type == 'sens' ? ['to wear', 'to carry', 'to bear', 'to lift'] : null,
            eclaircissement: 'e',
          ),
        ],
      );
      final verification = DepotVerification(base);
      for (final c in await verification.cartes(module)) {
        await verification.accepter(c.id);
      }
      await verification.valider(module);
      await depot.commencer(cours.id, await depot.serieDuJour(cours.id));
      return depot.seanceDuJour(cours.id);
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranSeance(cours: cours, depot: depot, seance: ouverte!),
      ),
    );
    await attendreBase(tester);
  }

  testWidgets('US-52 CA-1 : « Écouter » lit le mot ; la réponse révélée, un second lit la phrase (CA-2)', (
    tester,
  ) async {
    voix(tester, presente: true);
    await seance(tester, 'reconnaissance');
    expect(find.byTooltip('Écouter'), findsOneWidget);
    expect(find.byIcon(Icons.volume_up), findsOneWidget);
    await tester.tap(find.byTooltip('Écouter'));
    await tester.pumpAndSettle();
    expect(lus(), [
      {'texte': 'to wear', 'langue': 'en'},
    ]);
    await tester.tap(bouton('Révéler'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Écouter'), findsNWidgets(2), reason: 'le mot et la phrase exemple');
    await tester.tap(find.byTooltip('Écouter').last);
    await tester.pumpAndSettle();
    expect(lus().last['texte'], 'She wears a hat.');
  });

  testWidgets('US-59 CA-6 : une carte de mot dit son exercice et ce qu’il faut faire', (tester) async {
    voix(tester, presente: true);
    await seance(tester, 'reconnaissance');
    expect(find.text('Sens du mot'), findsOneWidget);
    expect(find.text('Question ouverte'), findsNothing);
    expect(find.text('QUE VEUT DIRE CE MOT ?'), findsOneWidget);
  });

  testWidgets('US-59 CA-6 : « Trouver le mot » demande le mot dans la langue apprise du cours', (tester) async {
    voix(tester, presente: true);
    await seance(tester, 'sens');
    expect(find.text('Trouver le mot'), findsOneWidget);
    expect(find.text('COMMENT LE DIT-ON EN ANGLAIS ?'), findsOneWidget);
  });

  testWidgets('US-52 CA-2 : une réponse dans la langue apprise ne s’écoute qu’après avoir répondu', (tester) async {
    voix(tester, presente: true);
    await seance(tester, 'sens');
    expect(find.byTooltip('Écouter'), findsNothing);
    await tester.tap(find.text('to carry'));
    await attendreBase(tester);
    await tester.ensureVisible(find.byTooltip('Écouter'));
    await tester.tap(find.byTooltip('Écouter'));
    await tester.pump();
    expect(lus().single['texte'], 'to wear');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('US-96 CA-2 : en séance, un micro suit chaque haut-parleur ; la lecture s’affiche sous la carte', (
    tester,
  ) async {
    voix(tester, presente: true);
    const micro = MethodChannel('strata/ecoute');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      micro,
      (appel) async => appel.method == 'ecouter' ? {'texte': 'she wears hat', 'son': '1.wav'} : null,
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(micro, null));
    await seance(tester, 'reconnaissance');
    expect(find.byTooltip('Lire à voix haute'), findsOneWidget);
    await tester.tap(bouton('Révéler'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Lire à voix haute'), findsNWidgets(2), reason: 'le mot et la phrase exemple');
    await tester.tap(find.byTooltip('Lire à voix haute').last);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp(r'étoiles? sur \d')), findsOneWidget);
    expect(find.byKey(const ValueKey('phrase-entrainement')), findsOneWidget, reason: '« a » non compris');
    // Juste sous la phrase exemple, pas sous le mot (essai du 18/12).
    final resultat = tester.getTopLeft(find.byKey(const ValueKey('phrase-entrainement'))).dy;
    expect(resultat, greaterThan(tester.getTopLeft(find.byTooltip('Lire à voix haute').last).dy));
    expect(resultat, greaterThan(tester.getTopLeft(find.byTooltip('Lire à voix haute').first).dy));
    await tester.tap(find.byTooltip('Lire à voix haute').first);
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp(r'étoiles? sur \d')),
      findsOneWidget,
      reason: 'la lecture du mot remplace celle de la phrase, sous le mot',
    );
    expect(
      tester.getTopLeft(find.bySemanticsLabel(RegExp(r'étoiles? sur \d'))).dy,
      lessThan(tester.getTopLeft(find.byTooltip('Lire à voix haute').last).dy),
    );
  });

  testWidgets('US-52 CA-3 : sans voix pour la langue, pas de bouton', (tester) async {
    voix(tester, presente: false);
    await seance(tester, 'reconnaissance');
    expect(find.byTooltip('Écouter'), findsNothing);
    expect(appels.first.arguments, {'langue': 'en'});
  });

  testWidgets('US-52 CA-1 : la voix se tait en quittant la séance, et une lecture impossible est annoncée', (
    tester,
  ) async {
    voix(tester, presente: true, lit: false);
    await seance(tester, 'reconnaissance');
    await tester.tap(find.byTooltip('Écouter'));
    await tester.pumpAndSettle();
    expect(find.text('Lecture impossible.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    expect(appels.last.method, 'arreter');
  });

  testWidgets('US-52 CA-4 : le lecteur d’écran lit « Écouter »', (tester) async {
    voix(tester, presente: true);
    await seance(tester, 'reconnaissance');
    final ecouter = find.byTooltip('Écouter');
    expect(tester.getSemantics(ecouter).tooltip, 'Écouter');
    expect(tester.getSize(ecouter).height, greaterThanOrEqualTo(48));
  });

  for (final presente in [false, true]) {
    testWidgets('US-52 CA-3 : la fiche du cours dit comment installer la voix, si elle manque (voix : $presente)', (
      tester,
    ) async {
      voix(tester, presente: presente);
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(StrataApp(base: base, coffre: CoffreMemoire()));
      await attendreBase(tester);
      await ongletCours(tester);
      await tester.tap(find.byTooltip('Plus d’actions pour Anglais'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Modifier'));
      await attendreBase(tester);
      await deplier(tester, 'Langue');
      expect(find.textContaining('Pas de voix pour cette langue'), presente ? findsNothing : findsOneWidget);
    });
  }
}
