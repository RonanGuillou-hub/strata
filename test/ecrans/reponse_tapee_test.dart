// US-53, US-54 : la phrase à trous, la dictée et la phrase à reconstruire en séance (maquette validée, variante A). La voix d'Android est simulée.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/donnees/voix.dart';
import 'package:strata/ecrans/seance.dart';
import 'package:strata/ecrans/seance_revue.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  final maintenant = DateTime(2026, 12, 11, 9);
  const canal = MethodChannel('strata/voix');
  late Database base;
  late DepotSeances depot;
  late Cours cours;
  late List<String> lus;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotSeances(base, horloge: () => maintenant);
    final depotCours = DepotCours(base);
    cours = await depotCours.reglerLangueApprise((await depotCours.creer(nom: 'Anglais')).id, 'en');
    lus = [];
    languesSansVoix.clear();
  });
  tearDown(() async {
    languesSansVoix.clear();
    await base.close();
  });

  void voix(WidgetTester tester, {bool presente = true}) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (appel) async {
      if (appel.method == 'lire') lus.add((appel.arguments as Map)['texte'] as String);
      return switch (appel.method) {
        'disponible' => presente,
        'lire' => true,
        _ => null,
      };
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, null));
  }

  /// Le mot « to wear », accepté : sa carte de base et ses deux exercices.
  Future<int> mot() async {
    final module = (await DepotModules(base).creer(coursId: cours.id, nom: 'Semaine 1')).id;
    final m = await DepotMots(base).ajouter(module, 'to wear');
    final generations = DepotGenerations(base);
    await generations.terminer(
      await generations.commencer(moduleId: module, serviceIa: 'claude', sujet: 'mot'),
      serviceIa: 'claude',
      cartes: [
        CarteGeneree(
          motId: m.id,
          type: 'reconnaissance',
          question: 'to wear',
          reponse: 'porter\nShe wears a red hat.\n« Elle porte un chapeau rouge. »',
          palier: 'simple',
          propositions: null,
          eclaircissement: 'L’éclaircissement.',
        ),
      ],
    );
    final verification = DepotVerification(base);
    for (final c in await verification.cartes(module)) {
      await verification.accepter(c.id);
    }
    await verification.valider(module);
    return module;
  }

  Future<int> idExercice(String type) async =>
      (await base.rawQuery('SELECT carte_id FROM carte JOIN type_carte t USING (type_carte_id) WHERE t.code = ?', [
            type,
          ])).single['carte_id']!
          as int;

  Future<void> seance(WidgetTester tester, List<String> types, {AjouterMot? ajouterMot}) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final ouverte = await tester.runAsync(() async {
      await mot();
      final ids = [for (final t in types) await idExercice(t)];
      await base.insert('seance', {
        'cours_id': cours.id,
        'date_jour': '2026-12-11',
        'nb_cartes_prevues': ids.length,
        'serie': '$ids',
      });
      return depot.seanceDuJour(cours.id);
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranSeance(cours: cours, depot: depot, seance: ouverte!, ajouterMot: ajouterMot),
      ),
    );
    await attendreBase(tester);
  }

  final champ = find.byType(TextField);
  FilledButton verifier(WidgetTester t) => t.widget<FilledButton>(
    find.ancestor(of: find.text('Vérifier'), matching: find.byWidgetPredicate((w) => w is FilledButton)),
  );

  Future<void> repondre(WidgetTester tester, String texte) async {
    await tester.enterText(champ, texte);
    await tester.pump();
    await tester.tap(find.text('Vérifier'));
    await attendreBase(tester);
  }

  testWidgets('US-53 CA-1 : la phrase à trous, son champ dans la phrase, sous sa traduction', (tester) async {
    voix(tester);
    await seance(tester, ['phrase_a_trous']);
    expect(find.text('Phrase à trous'), findsOneWidget);
    expect(find.text('Elle porte un chapeau rouge.'), findsOneWidget);
    expect(champ, findsOneWidget);
    final t = tester.widget<TextField>(champ);
    expect(
      (t.autofocus, t.autocorrect, t.enableSuggestions, t.textInputAction),
      (true, false, false, TextInputAction.done),
    );
    expect(find.byTooltip('Écouter'), findsNothing, reason: 'le son donnerait la réponse');
    expect(verifier(tester).onPressed, isNull, reason: 'rien de tapé');
    await repondre(tester, ' Wears ');
    expect(find.textContaining('Juste : elle reviendra'), findsOneWidget);
    expect(champ, findsNothing);
    expect(find.text('Compter juste'), findsNothing);
    expect(find.text('L’éclaircissement.'), findsOneWidget);
    await tester.tap(find.byTooltip('Écouter'));
    await tester.pumpAndSettle();
    expect(lus, ['She wears a red hat.']);
    expect(find.text('Terminer'), findsOneWidget);
  });

  testWidgets('US-53 CA-1 : la touche ✓ du clavier vérifie ; un champ vide ne répond pas', (tester) async {
    await seance(tester, ['phrase_a_trous']);
    await tester.showKeyboard(champ);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await attendreBase(tester);
    expect(champ, findsOneWidget);
    await tester.enterText(champ, 'wears');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await attendreBase(tester);
    expect(find.textContaining('Juste :'), findsOneWidget);
  });

  testWidgets('US-53 CA-4 : une réponse refusée montre la différence ; « Compter juste » une seule fois', (
    tester,
  ) async {
    voix(tester);
    await seance(tester, ['dictee', 'phrase_a_trous']);
    await repondre(tester, 'She wear a red hat');
    expect(find.text('Votre réponse'), findsOneWidget);
    expect(find.text('Bonne réponse'), findsOneWidget);
    final marques = <String, TextDecoration?>{};
    for (final r in tester.widgetList<RichText>(find.byType(RichText))) {
      r.text.visitChildren((s) {
        if (s is TextSpan && s.text != null && s.style?.decoration != null) marques[s.text!] = s.style!.decoration;
        return true;
      });
    }
    expect((marques['wear'], marques['wears']), (TextDecoration.lineThrough, TextDecoration.underline));
    expect(find.text('0 juste · 1 fausse'), findsOneWidget);
    await tester.ensureVisible(find.text('Compter juste'));
    await tester.tap(find.text('Compter juste'));
    await attendreBase(tester);
    expect(find.text('Compter juste'), findsNothing);
    expect(find.textContaining('Comptée juste : elle reviendra'), findsOneWidget);
    expect(find.text('1 juste · 0 fausse'), findsOneWidget);
    expect([for (final r in await base.query('revision')) r['resultat']], ['bien']);
    await tester.tap(find.text('Suivante'));
    await tester.pumpAndSettle();
    expect(find.text('Phrase à trous'), findsOneWidget);
    expect(tester.widget<TextField>(champ).controller!.text, isEmpty);
  });

  testWidgets('US-53 CA-2 : la dictée se lit seule une fois, se réécoute, et donne sa traduction après', (
    tester,
  ) async {
    voix(tester);
    await seance(tester, ['dictee']);
    expect(find.text('Écrivez ce que vous entendez.'), findsOneWidget);
    expect(lus, ['She wears a red hat.']);
    expect(find.text('Elle porte un chapeau rouge.'), findsNothing);
    await tester.tap(find.text('Réécouter'));
    await tester.pump();
    expect(lus, hasLength(2));
    await repondre(tester, 'she wears a red hat');
    expect(find.textContaining('Juste :'), findsOneWidget);
    expect(find.text('Elle porte un chapeau rouge.'), findsOneWidget);
  });

  test('US-53 CA-2 : sans voix pour la langue, la dictée n’est ni proposée ni attendue', () async {
    await mot();
    await base.update(
      'carte',
      {
        'etat_memorisation': 'revision',
        'stabilite': 60.0,
        'difficulte': 5.0,
        'date_revision': '2026-11-01T08:00:00.000Z',
        'date_echeance': '2027-02-01T08:00:00.000Z',
      },
      where: 'carte_id != ?',
      whereArgs: [await idExercice('dictee')],
    );
    final dictee = await idExercice('dictee');
    Future<List<int>> serie() async => [for (final c in (await depot.serieDuJour(cours.id)).cartes) c.id];
    expect(await serie(), [dictee]);
    languesSansVoix.add('en');
    expect(await serie(), isEmpty);
    final r = (await retentionsDe(base, cours.id)).values.single;
    expect(r.retenu, r.total);
  });

  testWidgets('US-53 CA-6 : au-dessus du clavier, la phrase et « Vérifier » restent visibles', (tester) async {
    await seance(tester, ['phrase_a_trous']);
    tester.view.viewInsets = const FakeViewPadding(bottom: 320 * 3);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('Vérifier')).bottom, lessThanOrEqualTo(891 - 320));
    expect(tester.getRect(champ).bottom, lessThan(tester.getRect(find.byKey(const ValueKey('barre-seance'))).top));
    expect(tester.takeException(), isNull);
  });

  testWidgets('US-53 CA-6 : « Pause » ferme le clavier ; « Continuer » le rouvre, sans perdre ce qui est tapé', (
    tester,
  ) async {
    await seance(tester, ['phrase_a_trous']);
    await tester.enterText(champ, 'we');
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect(find.text('Faire une pause ?'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    expect(tester.widget<TextField>(champ).controller!.text, 'we');
    // La pause choisie, le clavier ne se rouvre pas pendant que la séance se ferme.
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    tester.testTextInput.log.clear();
    await tester.tap(find.text('Pause').last);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.log.where((a) => a.method == 'TextInput.show'), isEmpty);
  });

  testWidgets('US-53 CA-7 : le lecteur d’écran lit le champ avec la phrase', (tester) async {
    final semantique = tester.ensureSemantics();
    await seance(tester, ['phrase_a_trous']);
    expect(find.bySemanticsLabel(RegExp('She mot manquant a red hat')), findsOneWidget);
    semantique.dispose();
  });

  testWidgets('US-53 CA-4 : une réponse tapée se revoit dans la séance passée', (tester) async {
    await seance(tester, ['phrase_a_trous']);
    await repondre(tester, 'wear');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranSeanceRevue(
          depot: DepotSeances(base, horloge: () => DateTime(2026, 12, 12, 9)),
          jour: DateTime(2026, 12, 11),
          coursId: cours.id,
          nomCours: 'Anglais',
        ),
      ),
    );
    await attendreBase(tester);
    expect(find.text('Votre réponse : wear'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ligne-revue-1')));
    await tester.pumpAndSettle();
    expect(find.text('Bonne réponse'), findsOneWidget);
    expect(find.text('Compter juste'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  /// Touche la première étiquette encore à placer qui porte [mot].
  Future<void> placer(WidgetTester tester, List<String> mots) async {
    for (final mot in mots) {
      await tester.tap(
        find
            .ancestor(
              of: find.text(mot),
              matching: find.byWidgetPredicate(
                (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('etiquette-'),
              ),
            )
            .first,
      );
      await tester.pump();
    }
  }

  final bons = ['she', 'wears', 'a', 'red', 'hat'];

  testWidgets('US-54 CA-1 : la traduction, et dessous les mots mélangés, sans majuscule ni point', (tester) async {
    voix(tester);
    await seance(tester, ['phrase_a_reconstruire']);
    expect(find.text('Phrase à reconstruire'), findsOneWidget);
    expect(find.text('Elle porte un chapeau rouge.'), findsOneWidget);
    final mots = [
      for (var i = 0; i < 5; i++)
        tester
            .widget<Text>(find.descendant(of: find.byKey(ValueKey('etiquette-$i')), matching: find.byType(Text)))
            .data!,
    ];
    expect(mots, unorderedEquals(bons));
    expect(mots, isNot(bons), reason: 'mélangés');
    expect(tester.getSize(find.byKey(const ValueKey('etiquette-0'))).height, greaterThanOrEqualTo(48));
    expect(champ, findsNothing);
    expect(find.byTooltip('Écouter'), findsNothing, reason: 'le son donnerait la réponse');
    expect(find.text('Réécouter'), findsNothing);
    expect(lus, isEmpty);
  });

  testWidgets('US-54 CA-2 : une étiquette touchée monte à la suite ; touchée dans la réponse, elle redescend', (
    tester,
  ) async {
    await seance(tester, ['phrase_a_reconstruire']);
    Finder placee() => find.byWidgetPredicate(
      (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('placee-'),
    );
    final place = tester.getTopLeft(find.byKey(const ValueKey('etiquette-4')));
    await placer(tester, ['she', 'wears']);
    expect(placee(), findsNWidgets(2));
    expect(tester.getTopLeft(placee().at(0)).dx, lessThan(tester.getTopLeft(placee().at(1)).dx));
    expect(tester.getTopLeft(find.byKey(const ValueKey('etiquette-4'))), place, reason: 'rien ne bouge dessous');
    await tester.tap(placee().first);
    await tester.pump();
    expect(placee(), findsOneWidget);
    expect(find.descendant(of: placee(), matching: find.text('wears')), findsOneWidget);
  });

  testWidgets('US-54 CA-3 : « Vérifier » attend la dernière étiquette ; l’ordre de la phrase est juste', (
    tester,
  ) async {
    voix(tester);
    await seance(tester, ['phrase_a_reconstruire']);
    await placer(tester, bons.take(4).toList());
    expect(verifier(tester).onPressed, isNull);
    await placer(tester, ['hat']);
    await tester.tap(find.text('Vérifier'));
    await attendreBase(tester);
    expect(find.text('Compter juste'), findsNothing);
    await tester.tap(find.byTooltip('Écouter'));
    await tester.pumpAndSettle();
    expect(lus, ['She wears a red hat.']);
  });

  testWidgets('US-54 CA-4 : fausse, les mots à déplacer sont marqués, et « Compter juste » une fois', (tester) async {
    await seance(tester, ['phrase_a_reconstruire', 'phrase_a_trous']);
    await placer(tester, ['hat', 'she', 'wears', 'a', 'red']);
    await tester.tap(find.text('Vérifier'));
    await attendreBase(tester);
    expect(find.byIcon(Icons.swap_horiz), findsOneWidget, reason: 'pas la couleur seule');
    expect(find.text('Bonne réponse'), findsOneWidget);
    expect(find.text('She wears a red hat.'), findsOneWidget);
    expect(find.text('0 juste · 1 fausse'), findsOneWidget);
    await tester.ensureVisible(find.text('Compter juste'));
    await tester.tap(find.text('Compter juste'));
    await attendreBase(tester);
    expect(find.text('Compter juste'), findsNothing);
    expect(find.text('1 juste · 0 fausse'), findsOneWidget);
    await tester.tap(find.text('Suivante'));
    await tester.pumpAndSettle();
    expect(find.text('Phrase à trous'), findsOneWidget);
  });

  testWidgets('US-54 CA-5 : notée comme un QCM, annoncée dans la notification, et revue dans la séance passée', (
    tester,
  ) async {
    await seance(tester, ['phrase_a_reconstruire']);
    await placer(tester, bons);
    await tester.tap(find.text('Vérifier'));
    await attendreBase(tester);
    expect(find.textContaining('Juste : elle reviendra'), findsOneWidget);
    final r = (await base.query('revision')).single;
    expect((r['resultat'], r['reponse_choisie']), ('bien', 'she wears a red hat'));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranSeanceRevue(
          depot: DepotSeances(base, horloge: () => DateTime(2026, 12, 12, 9)),
          jour: DateTime(2026, 12, 11),
          coursId: cours.id,
          nomCours: 'Anglais',
        ),
      ),
    );
    await attendreBase(tester);
    expect(find.text('Votre réponse : she wears a red hat'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ligne-revue-1')));
    await tester.pumpAndSettle();
    expect(find.text('VOTRE PHRASE'), findsOneWidget);
    expect(find.byIcon(Icons.swap_horiz), findsNothing);
    expect(find.text('MOTS À PLACER'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('US-54 CA-6 : le lecteur d’écran dit chaque étiquette avec sa place, et relit la réponse', (
    tester,
  ) async {
    final semantique = tester.ensureSemantics();
    await seance(tester, ['phrase_a_reconstruire']);
    expect(find.bySemanticsLabel('wears, à placer'), findsOneWidget);
    expect(find.bySemanticsLabel('Votre phrase, vide'), findsOneWidget);
    await placer(tester, ['she', 'wears']);
    expect(find.bySemanticsLabel('wears, à placer'), findsNothing);
    expect(find.bySemanticsLabel('wears, placé en 2'), findsOneWidget);
    expect(find.bySemanticsLabel('Votre phrase : she wears'), findsOneWidget);
    semantique.dispose();
  });

  group('US-76 : ajouter un mot de la correction d’un exercice', () {
    late List<String> ajouts;
    Future<String?> ajouter(BuildContext context, String mot, String? phrase) async {
      ajouts.add(mot);
      return null;
    }

    setUp(() => ajouts = []);

    /// Un appui long sur le premier mot du texte : au milieu, il pourrait tomber sur une espace.
    Future<void> appuyerLongtemps(WidgetTester tester, Finder texte) async {
      await tester.ensureVisible(texte.first);
      await tester.longPressAt(tester.getTopLeft(texte.first) + const Offset(12, 10));
      await tester.pumpAndSettle();
    }

    testWidgets('US-76 CA-1 : la bonne réponse d’une phrase à trous manquée se sélectionne', (tester) async {
      await seance(tester, ['phrase_a_trous'], ajouterMot: ajouter);
      await repondre(tester, 'wear');
      await appuyerLongtemps(tester, find.textContaining('red hat', findRichText: true).last);
      expect(find.text('Ajouter aux mots'), findsOneWidget);
      await tester.tap(find.text('Ajouter aux mots'));
      await attendreBase(tester);
      expect(ajouts, hasLength(1));
    });

    testWidgets('US-76 CA-1 : la phrase d’une phrase à trous réussie se sélectionne', (tester) async {
      await seance(tester, ['phrase_a_trous'], ajouterMot: ajouter);
      await repondre(tester, 'wears');
      await appuyerLongtemps(tester, find.textContaining('red hat', findRichText: true));
      expect(find.text('Ajouter aux mots'), findsOneWidget);
    });

    testWidgets('US-76 CA-1 : la bonne réponse d’une phrase à reconstruire se sélectionne', (tester) async {
      await seance(tester, ['phrase_a_reconstruire'], ajouterMot: ajouter);
      await placer(tester, ['hat', 'she', 'wears', 'a', 'red']);
      await tester.tap(find.text('Vérifier'));
      await attendreBase(tester);
      await appuyerLongtemps(tester, find.text('She wears a red hat.'));
      expect(find.text('Ajouter aux mots'), findsOneWidget);
    });
  });
}
