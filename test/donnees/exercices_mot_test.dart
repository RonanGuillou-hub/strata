// US-53 : les exercices des mots dans la base, leur réponse tapée et « Compter juste ».
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/donnees/voix.dart';
import 'package:strata/regles/repetition_espacee.dart' show RepetitionEspacee;

import '../aides/cours_revisable.dart';

const reponses = {
  'reconnaissance': 'porter\nShe wears a red hat.\n« Elle porte un chapeau rouge. »',
  'sens': 'to wear',
  'definition': 'to wear\nto have clothes on\nHe wore a tie yesterday.\n« Il portait une cravate hier. »',
  'formes': 'wore, worn\nI have worn it twice.\n« Je l’ai porté deux fois. »',
};

void main() {
  sqfliteFfiInit();
  var maintenant = DateTime(2026, 12, 11, 9);
  late Database base;
  late DepotVerification verification;
  late DepotSeances seances;
  late DepotCours depotCours;
  late int cours;
  late int module;

  Future<void> preparer(Database b) async {
    base = b;
    maintenant = DateTime(2026, 12, 11, 9);
    verification = DepotVerification(base);
    seances = DepotSeances(base, horloge: () => maintenant, fsrs: RepetitionEspacee(flou: false));
    depotCours = DepotCours(base);
    cours = (await depotCours.reglerLangueApprise((await depotCours.creer(nom: 'Anglais')).id, 'en')).id;
    module = await creerModuleValide(base, cours, 'Semaine 1');
  }

  setUp(() async => preparer(await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath)));
  tearDown(() => base.close());

  /// Génère les cartes d'un mot dans le module ; rend leurs identifiants, dans l'ordre des [types].
  Future<List<int>> generer({
    String mot = 'to wear',
    String? sens,
    List<String> types = const ['reconnaissance', 'definition'],
  }) async {
    final m = await DepotMots(base).ajouter(module, mot, sens: sens);
    final depot = DepotGenerations(base);
    await depot.terminer(
      await depot.commencer(moduleId: module, serviceIa: 'claude', sujet: 'mot'),
      serviceIa: 'claude',
      cartes: [
        for (final type in types)
          CarteGeneree(
            motId: m.id,
            type: type,
            question: '$mot $type',
            reponse: reponses[type]!,
            palier: 'simple',
            propositions: type == 'sens' ? ['to wear', 'a', 'b', 'c'] : null,
            eclaircissement: 'éclaircissement $type',
          ),
      ],
    );
    return [
      for (final l in await base.query('carte', where: 'ressource_id = ?', whereArgs: [m.id], orderBy: 'carte_id'))
        l['carte_id']! as int,
    ];
  }

  Future<List<Map<String, Object?>>> exercices() => base.rawQuery(
    "SELECT c.*, t.code FROM carte c JOIN type_carte t USING (type_carte_id) WHERE c.origine = 'exercice' ORDER BY t.echelon",
  );

  Future<void> accepter(List<int> ids) async {
    for (final id in ids) {
      await verification.accepter(id);
    }
  }

  test('US-53 CA-8 : la dernière carte d’un mot acceptée, ses exercices sont prêts, sans rien à vérifier', () async {
    final ids = await generer(types: ['reconnaissance', 'definition', 'formes']);
    await accepter(ids.take(2).toList());
    expect(await exercices(), isEmpty, reason: 'une carte reste à vérifier');
    await accepter([ids.last]);
    final e = await exercices();
    expect([for (final l in e) l['code']], ['phrase_a_trous', 'phrase_a_reconstruire', 'dictee']);
    expect(
      (e[0]['question'], e[0]['phrase'], e[0]['reponse'], e[0]['eclaircissement']),
      ('Il portait une cravate hier.', 'He ___ a tie yesterday.', 'wore', 'éclaircissement definition'),
    );
    expect(
      (e[2]['question'], e[2]['phrase'], e[2]['reponse']),
      ('Elle porte un chapeau rouge.', null, 'She wears a red hat.'),
    );
    for (final l in e) {
      expect((l['decision'], l['generation_id'], l['ressource_id'] != null), ('acceptee', null, true));
    }
    expect((await verification.premiereGenerationAVerifier(module)), isNull);
  });

  test(
    'US-53 CA-8 : un exercice par type coché, une seule fois ; cocher plus tard vaut pour les mots acceptés',
    () async {
      await depotCours.enregistrerReglages(
        cours,
        (await depotCours.lire(cours)).copie(typesChoisis: () => ['reconnaissance', 'definition']),
      );
      await accepter(await generer());
      expect(await exercices(), isEmpty);
      await DepotMots(base).reglerTypes(module, ['reconnaissance', 'dictee']);
      expect([for (final l in await exercices()) l['code']], ['dictee']);
      await DepotMots(base).reglerTypes(module, null);
      await depotCours.enregistrerReglages(cours, (await depotCours.lire(cours)).copie(typesChoisis: () => null));
      expect(await exercices(), hasLength(3));
    },
  );

  test('US-53 CA-9 : sans phrase exemple, ou sans le mot dedans, pas d’exercice', () async {
    await accepter(await generer(types: ['sens']));
    expect(await exercices(), isEmpty);
    await accepter(await generer(mot: 'to put on', types: ['reconnaissance']));
    expect(
      [for (final l in await exercices()) l['code']],
      ['phrase_a_reconstruire', 'dictee'],
      reason: '« put on » n’est pas dans la phrase',
    );
  });

  test('US-53 CA-8 : les exercices suivent l’échelle, hors du plafond du module et de la fiabilité', () async {
    await accepter(await generer(types: ['reconnaissance', 'definition', 'formes']));
    final liste = [
      for (final c in await verification.cartes(module))
        if (c.mot != null) c,
    ];
    expect(
      {for (final c in liste) c.type: c.echelon!.rang},
      {'reconnaissance': 1, 'definition': 2, 'formes': 3, 'phrase_a_trous': 4, 'phrase_a_reconstruire': 5, 'dictee': 6},
    );
    expect((await depotCours.lire(cours)).cartesParMot, 3);
    expect((await depotCours.lire(cours)).typesCarte, hasLength(7));
    expect((await DepotMots(base).cartesParMot(module)), 3);
  });

  test('US-53 CA-10 : à la mise à jour, les mots déjà acceptés reçoivent leurs exercices, sans rien perdre', () async {
    await base.close();
    final dossier = Directory.systemTemp.createTempSync('strata_exercices_');
    addTearDown(() => dossier.deleteSync(recursive: true));
    final chemin = p.join(dossier.path, 'strata.db');
    final v24 = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: chemin);
    await preparer(v24);
    await accepter(await generer(types: ['reconnaissance', 'definition', 'formes']));
    await base.update('carte', {'etat_memorisation': 'revision', 'stabilite': 9.5}, where: 'carte_id = 1');
    await base.delete('carte', where: "origine = 'exercice'");
    final s = await base.insert('seance', {'cours_id': cours, 'date_jour': '2026-12-10', 'nb_cartes_prevues': 1});
    await base.insert('revision', {'carte_id': 1, 'seance_id': s, 'resultat': 'bien', 'duree_secondes': 3});
    final avant = await base.query('carte', orderBy: 'carte_id');
    // Une base de la version 23 : mêmes colonnes, sans la phrase ni les types d'exercice.
    await base.execute('PRAGMA foreign_keys = OFF');
    await base.execute('ALTER TABLE carte DROP COLUMN phrase');
    await base.delete('type_carte', where: "code IN ('phrase_a_trous', 'phrase_a_reconstruire', 'dictee')");
    await base.execute('PRAGMA user_version = 23');
    await base.close();
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: chemin);
    expect(await base.getVersion(), versionSchema);
    expect([for (final l in await exercices()) l['code']], ['phrase_a_trous', 'phrase_a_reconstruire', 'dictee']);
    final apres = await base.query('carte', where: "origine <> 'exercice'", orderBy: 'carte_id');
    expect(apres, avant);
    expect((await base.query('revision')).single['carte_id'], 1);
    expect(await base.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    await base.close();
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: chemin);
    expect(await exercices(), hasLength(3), reason: 'une seule fois');
  });

  Future<void> alterner(bool oui) async =>
      depotCours.enregistrerReglages(cours, (await depotCours.lire(cours)).copie(alternerTypes: oui));

  test('US-64 CA-2 : les types alternés, un mot n’a qu’un exercice, l’autre au mot suivant', () async {
    await alterner(true);
    for (final mot in ['to wear', 'to wear 2', 'to wear 3', 'to wear 4']) {
      await accepter(await generer(sens: mot));
    }
    final parMot = <Object?, List<Object?>>{};
    for (final l in await exercices()) {
      (parMot[l['ressource_id']] ??= []).add(l['code']);
    }
    expect(parMot, hasLength(4));
    expect(parMot.values.every((l) => l.length == 1), isTrue);
    expect({for (final l in parMot.values) l.single}, {'phrase_a_trous', 'phrase_a_reconstruire', 'dictee'});
    expect((await depotCours.lire(cours)).cartesParMot, 2);
  });

  test('US-64 CA-3 : l’exercice impossible laisse la place à l’autre', () async {
    await depotCours.enregistrerReglages(
      cours,
      (await depotCours.lire(cours))
          .copie(alternerTypes: true, typesChoisis: () => ['reconnaissance', 'phrase_a_trous', 'dictee']),
    );
    for (var i = 0; i < 2; i++) {
      await accepter(await generer(mot: 'to put on', sens: '$i', types: ['reconnaissance']));
    }
    expect([for (final l in await exercices()) l['code']], ['dictee', 'dictee']);
    languesSansVoix.add('en');
    addTearDown(languesSansVoix.clear);
    for (var i = 2; i < 4; i++) {
      await accepter(await generer(sens: '$i'));
    }
    expect([for (final l in await exercices()) l['code']].where((c) => c == 'phrase_a_trous'), hasLength(2));
  });

  test('US-64 CA-5 : un mot déjà prêt garde ses exercices quand l’alternance commence', () async {
    await accepter(await generer());
    expect(await exercices(), hasLength(3));
    await alterner(true);
    expect(await exercices(), hasLength(3));
    expect((await depotCours.lire(cours)).alternerTypes, isTrue);
  });

  /// Une séance dont la série ne contient que la phrase à trous du mot.
  Future<(int, CarteDeSeance)> seance() async {
    await accepter(await generer());
    final id = (await exercices()).first['carte_id']! as int;
    final s = await base.insert('seance', {
      'cours_id': cours,
      'date_jour': '2026-12-11',
      'nb_cartes_prevues': 1,
      'serie': '[$id]',
    });
    return (s, (await seances.cartes([id])).single);
  }

  test('US-53 CA-5 : une réponse tapée est notée comme un QCM, et gardée', () async {
    final (s, carte) = await seance();
    expect((carte.saisie, carte.dictee, carte.ouverte, carte.phrase), (true, false, false, 'She ___ a red hat.'));
    final v = await seances.repondreSaisie(
      seanceId: s,
      carte: carte,
      saisie: 'wears',
      juste: true,
      duree: const Duration(seconds: 9),
    );
    expect(v.juste, isTrue);
    final r = (await base.query('revision')).single;
    expect((r['resultat'], r['reponse_choisie'], r['duree_secondes']), ('bien', 'wears', 9));
    final poids = await base.query('type_carte', where: "code = 'phrase_a_trous'");
    expect((poids.single['poids'], poids.single['juge_par']), (2, 'application'));
  });

  test('US-53 CA-4 : « Compter juste » remplace la réponse fausse par une juste, une seule fois', () async {
    final (s, carte) = await seance();
    Future<Verdict?> rattraper() =>
        seances.compterJuste(seanceId: s, carte: carte, saisie: 'weers', duree: const Duration(seconds: 5));
    expect(await rattraper(), isNull, reason: 'rien à rattraper');
    await base.update(
      'carte',
      {
        'etat_memorisation': 'revision',
        'stabilite': 12.0,
        'difficulte': 5.0,
        'date_revision': DateTime(2026, 12, 1).toUtc().toIso8601String(),
        'date_echeance': DateTime(2026, 12, 11).toUtc().toIso8601String(),
      },
      where: 'carte_id = ?',
      whereArgs: [carte.id],
    );
    final faux = await seances.repondreSaisie(
      seanceId: s,
      carte: carte,
      saisie: 'weers',
      juste: false,
      duree: const Duration(seconds: 5),
    );
    expect(faux.juste, isFalse);
    final juste = await rattraper();
    expect(juste!.juste, isTrue);
    expect(
      juste.echeance.isAfter(maintenant.add(const Duration(days: 10))),
      isTrue,
      reason: 'mémoire d’avant l’erreur',
    );
    expect([for (final r in await base.query('revision')) r['resultat']], ['bien']);
    expect((await base.query('seance')).single['nb_cartes_revisees'], 1);
    expect(await rattraper(), isNull);
  });

  Future<List<String>> codes() async => [for (final l in await exercices()) l['code']! as String];

  test('US-54 CA-7 : la phrase à reconstruire garde la phrase entière et sa traduction', () async {
    await accepter(await generer(types: ['reconnaissance', 'definition', 'formes']));
    final e = (await exercices()).singleWhere((l) => l['code'] == 'phrase_a_reconstruire');
    expect(
      (e['question'], e['phrase'], e['reponse'], e['decision']),
      ('Je l’ai porté deux fois.', null, 'I have worn it twice.', 'acceptee'),
    );
    final carte = (await seances.cartes([e['carte_id']! as int])).single;
    expect((carte.aReconstruire, carte.saisie, carte.ouverte, carte.qcm), (true, false, false, false));
    final type = (await base.query('type_carte', where: "code = 'phrase_a_reconstruire'")).single;
    expect((type['forme_reponse'], type['echelon'], type['poids']), ('ordre', 6, 2));
  });

  test('US-54 CA-7 : ni phrase de moins de quatre mots, ni de plus de douze', () async {
    Future<void> mot(String phrase) async {
      await base.delete('carte', where: 'module_id = ? AND ressource_id IS NOT NULL', whereArgs: [module]);
      await base.update('carte', {'decision': 'acceptee'});
      final m = await DepotMots(base).ajouter(module, 'to wear', sens: phrase);
      final depot = DepotGenerations(base);
      await depot.terminer(
        await depot.commencer(moduleId: module, serviceIa: 'claude', sujet: 'mot'),
        serviceIa: 'claude',
        cartes: [
          CarteGeneree(
            motId: m.id,
            type: 'reconnaissance',
            question: 'to wear',
            reponse: 'porter\n$phrase\n« Traduction. »',
            palier: 'simple',
            propositions: null,
            eclaircissement: '',
          ),
        ],
      );
      final ids = await base.query('carte', where: 'ressource_id = ?', whereArgs: [m.id]);
      await accepter([ids.single['carte_id']! as int]);
    }

    await mot('She wears hats.');
    expect(await codes(), isNot(contains('phrase_a_reconstruire')));
    await mot('She wears red hats.');
    expect(await codes(), contains('phrase_a_reconstruire'));
    await mot('She wears a b c d e f g h i j.');
    expect(await codes(), contains('phrase_a_reconstruire'), reason: 'douze mots');
    await mot('She wears a b c d e f g h i j k.');
    expect(await codes(), isNot(contains('phrase_a_reconstruire')), reason: 'treize mots');
  });

  test('US-54 CA-7 : à la mise à jour, les mots déjà acceptés reçoivent leur phrase à reconstruire', () async {
    await base.close();
    final dossier = Directory.systemTemp.createTempSync('strata_ordre_');
    addTearDown(() => dossier.deleteSync(recursive: true));
    final chemin = p.join(dossier.path, 'strata.db');
    await preparer(await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: chemin));
    await accepter(await generer(types: ['reconnaissance', 'definition']));
    await base.rawDelete(
      "DELETE FROM carte WHERE type_carte_id = (SELECT type_carte_id FROM type_carte WHERE code = 'phrase_a_reconstruire')",
    );
    await base.delete('type_carte', where: "code = 'phrase_a_reconstruire'");
    await base.update('carte', {'etat_memorisation': 'revision', 'stabilite': 9.5}, where: 'carte_id = 1');
    final avant = await base.query('carte', orderBy: 'carte_id');
    await base.execute('PRAGMA user_version = 29');
    await base.close();
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: chemin);
    expect(await codes(), ['phrase_a_trous', 'phrase_a_reconstruire', 'dictee']);
    final apres = await base.query('carte', orderBy: 'carte_id');
    expect(apres.take(avant.length).toList(), avant, reason: 'rien d’autre ne change');
    await base.close();
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: chemin);
    expect(await codes(), hasLength(3), reason: 'une seule fois');
  });
}
