// US-75 : demander les mots d'un thème, côté règles (appel, lecture, mots déjà là, ajout sur plusieurs modules). Le
// service d'IA est une doublure.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/service_ia.dart';
import 'package:strata/regles/proposition_theme.dart';

import '../aides/cle.dart';
import '../aides/service_ia.dart';

String reponse(List<(String, String)> mots, {String niveau = 'B1', String precision = ''}) => jsonEncode({
  'niveau': niveau,
  'precision': precision,
  'mots': [
    for (final (m, s) in mots) {'mot': m, 'sens': s},
  ],
});

void main() {
  sqfliteFfiInit();
  late Database base;
  late Cours anglais;
  late Module semaine1;
  late DepotMots mots;
  late ServiceIaFactice service;
  late ProposeurTheme proposeur;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    final depot = DepotCours(base);
    anglais = await depot.reglerLangueApprise((await depot.creer(nom: 'Anglais')).id, 'en');
    semaine1 = await DepotModules(base).creer(coursId: anglais.id, nom: 'Semaine 1');
    mots = DepotMots(base);
    service = ServiceIaFactice();
    final depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    proposeur = ProposeurTheme(base: base, service: service, depotCle: depotCle);
  });
  tearDown(() => base.close());

  Future<PropositionTheme> proposer(String json, {String theme = 'la cuisine', int nombre = 20}) async {
    final attente = proposeur.proposer(semaine1.id, theme, nombre);
    await pumpEventQueue();
    service.repondre(json);
    return attente;
  }

  test('US-75 CA-2 : un seul appel court, au niveau du cours, chaque mot avec son sens', () async {
    final p = await proposer(reponse([('a ladle', 'une louche'), ('to simmer', 'mijoter')]), nombre: 10);
    expect(service.appels, hasLength(1));
    expect(service.efforts.single, 'low');
    expect(service.maxJetons.single, maxJetonsTheme);
    expect(service.appels.single.consigne, consigneTheme);
    expect(service.appels.single.message, contains('Niveau du cours : B1'));
    expect(service.appels.single.message, contains('Nombre de mots : 10'));
    expect(service.appels.single.message, contains('<theme>la cuisine</theme>'));
    expect(p.niveau, 'B1');
    expect([for (final m in p.mots) '${m.mot} = ${m.sens}'], ['a ladle = une louche', 'to simmer = mijoter']);
    expect(p.mots.every((m) => m.retenu), isTrue, reason: 'interrupteurs ouverts au départ');
  });

  test('US-75 CA-2 : le niveau écrit dans le thème est celui que rend le service', () async {
    final p = await proposer(reponse([('to knead', 'pétrir')], niveau: 'B2'), theme: 'la cuisine, niveau B2');
    expect(p.niveau, 'B2');
  });

  test('US-75 CA-3 : les mots déjà dans le cours sont retirés d’avance, quel que soit leur sens', () async {
    await mots.ajouter(semaine1.id, 'A ladle', sens: 'un ustensile');
    final p = await proposer(reponse([('a ladle', 'une louche'), ('to simmer', 'mijoter'), ('to simmer', 'frémir')]));
    expect([for (final m in p.mots) m.mot], ['to simmer'], reason: 'doublon de la liste écarté aussi');
    expect(p.dejaLa, ['a ladle']);
  });

  test('US-75 CA-5 : un thème vague donne la précision demandée, sans liste', () async {
    final attente = proposeur.proposer(semaine1.id, 'des mots', 20);
    await pumpEventQueue();
    service.repondre(reponse([], precision: 'Précisez un domaine, par exemple « la cuisine ».'));
    await expectLater(
      attente,
      throwsA(
        isA<ThemeImpossible>()
            .having((e) => e.aPreciser, 'à préciser', isTrue)
            .having((e) => e.message, 'message', 'Précisez un domaine, par exemple « la cuisine ».'),
      ),
    );
  });

  test('US-75 CA-5 : sans connexion ou avec une réponse inutilisable, une erreur sans liste', () async {
    var attente = proposeur.proposer(semaine1.id, 'la cuisine', 20);
    await pumpEventQueue();
    service.echouer(const SansConnexion());
    await expectLater(attente, throwsA(isA<ThemeImpossible>().having((e) => e.aPreciser, 'à préciser', isFalse)));
    attente = proposeur.proposer(semaine1.id, 'la cuisine', 20);
    await pumpEventQueue();
    service.repondre('pas du JSON');
    await expectLater(attente, throwsA(isA<ThemeImpossible>()));
    expect(lireTheme('{"mots": 3}'), isNull);
  });

  test('US-75 CA-4 : les mots retenus deviennent des mots en attente, le module suivant prenant la suite', () async {
    // 3 cartes par mot et 6 cartes par module : deux mots par module.
    await DepotCours(base).enregistrerReglages(anglais.id, anglais.copie(plafondChoisi: () => 6));
    final parMot = await mots.cartesParMot(semaine1.id);
    expect(parMot, 3, reason: 'hypothèse du test');
    final ajoutes = await mots.ajouterListe(semaine1.id, [
      (mot: 'a ladle', sens: 'une louche'),
      (mot: 'to simmer', sens: 'mijoter'),
      (mot: 'to knead', sens: 'pétrir'),
    ]);
    expect(ajoutes, {'Semaine 1': 2, 'Semaine 2': 1});
    final s1 = await mots.lister(semaine1.id);
    expect(s1.every((m) => m.enAttente && m.nbCartes == 0), isTrue, reason: 'aucune carte générée');
    expect(s1.map((m) => m.sens), containsAll(['une louche', 'mijoter']));
  });
}
