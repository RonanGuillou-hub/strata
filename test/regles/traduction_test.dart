// US-77 : traduire un mot tapé dans sa langue, côté règles (appel, lecture, mots déjà là). Le service d'IA est une
// doublure.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/service_ia.dart';
import 'package:strata/regles/traduction.dart';

import '../aides/cle.dart';
import '../aides/service_ia.dart';

String reponse(List<(String, String)> traductions, {String precision = ''}) => jsonEncode({
  'precision': precision,
  'traductions': [
    for (final (m, n) in traductions) {'mot': m, 'nuance': n},
  ],
});

void main() {
  sqfliteFfiInit();
  late Database base;
  late Module semaine1;
  late DepotMots mots;
  late ServiceIaFactice service;
  late Traducteur traducteur;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    final depot = DepotCours(base);
    final anglais = await depot.reglerLangueApprise((await depot.creer(nom: 'Anglais')).id, 'en');
    semaine1 = await DepotModules(base).creer(coursId: anglais.id, nom: 'Semaine 1');
    mots = DepotMots(base);
    service = ServiceIaFactice();
    final depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    traducteur = Traducteur(base: base, service: service, depotCle: depotCle);
  });
  tearDown(() => base.close());

  Future<List<Traduction>> traduire(String json, {String mot = 'louche'}) async {
    final attente = traducteur.traduire(semaine1.id, mot);
    await pumpEventQueue();
    service.repondre(json);
    return attente;
  }

  test('US-77 CA-2 : un seul appel court, au niveau du cours, chaque traduction avec sa nuance', () async {
    final t = await traduire(reponse([('a ladle', 'l’ustensile de cuisine'), ('shady', 'douteux')]));
    expect(service.appels, hasLength(1));
    expect(service.efforts.single, 'low');
    expect(service.maxJetons.single, maxJetonsTraduction);
    expect(service.appels.single.consigne, consigneTraduction);
    expect(service.appels.single.message, contains('Niveau du cours : B1'));
    expect(service.appels.single.message, contains('<mot>louche</mot>'));
    expect([for (final x in t) '${x.mot} : ${x.nuance}'], ['a ladle : l’ustensile de cuisine', 'shady : douteux']);
  });

  test('US-77 CA-2 : trois traductions au plus, sans doublon', () async {
    final t = await traduire(reponse([('a', '1'), ('A', '2'), ('b', '3'), ('c', '4'), ('d', '5')]));
    expect([for (final x in t) x.mot], ['a', 'b', 'c']);
  });

  test('US-77 CA-3 : une traduction déjà dans le cours le dit', () async {
    await mots.ajouter(semaine1.id, 'A ladle', sens: 'une louche');
    final t = await traduire(reponse([('a ladle', 'l’ustensile'), ('shady', 'douteux')]));
    expect([for (final x in t) x.dejaLa], [true, false]);
  });

  test('US-77 CA-4 : un mot inconnu donne la précision, sous le champ, sans traduction', () async {
    final attente = traducteur.traduire(semaine1.id, 'lovche');
    await pumpEventQueue();
    service.repondre(reponse([], precision: '« lovche » n’existe pas en français ; peut-être « louche » ?'));
    await expectLater(
      attente,
      throwsA(
        isA<TraductionImpossible>()
            .having((e) => e.sousLeChamp, 'sous le champ', isTrue)
            .having((e) => e.message, 'message', '« lovche » n’existe pas en français ; peut-être « louche » ?'),
      ),
    );
  });

  test('US-77 CA-4 : sans connexion ou avec une réponse inutilisable, une erreur sans traduction', () async {
    var attente = traducteur.traduire(semaine1.id, 'louche');
    await pumpEventQueue();
    service.echouer(const SansConnexion());
    await expectLater(
      attente,
      throwsA(isA<TraductionImpossible>().having((e) => e.sousLeChamp, 'sous le champ', isFalse)),
    );
    attente = traducteur.traduire(semaine1.id, 'louche');
    await pumpEventQueue();
    service.repondre('pas du JSON');
    await expectLater(attente, throwsA(isA<TraductionImpossible>()));
    expect(lireTraduction('{"traductions": 3}'), isNull);
    expect(await mots.lister(semaine1.id), isEmpty, reason: 'rien n’est ajouté');
  });
}
