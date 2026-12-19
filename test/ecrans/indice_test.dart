// US-97 : la carte d'un cours écrit en séance, l'indice à la place de la question (maquette
// docs/maquettes/us-97-indice-de-la-carte.html, version A, choisie le 19/12/2026). La voix d'Android est simulée.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/donnees/lecture_ressources.dart';
import 'package:strata/ecrans/seance.dart';
import 'package:strata/ecrans/verification.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  const canal = MethodChannel('strata/voix');
  late Database base;
  late Cours cours;
  late DepotSeances depot;
  late int module;
  final lus = <String>[];

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotSeances(base, horloge: () => DateTime(2026, 12, 20, 9));
    final depotCours = DepotCours(base);
    cours = await depotCours.reglerLangueApprise((await depotCours.creer(nom: 'Anglais')).id, 'en');
    module = (await DepotModules(base).creer(coursId: cours.id, nom: 'Fiche', documents: true)).id;
    await DepotRessources(base).ajouter(
      module,
      const RessourceLue(
        codeType: 'markdown',
        nomFichier: 'fiche.md',
        contenu: 'Texte',
        sections: [SectionLue(rang: 1, niveau: 1, titre: 'Verbs + -ing', contenu: 'mind, stop')],
      ),
    );
    final generations = DepotGenerations(base);
    final section = (await generations.sections(module)).single;
    await generations.terminer(
      await generations.commencer(moduleId: module, serviceIa: 'claude', sujet: 'langue'),
      serviceIa: 'claude',
      cartes: [
        CarteGeneree(
          section: section,
          type: 'phrase_a_completer',
          question: 'Would you mind ___ the window?',
          phrase: 'Would you mind ___ the window?',
          indice: 'ouvrir',
          phraseExemple: 'Would you mind opening the window?',
          reponse: 'opening',
          propositions: null,
          palier: 'simple',
          eclaircissement: 'Après mind, -ing.',
        ),
        CarteGeneree(
          section: section,
          type: 'qcm',
          question: 'Quelle phrase veut dire qu’il ne fume plus ?',
          reponse: 'He stopped smoking.',
          propositions: const ['He stopped smoking.', 'He stopped to smoke.', 'He stopped smoke.'],
          palier: 'simple',
          eclaircissement: 'Stop + -ing : arrêter.',
        ),
      ],
    );
    final verification = DepotVerification(base);
    for (final c in await verification.cartes(module)) {
      await verification.accepter(c.id);
    }
    await verification.valider(module);
    lus.clear();
  });
  tearDown(() => base.close());

  Future<void> seance(WidgetTester tester, String type) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (appel) async {
      if (appel.method == 'lire') lus.add((appel.arguments as Map)['texte'] as String);
      return appel.method == 'disponible' || appel.method == 'lire' ? true : null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, null));
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final ouverte = await tester.runAsync(() async {
      final id = (await base.rawQuery(
        'SELECT carte_id FROM carte JOIN type_carte t USING (type_carte_id) WHERE t.code = ?',
        [type],
      )).first['carte_id'];
      await base.insert('seance', {
        'cours_id': cours.id,
        'date_jour': '2026-12-20',
        'nb_cartes_prevues': 1,
        'serie': '[$id]',
      });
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

  testWidgets('US-97 CA-3 : la vérification montre la carte comme la séance, la phrase complétée', (tester) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => base.update('carte', {'decision': 'a_verifier'}));
    await tester.runAsync(() => base.update('module', {'etat_preparation': 'genere'}));
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranVerification(moduleId: module, nomModule: 'Fiche', depot: DepotVerification(base)),
      ),
    );
    await attendreBase(tester);
    expect(find.text('COMPLÉTEZ, À LA BONNE FORME.'), findsOneWidget);
    expect(find.text('ouvrir'), findsOneWidget);
    expect(find.text('Would you mind opening the window?', findRichText: true), findsOneWidget);
    expect(find.text('Fiche · Verbs + -ing'), findsOneWidget, reason: 'la section aide à vérifier');
  });

  testWidgets('US-97 CA-3 : l’indice à la place de la question, la section seulement après la réponse', (tester) async {
    await seance(tester, 'phrase_a_completer');
    expect(find.text('Phrase à trous'), findsOneWidget);
    expect(find.text('COMPLÉTEZ, À LA BONNE FORME.'), findsOneWidget);
    final indice = find.text('ouvrir');
    expect(tester.getTopLeft(indice).dy, lessThan(tester.getTopLeft(find.byType(TextField)).dy));
    expect(find.textContaining('Verbs + -ing'), findsNothing, reason: 'le titre donnerait la réponse');
    await tester.enterText(find.byType(TextField), 'opening');
    await tester.pump();
    await tester.tap(find.text('Vérifier'));
    await attendreBase(tester);
    expect(indice, findsOneWidget);
    expect(find.text('Fiche · Verbs + -ing'), findsOneWidget);
  });

  testWidgets('US-97 CA-5 : la bonne réponse d’un QCM s’écoute, une fois la réponse donnée', (tester) async {
    await seance(tester, 'qcm');
    expect(find.byIcon(Icons.volume_up), findsNothing);
    await tester.tap(find.text('He stopped to smoke.'));
    await attendreBase(tester);
    await tester.tap(find.byIcon(Icons.volume_up).first);
    await attendreBase(tester);
    expect(lus, ['He stopped smoking.']);
  });

  testWidgets('US-97 CA-4 : une phrase à reconstruire sans traduction ne montre pas la phrase', (tester) async {
    await seance(tester, 'phrase_a_reconstruire');
    expect(find.text('REMETTEZ LES MOTS DANS L’ORDRE.'), findsOneWidget);
    expect(find.text('Would you mind opening the window?'), findsNothing);
  });

  testWidgets('US-97 CA-4 : une dictée sans traduction ne répète pas la phrase après la réponse', (tester) async {
    await seance(tester, 'dictee');
    await tester.enterText(find.byType(TextField), 'Would you mind opening the window?');
    await tester.pump();
    await tester.tap(find.text('Vérifier'));
    await attendreBase(tester);
    expect(find.text('TRADUCTION'), findsNothing);
  });
}
