// US-08 : annuler la dernière décision (DepotVerification.annulerDerniere).
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_verification.dart';

import '../aides/module_genere.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotVerification depot;
  late int module;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotVerification(base);
    final coursId = (await DepotCours(base).creer(nom: 'Python')).id;
    module = await creerModuleGenere(base, coursId, 'Preprocessing');
  });
  tearDown(() => base.close());

  Future<Map<String, Object?>> ligne(int id) async =>
      (await base.query('carte', where: 'carte_id = ?', whereArgs: [id])).single;

  test('US-08 CA-1 : la dernière décision annulée, la carte revient à vérifier et l’avancement recule', () async {
    final premiere = (await depot.prochaine(module))!;
    await depot.accepter(premiere.id);
    final seconde = (await depot.prochaine(module))!;
    await depot.accepter(seconde.id);
    expect((await depot.avancement(module)).verifiees, 2);

    expect(await depot.annulerDerniere(module), seconde.id, reason: 'la plus récente');
    expect((await depot.prochaine(module))!.id, seconde.id, reason: 'elle revient à l’écran');
    expect((await depot.avancement(module)).verifiees, 1);
    expect((await ligne(seconde.id))['date_decision'], isNull);
  });

  test('US-08 CA-1 : répétée, l’annulation remonte d’une décision à chaque fois', () async {
    final premiere = (await depot.prochaine(module))!;
    await depot.accepter(premiere.id);
    await depot.rejeter((await depot.prochaine(module))!.id, 'fausse');
    await depot.annulerDerniere(module);
    expect(await depot.annulerDerniere(module), premiere.id);
    expect((await depot.avancement(module)).verifiees, 0);
    await expectLater(depot.annulerDerniere(module), throwsA(isA<DecisionImpossible>()), reason: 'plus rien');
  });

  test('US-08 CA-2 : une carte rejetée puis remise à vérifier perd son motif ; acceptée, elle n’en a pas', () async {
    final carte = (await depot.prochaine(module))!;
    await depot.corrigerPalier(carte.id, 'expert');
    await depot.rejeter(carte.id, 'hors_sujet');
    await depot.annulerDerniere(module);
    expect((await ligne(carte.id))['motif_rejet_id'], isNull);
    expect((await ligne(carte.id))['palier_corrige'], 'expert', reason: 'la correction du palier est gardée');
    await depot.accepter(carte.id);
    final l = await ligne(carte.id);
    expect((l['decision'], l['motif_rejet_id']), ('acceptee', null));
  });

  test('US-08 CA-3 : un module validé ne permet plus l’annulation', () async {
    for (var c = await depot.prochaine(module); c != null; c = await depot.prochaine(module)) {
      await depot.accepter(c.id);
    }
    await depot.valider(module);
    await expectLater(depot.annulerDerniere(module), throwsA(isA<DecisionImpossible>()));
    expect((await depot.avancement(module)).verifiees, 3);
  });
}
