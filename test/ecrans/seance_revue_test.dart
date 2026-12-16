// US-31 : revoir les cartes d'une séance passée (maquette « Revoir une séance », version 2 validée le 2/12/2026,
// variante A : la liste, puis la carte). Séance du jeudi 26 novembre 2026, cours « Machine learning ».
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/ecrans/composants_carte.dart';
import 'package:strata/ecrans/seance_revue.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';

final maintenant = DateTime(2026, 11, 29, 8);
final jeudi = DateTime(2026, 11, 26);

void main() {
  sqfliteFfiInit();
  late Database base;
  late int cours;
  late List<int> cartes;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    cours = (await DepotCours(base).creer(nom: 'Machine learning')).id;
    final m = await creerModuleValide(base, cours, 'Preprocessing');
    cartes = [
      for (final l in await base.query('carte', where: 'module_id = ?', whereArgs: [m], orderBy: 'carte_id'))
        l['carte_id']! as int,
    ];
  });
  tearDown(() => base.close());

  /// La séance du jeudi : le QCM faux (« Jamais »), la question 2 « Acquis » (★★★), la question 3 « Non acquis » (★).
  Future<void> seanceDuJeudi({bool toutJuste = false}) async {
    final id = await base.insert('seance', {
      'cours_id': cours,
      'date_jour': '2026-11-26',
      'nb_cartes_prevues': 3,
      'nb_cartes_revisees': 3,
      'comptee': 1,
      'date_debut': DateTime(2026, 11, 26, 18, 42).toUtc().toIso8601String(),
    });
    final revisions = [
      (cartes[0], toutJuste ? 'bien' : 'a_revoir', toutJuste ? 'Avant toute transformation' : 'Jamais'),
      (cartes[1], 'bien', null),
      (cartes[2], toutJuste ? 'facile' : 'a_revoir', null),
    ];
    for (final (carte, resultat, choix) in revisions) {
      await base.insert('revision', {
        'carte_id': carte,
        'seance_id': id,
        'resultat': resultat,
        'reponse_choisie': choix,
        'duree_secondes': 30,
      });
    }
  }

  Future<void> ouvrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranSeanceRevue(
          depot: DepotSeances(base, horloge: () => maintenant),
          jour: jeudi,
          coursId: cours,
          nomCours: 'Machine learning',
        ),
      ),
    );
    await attendreBase(tester);
  }

  Finder ligne(int rang) => find.byKey(ValueKey('ligne-revue-$rang'));
  Finder dans(Finder parent, Finder f) => find.descendant(of: parent, matching: f);

  testWidgets('US-88 CA-4 : la séance revue donne l’heure du début et le temps passé, après le cours', (tester) async {
    await seanceDuJeudi();
    await ouvrir(tester);
    expect(find.text('Machine learning · 18 h 42 · 2 min'), findsOneWidget);
  });

  testWidgets('US-31 CA-2 : la date, le cours, le bandeau de la séance, les filtres, puis les cartes dans l’ordre', (
    tester,
  ) async {
    await seanceDuJeudi();
    await ouvrir(tester);
    expect(find.text('Séance du jeudi 26 novembre'), findsOneWidget);
    expect(find.textContaining('Machine learning'), findsOneWidget, reason: 'le cours en sous-titre');
    expect(find.byKey(const ValueKey('accueil')), findsOneWidget, reason: 'la maison (US-33)');
    final bandeau = find.byKey(const ValueKey('bandeau-revue'));
    expect(dans(bandeau, find.text('3 cartes révisées', findRichText: true)), findsOneWidget);
    expect(dans(bandeau, find.text('1 juste · 2 fausses')), findsOneWidget);
    for (final (cle, nombre) in [('toutes', 3), ('fausses', 2), ('justes', 1)]) {
      expect(
        tester.getSemantics(find.byKey(ValueKey('filtre-$cle'))),
        matchesSemantics(
          label: '${{'toutes': 'Toutes', 'fausses': 'Fausses', 'justes': 'Justes'}[cle]}, $nombre',
          isButton: true,
          hasTapAction: true,
          isSelected: cle == 'toutes',
          hasSelectedState: true,
        ),
      );
    }
    final hauts = [for (var r = 1; r <= 3; r++) tester.getTopLeft(ligne(r)).dy];
    expect(hauts[0], lessThan(hauts[1]));
    expect(hauts[1], lessThan(hauts[2]));
  });

  testWidgets('US-31 CA-3 : chaque carte donne son rang, son verdict et la réponse choisie ou le niveau donné', (
    tester,
  ) async {
    await seanceDuJeudi();
    await ouvrir(tester);
    expect(dans(ligne(1), find.text('1')), findsOneWidget);
    expect(dans(ligne(1), find.text('Fausse')), findsOneWidget);
    expect(dans(ligne(1), find.text('Votre réponse : Jamais')), findsOneWidget);
    expect(dans(ligne(1), find.byIcon(Icons.replay)), findsOneWidget);
    expect(dans(ligne(2), find.text('Juste')), findsOneWidget);
    expect(dans(ligne(2), find.text('Votre niveau : Acquis')), findsOneWidget);
    expect(dans(ligne(3), find.text('Votre niveau : Non acquis')), findsOneWidget);
    expect(
      tester.getSemantics(ligne(1)),
      matchesSemantics(
        label:
            'Carte 1, QCM, intermédiaire, fausse, votre réponse : Jamais. À quel moment faut-il faire le '
            'train/test split ?',
        isButton: true,
        hasTapAction: true,
      ),
    );
  });

  testWidgets('US-31 CA-6 : le filtre « Fausses » ne garde que les cartes ratées', (tester) async {
    await seanceDuJeudi();
    await ouvrir(tester);
    await tester.tap(find.byKey(const ValueKey('filtre-fausses')));
    await tester.pumpAndSettle();
    expect(ligne(1), findsOneWidget);
    expect(ligne(2), findsNothing);
    expect(ligne(3), findsOneWidget);
  });

  testWidgets('US-31 CA-6 : une séance sans carte fausse le dit, filtre « Fausses » choisi', (tester) async {
    await seanceDuJeudi(toutJuste: true);
    await ouvrir(tester);
    await tester.tap(find.byKey(const ValueKey('filtre-fausses')));
    await tester.pumpAndSettle();
    expect(find.text('Aucune carte fausse dans cette séance'), findsOneWidget);
  });

  testWidgets('US-31 CA-4 : un QCM s’ouvre comme en séance après la réponse, sans rien à noter', (tester) async {
    await seanceDuJeudi();
    await ouvrir(tester);
    await tester.tap(ligne(1));
    await tester.pumpAndSettle();
    expect(find.text('Carte 1 sur 3', findRichText: true), findsOneWidget);
    final jamais = find.ancestor(of: find.text('Jamais'), matching: find.byType(PropositionQcm));
    expect(tester.widget<PropositionQcm>(jamais).etat, EtatProposition.fausse);
    expect(tester.widget<PropositionQcm>(jamais).toucher, isNull, reason: 'rien à noter');
    expect(find.text('Votre réponse'), findsOneWidget);
    expect(find.text('Bonne réponse'), findsOneWidget);
    expect(find.text('EN SAVOIR PLUS'), findsOneWidget);
    expect(find.byKey(const ValueKey('verdict-fausse')), findsOneWidget, reason: 'le verdict, en haut à droite');
    expect(bouton('Pause'), findsNothing);
    expect(find.text('Vous la connaissiez ?'), findsNothing);
  });

  testWidgets('US-31 CA-4 : une question ouverte montre sa réponse et le niveau donné', (tester) async {
    await seanceDuJeudi();
    await ouvrir(tester);
    await tester.tap(ligne(2));
    await tester.pumpAndSettle();
    expect(find.text('Réponse 2'), findsOneWidget, reason: 'nette, pas floutée');
    expect(find.text('VOTRE NIVEAU'), findsOneWidget);
    expect(find.text('Acquis'), findsOneWidget);
    expect(find.byKey(const ValueKey('verdict-juste')), findsOneWidget);
  });

  testWidgets(
    'US-31 CA-5 : « Précédente » et « Suivante » passent d’une carte à l’autre ; le retour ramène à la liste',
    (tester) async {
      await seanceDuJeudi();
      await ouvrir(tester);
      await tester.tap(ligne(1));
      await tester.pumpAndSettle();
      expect(tester.widget<ButtonStyleButton>(bouton('Précédente')).onPressed, isNull, reason: 'première carte');
      await tester.tap(bouton('Suivante'));
      await tester.pumpAndSettle();
      expect(find.text('Carte 2 sur 3', findRichText: true), findsOneWidget);
      expect(find.text('Réponse 2'), findsOneWidget);
      await tester.tap(bouton('Suivante'));
      await tester.pumpAndSettle();
      expect(tester.widget<ButtonStyleButton>(bouton('Suivante')).onPressed, isNull, reason: 'dernière carte');
      await tester.tap(bouton('Précédente'));
      await tester.pumpAndSettle();
      expect(find.text('Carte 2 sur 3', findRichText: true), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(ligne(1), findsOneWidget, reason: 'de retour à la liste');
    },
  );

  testWidgets('US-31 CA-5 : dans le filtre « Fausses », la carte se compte parmi les fausses', (tester) async {
    await seanceDuJeudi();
    await ouvrir(tester);
    await tester.tap(find.byKey(const ValueKey('filtre-fausses')));
    await tester.pumpAndSettle();
    await tester.tap(ligne(3));
    await tester.pumpAndSettle();
    expect(find.text('Fausse 2 sur 2', findRichText: true), findsOneWidget);
    await tester.tap(bouton('Précédente'));
    await tester.pumpAndSettle();
    expect(find.text('Fausse 1 sur 2', findRichText: true), findsOneWidget);
    expect(find.text('Jamais'), findsOneWidget, reason: 'le QCM faux, sans passer par la carte juste');
  });

  testWidgets('US-79 CA-1 : en revoyant une séance, la question et les propositions se sélectionnent', (tester) async {
    await seanceDuJeudi();
    final ajouts = <String>[];
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranSeanceRevue(
          depot: DepotSeances(base, horloge: () => maintenant),
          jour: jeudi,
          coursId: cours,
          nomCours: 'Machine learning',
          ajouterMot: (context, mot, phrase) async {
            ajouts.add(mot);
            return null;
          },
        ),
      ),
    );
    await attendreBase(tester);
    await tester.tap(ligne(1));
    await attendreBase(tester);
    await tester.longPress(find.byType(QuestionCarte));
    await tester.pumpAndSettle();
    expect(find.text('Ajouter aux mots'), findsOneWidget);
    await tester.tap(find.byType(QuestionCarte));
    await tester.pumpAndSettle();
    await tester.longPress(find.textContaining('Jamais', findRichText: true).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajouter aux mots'));
    await attendreBase(tester);
    expect(ajouts, ['Jamais']);
  });
}
