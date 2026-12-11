// US-51 CA-4 : vérifier les cartes de nouveaux mots dans un module déjà validé, côté données. Base en mémoire.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/depot_verification.dart';

import '../aides/cours_revisable.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotVerification verification;
  late int coursId;
  late int module;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    verification = DepotVerification(base);
    final depot = DepotCours(base);
    coursId = (await depot.reglerLangueApprise((await depot.creer(nom: 'Anglais')).id, 'en')).id;
    module = await creerModuleValide(base, coursId, 'Semaine 1');
  });
  tearDown(() => base.close());

  /// Les cartes d'un nouveau mot, générées dans le module validé ; rend l'identifiant de la génération.
  Future<int> genererMot(String mot) async {
    final m = await DepotMots(base).ajouter(module, mot);
    final depot = DepotGenerations(base);
    final g = await depot.commencer(moduleId: module, serviceIa: 'claude', sujet: 'mot');
    await depot.terminer(
      g,
      serviceIa: 'claude-sonnet-5-5',
      cartes: [
        for (final type in ['reconnaissance', 'definition'])
          CarteGeneree(
            motId: m.id,
            type: type,
            question: '$mot ?',
            reponse: 'r',
            palier: 'simple',
            propositions: null,
            eclaircissement: 'e',
          ),
      ],
    );
    return g;
  }

  Future<List<int>> aVerifier() async => [
    for (final l in await base.query(
      'carte',
      where: "module_id = ? AND decision = 'a_verifier'",
      whereArgs: [module],
      orderBy: 'carte_id',
    ))
      l['carte_id']! as int,
  ];

  test(
    'US-51 CA-4 : le module reste validé ; une carte acceptée entre en révision, la ligne dit « à vérifier »',
    () async {
      final g = await genererMot('bank');
      var m = (await DepotModules(base).lister(coursId)).single;
      expect((m.etatPreparation, m.nbAVerifier), (EtatPreparation.valide, 2));
      expect(await verification.premiereGenerationAVerifier(module), g);
      final [premiere, seconde] = await aVerifier();
      await verification.accepter(premiere);
      await verification.rejeter(seconde, 'fausse');
      m = (await DepotModules(base).lister(coursId)).single;
      expect((m.etatPreparation, m.nbAVerifier, m.nbCartes), (EtatPreparation.valide, 0, 4), reason: '3 + 1 acceptée');
      await expectLater(verification.valider(module), throwsA(isA<DecisionImpossible>()));
      await expectLater(verification.accepter(seconde, changer: true), throwsA(isA<DecisionImpossible>()));
    },
  );

  test('US-51 CA-4 : le compte ne porte que sur les nouvelles cartes ; « Annuler » ne remonte pas plus loin', () async {
    final g = await genererMot('bank');
    var a = await verification.avancement(module, depuis: g);
    expect((a.total, a.verifiees, a.apports), (2, 0, true));
    final [premiere, _] = await aVerifier();
    await verification.accepter(premiere);
    a = await verification.avancement(module, depuis: g);
    expect((a.total, a.acceptees), (2, 1));
    expect(await verification.annulerDerniere(module, depuis: g), premiere);
    await expectLater(verification.annulerDerniere(module, depuis: g), throwsA(isA<DecisionImpossible>()));
    await expectLater(
      verification.annulerDerniere(module),
      throwsA(isA<DecisionImpossible>()),
      reason: 'cartes validées',
    );
  });

  test('US-51 CA-2 : la carte d’un mot n’a pas de section d’origine, qui en donnerait la réponse', () async {
    await genererMot('bank');
    final [premiere, _] = await aVerifier();
    expect((await verification.carte(premiere))!.section, isNull);
    expect((await DepotSeances(base).cartes([premiere])).single.section, isNull);
  });
}
