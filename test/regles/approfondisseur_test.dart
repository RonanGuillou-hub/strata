// US-48 : approfondir une carte avec le service d'IA. La demande (carte, éclaircissement, texte de la section),
// l'enregistrement avec la carte et les refus, avec une doublure du service (aucun appel réel).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/donnees/service_ia.dart';
import 'package:strata/regles/approfondisseur.dart';

import '../aides/cle.dart';
import '../aides/cours_revisable.dart';
import '../aides/service_ia.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late ServiceIaFactice service;
  late CoffreMemoire coffre;
  late Approfondisseur approfondisseur;
  late int module;
  late List<int> cartes;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    service = ServiceIaFactice();
    coffre = CoffreMemoire();
    final depotCle = DepotCle(coffre: coffre, base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    approfondisseur = Approfondisseur(base: base, service: service, depotCle: depotCle);
    final cours = await DepotCours(base).creer(nom: 'Machine learning');
    module = await creerModuleValide(base, cours.id, 'Preprocessing');
    cartes = [
      for (final l in await base.query('carte', columns: ['carte_id'], orderBy: 'carte_id')) l['carte_id']! as int,
    ];
  });
  tearDown(() => base.close());

  Future<String?> enregistre(int id) async =>
      (await base.query('carte', where: 'carte_id = ?', whereArgs: [id])).single['approfondissement'] as String?;

  /// Laisse la demande aller jusqu'au service.
  Future<void> jusquAuService() async {
    for (var i = 0; i < 50 && !service.enAttente; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  String reponse(String texte) => jsonEncode({'approfondissement': texte});

  test('US-48 CA-3 : le schéma 13 donne à chaque carte un approfondissement, vide au départ', () async {
    expect(versionSchema, greaterThanOrEqualTo(13));
    expect(await enregistre(cartes.first), isNull);
  });

  test('US-48 CA-2 : la demande porte la carte, son éclaircissement et le texte de sa section, '
      'avec un effort faible et une réponse courte', () async {
    final demande = approfondisseur.approfondir(cartes.first);
    await jusquAuService();
    final appel = service.appels.single;
    expect(appel.message, contains('À quel moment faut-il faire le train/test split ?'));
    expect(appel.message, contains('Avant toute transformation'));
    expect(appel.message, contains('Après l’imputation'), reason: 'les propositions du QCM');
    expect(appel.message, contains('les suppressions faites avec pandas'));
    expect(appel.message, contains('Train-test splitting'));
    expect(appel.message, contains('Before doing any preprocessing…'));
    expect(appel.consigne, contains('internet'), reason: 'la consigne interdit la recherche sur internet');
    expect(service.efforts.single, 'low');
    expect(service.maxJetons.single, lessThanOrEqualTo(8000));
    service.repondre(reponse('Le découpage vient d’abord, sinon le test voit le train.'));
    expect(await demande, 'Le découpage vient d’abord, sinon le test voit le train.');
  });

  test('US-48 CA-2 : la demande prend le modèle choisi dans Paramètres (US-39)', () async {
    await base.update('parametres', {'modele_claude': 'claude-sonnet-5-5'});
    final demande = approfondisseur.approfondir(cartes.first);
    await jusquAuService();
    expect(service.modeles.single, 'claude-sonnet-5-5');
    service.repondre(reponse('Texte.'));
    await demande;
  });

  test('US-48 CA-3 : l’approfondissement est enregistré avec la carte, et relu avec elle', () async {
    final demande = approfondisseur.approfondir(cartes[1]);
    await jusquAuService();
    service.repondre(reponse('  Plus loin : la section explique pourquoi.  '));
    await demande;
    expect(await enregistre(cartes[1]), 'Plus loin : la section explique pourquoi.');
    expect(await enregistre(cartes.first), isNull, reason: 'les autres cartes ne changent pas');
    final seance = (await DepotSeances(base).cartes([cartes[1]])).single;
    expect(seance.approfondissement, 'Plus loin : la section explique pourquoi.');
    final verifiee = (await DepotVerification(base).carte(cartes[1]))!;
    expect(verifiee.approfondissement, 'Plus loin : la section explique pourquoi.');
  });

  test('US-48 CA-4 : une carte écrite à la main s’appuie sur la carte seule', () async {
    final id = await DepotVerification(base)
        .ajouterALaMain(module, qcm: false, question: 'Que veut dire « thorough » ?', reponse: 'Minutieux');
    final demande = approfondisseur.approfondir(id);
    await jusquAuService();
    final appel = service.appels.single;
    expect(appel.message, contains('Que veut dire « thorough » ?'));
    expect(appel.message, isNot(contains('Section')));
    expect(appel.message, contains('pas de texte de cours'));
    service.repondre(reponse('« Thorough » : qui va jusqu’au bout.'));
    await demande;
    expect(await enregistre(id), '« Thorough » : qui va jusqu’au bout.');
  });

  test('US-68 CA-8 : la phrase d’un exercice part avec la carte, sans annoncer de cours', () {
    final m = messageApprofondissement(
      question: 'Elle porte un chapeau.',
      reponse: 'wears',
      type: 'phrase_a_trous',
      phrase: 'She ___ a hat.',
    );
    expect(m, contains('She ___ a hat.'));
    expect(m, contains('pas de texte de cours'));
    expect(m, isNot(contains('section d’origine')));
    expect(
      messageApprofondissement(question: 'Q', reponse: 'R', type: 'phrase_a_reconstruire', reponseFausse: 'b a'),
      allOf(contains('dans l’ordre'), contains('Réponse fausse de l’apprenant : b a')),
    );
  });

  test('US-68 CA-5 : « Compter juste » pendant l’attente : l’explication n’est pas enregistrée', () async {
    final depot = DepotSeances(base);
    final s = await base.insert('seance', {'cours_id': 1, 'date_jour': '2026-12-11', 'nb_cartes_prevues': 1});
    final carte = (await depot.cartes([cartes.first])).single;
    const duree = Duration(seconds: 3);
    await depot.repondreSaisie(seanceId: s, carte: carte, saisie: 'faux', juste: false, duree: duree);
    final demande = approfondisseur.expliquer(carteId: carte.id, seanceId: s);
    await jusquAuService();
    await depot.compterJuste(seanceId: s, carte: carte, saisie: 'faux', duree: duree);
    service.repondre(reponse('Explication.'));
    await demande;
    expect((await base.query('revision')).single['explication'], isNull);
    await expectLater(
      approfondisseur.expliquer(carteId: carte.id, seanceId: s),
      throwsA(isA<ApprofondissementImpossible>()),
    );
  });

  group('US-48 CA-5 : un refus n’enregistre rien', () {
    test('US-48 CA-5 : sans connexion, le message le dit', () async {
      final demande = approfondisseur.approfondir(cartes.first);
      await jusquAuService();
      service.echouer(const SansConnexion());
      await expectLater(
        demande,
        throwsA(
          isA<ApprofondissementImpossible>().having(
            (e) => e.message,
            'message',
            'Pas de connexion : l’approfondissement n’a pas été demandé.',
          ),
        ),
      );
      expect(await enregistre(cartes.first), isNull);
    });

    test('US-48 CA-5 : sans clé, le service n’est pas appelé', () async {
      coffre.contenu.clear();
      await expectLater(
        approfondisseur.approfondir(cartes.first),
        throwsA(isA<ApprofondissementImpossible>().having((e) => e.message, 'message', contains('Pas de clé d’accès'))),
      );
      expect(service.appels, isEmpty);
    });

    test('US-48 CA-5 : clé refusée, service indisponible, réponse vide ou illisible', () async {
      final cas = <(Object Function(), String)>[
        (() => const CleRefuseeParLeService(), 'refuse la clé'),
        (() => const ServiceIndisponible(), 'indisponible'),
        (() => const RefusDuService(), 'a refusé'),
      ];
      for (final (erreur, attendu) in cas) {
        final demande = approfondisseur.approfondir(cartes.first);
        await jusquAuService();
        service.echouer(erreur());
        await expectLater(
          demande,
          throwsA(isA<ApprofondissementImpossible>().having((e) => e.message, 'message', contains(attendu))),
        );
      }
      for (final texte in [reponse('   '), 'pas du JSON']) {
        final demande = approfondisseur.approfondir(cartes.first);
        await jusquAuService();
        service.repondre(texte);
        await expectLater(demande, throwsA(isA<ApprofondissementImpossible>()));
      }
      expect(await enregistre(cartes.first), isNull);
    });
  });
}
