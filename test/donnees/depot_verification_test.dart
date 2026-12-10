// US-07 : vérifier les cartes d'un module, une par une (DepotVerification). Base en mémoire sur le PC.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_verification.dart';

import '../aides/module_genere.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotVerification depot;
  late int module;
  late int coursId;

  Future<int> moduleGenere(String nom) => creerModuleGenere(base, coursId, nom);

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotVerification(base);
    coursId = (await DepotCours(base).creer(nom: 'Python')).id;
    module = await moduleGenere('Preprocessing');
  });
  tearDown(() => base.close());

  test('US-07 CA-1 : la première carte à vérifier, en entier, avec sa section et sa ressource', () async {
    final carte = (await depot.prochaine(module))!;
    expect(carte.qcm, isTrue);
    expect(carte.question, 'À quel moment faut-il faire le train/test split ?');
    expect(carte.reponse, 'Avant toute transformation');
    expect(carte.propositions, hasLength(4));
    expect(carte.palier, 'intermediaire');
    expect(carte.palierCorrige, isNull);
    expect(carte.eclaircissement, contains('les suppressions'));
    expect(carte.section!.titre, 'Train-test splitting');
    expect(carte.section!.contenu, 'Before doing any preprocessing…');
    expect(carte.section!.fichier, '03-Preprocessing_with_sklearn.ipynb');
    expect(carte.section!.typeRessource, 'notebook');
  });

  test('US-07 CA-2 : « Accepter » enregistre la décision aussitôt, puis vient la carte suivante', () async {
    final premiere = (await depot.prochaine(module))!;
    await depot.accepter(premiere.id);
    final l = (await base.query('carte', where: 'carte_id = ?', whereArgs: [premiere.id])).single;
    expect(l['decision'], 'acceptee');
    expect(l['date_decision'], isNotNull);
    expect((await depot.prochaine(module))!.question, 'Question 2 ?');
  });

  test('US-07 CA-3 : « Rejeter » demande un des quatre motifs, et n’enregistre le rejet qu’avec lui', () async {
    expect((await depot.motifs()).map((m) => m.libelle), ['Fausse', 'Hors sujet', 'En double', 'Mal formulée']);
    final carte = (await depot.prochaine(module))!;
    await expectLater(depot.rejeter(carte.id, 'inconnu'), throwsA(isA<DecisionImpossible>()));
    expect((await depot.prochaine(module))!.id, carte.id, reason: 'sans motif valable, la carte reste à vérifier');

    await depot.rejeter(carte.id, 'hors_sujet');
    final l = (await base.rawQuery(
      'SELECT c.decision, m.code FROM carte c JOIN motif_rejet m USING (motif_rejet_id) WHERE carte_id = ?',
      [carte.id],
    )).single;
    expect((l['decision'], l['code']), ('rejetee', 'hors_sujet'));
  });

  test('US-07 CA-4 : l’avancement compte les cartes vérifiées sur le total', () async {
    expect((await depot.avancement(module)).texte, '0 carte vérifiée sur 3');
    await depot.accepter((await depot.prochaine(module))!.id);
    expect((await depot.avancement(module)).texte, '1 carte vérifiée sur 3', reason: 'sans rejet, pas de « dont »');
    await depot.rejeter((await depot.prochaine(module))!.id, 'fausse');
    final a = await depot.avancement(module);
    expect((a.verifiees, a.total, a.acceptees, a.rejetees), (2, 3, 1, 1));
    expect(a.texte, '2 cartes vérifiées sur 3, dont 1 rejetée');
    expect(a.terminee, isFalse);
  });

  test('US-07 CA-6 : une vérification reprise repart à la première carte non vérifiée, décisions gardées', () async {
    await depot.accepter((await depot.prochaine(module))!.id);
    final ailleurs = DepotVerification(base);
    expect((await ailleurs.prochaine(module))!.question, 'Question 2 ?');
    expect((await ailleurs.avancement(module)).acceptees, 1);
  });

  test('US-07 CA-4 : quand tout est vérifié, il n’y a plus de carte et l’avancement est terminé', () async {
    for (var i = 0; i < 3; i++) {
      await depot.accepter((await depot.prochaine(module))!.id);
    }
    expect(await depot.prochaine(module), isNull);
    expect((await depot.avancement(module)).terminee, isTrue);
  });

  test('US-07 CA-8 : le palier corrigé est enregistré à part, le palier proposé est gardé', () async {
    final carte = (await depot.prochaine(module))!;
    await depot.corrigerPalier(carte.id, 'simple');
    var relue = (await depot.prochaine(module))!;
    expect((relue.palier, relue.palierCorrige, relue.palierAffiche), ('intermediaire', 'simple', 'simple'));

    // Revenir au palier proposé efface la correction.
    await depot.corrigerPalier(carte.id, 'intermediaire');
    relue = (await depot.prochaine(module))!;
    expect((relue.palierCorrige, relue.palierAffiche), (null, 'intermediaire'));
    await expectLater(depot.corrigerPalier(carte.id, 'facile'), throwsA(isA<DecisionImpossible>()));
  });

  test(
    'US-07 CA-8 : le palier se corrige encore sur une carte déjà décidée, tant que le module n’est pas validé',
    () async {
      final carte = (await depot.prochaine(module))!;
      await depot.accepter(carte.id);
      await depot.corrigerPalier(carte.id, 'expert');
      final l = (await base.query('carte', where: 'carte_id = ?', whereArgs: [carte.id])).single;
      expect(l['palier_corrige'], 'expert');
    },
  );

  test('US-07 CA-5 : une carte déjà décidée ne se décide pas une seconde fois ici (US-09 le permettra)', () async {
    final carte = (await depot.prochaine(module))!;
    await depot.accepter(carte.id);
    await expectLater(depot.rejeter(carte.id, 'fausse'), throwsA(isA<DecisionImpossible>()));
    await expectLater(depot.accepter(carte.id), throwsA(isA<DecisionImpossible>()));
  });

  test('US-07 CA-2 : un module validé ne se vérifie plus (RG-20) ; ses paliers ne changent plus (RG-47)', () async {
    // Seules les cartes encore à vérifier d'un module validé, celles de nouveaux mots, se décident (US-51 CA-4).
    final carte = (await depot.prochaine(module))!;
    await depot.accepter(carte.id);
    await base.update('module', {'etat_preparation': 'valide'}, where: 'module_id = ?', whereArgs: [module]);
    await expectLater(depot.rejeter(carte.id, 'fausse', changer: true), throwsA(isA<DecisionImpossible>()));
    await expectLater(depot.corrigerPalier(carte.id, 'expert'), throwsA(isA<DecisionImpossible>()));
  });

  test('US-07 CA-4 : les cartes d’un autre module ne comptent pas dans l’avancement', () async {
    final autre = await moduleGenere('Autre');
    await depot.accepter((await depot.prochaine(autre))!.id);
    expect((await depot.avancement(module)).verifiees, 0);
  });

  test(
    'US-07 CA-13 : la liste des modules compte, pour un module généré, toutes ses cartes et celles à vérifier',
    () async {
      await depot.accepter((await depot.prochaine(module))!.id);
      final m = (await DepotModules(base).lister(coursId)).single;
      expect((m.nbCartes, m.nbCartesGenerees), (2, 3));
    },
  );

  group('US-09 : les cartes du module et leur décision', () {
    test(
      'US-09 CA-1 : toutes les cartes, dans l’ordre de la génération, avec leur décision et le motif d’un rejet',
      () async {
        final [premiere, seconde, _] = await depot.cartes(module);
        await depot.accepter(premiere.id);
        await depot.rejeter(seconde.id, 'en_double');
        final cartes = await depot.cartes(module);
        expect([for (final c in cartes) c.decision], [Decision.acceptee, Decision.rejetee, Decision.aVerifier]);
        expect([for (final c in cartes) c.motif], [null, 'En double', null]);
        expect(cartes.first.question, 'À quel moment faut-il faire le train/test split ?');
        expect((await depot.carte(seconde.id))!.decision, Decision.rejetee);
      },
    );

    test('US-09 CA-2 : une décision prise se change tant que le module n’est pas validé (RG-20)', () async {
      final carte = (await depot.prochaine(module))!;
      await depot.rejeter(carte.id, 'fausse');
      await depot.accepter(carte.id, changer: true);
      var relue = (await depot.carte(carte.id))!;
      expect([relue.decision, relue.motif], [Decision.acceptee, null], reason: 'le motif du rejet est effacé');
      await depot.rejeter(carte.id, 'hors_sujet', changer: true);
      relue = (await depot.carte(carte.id))!;
      expect([relue.decision, relue.motif], [Decision.rejetee, 'Hors sujet']);
      expect((await depot.avancement(module)).rejetees, 1);
    });

    test('US-09 CA-4 : un module validé ne change plus de décision', () async {
      final carte = (await depot.prochaine(module))!;
      await depot.accepter(carte.id);
      await base.update('module', {'etat_preparation': 'valide'}, where: 'module_id = ?', whereArgs: [module]);
      await expectLater(depot.rejeter(carte.id, 'fausse', changer: true), throwsA(isA<DecisionImpossible>()));
    });
  });
}
