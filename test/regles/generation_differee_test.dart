// US-84 : la génération en différé (Generateur et SuiviLots), avec une base en mémoire, un faux service par lot et
// une fausse tâche de fond.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_couts.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/donnees/lecture_ressources.dart';
import 'package:strata/donnees/service_ia.dart';
import 'package:strata/donnees/service_lot.dart';
import 'package:strata/regles/generateur.dart';
import 'package:strata/regles/generation_differee.dart';

import '../aides/cle.dart';
import '../aides/service_ia.dart';
import '../aides/service_lot.dart';

String cartes(int n) => jsonEncode({
  'cartes': [
    for (var i = 1; i <= n; i++)
      {
        'section': 1,
        'type': 'question_ouverte',
        'palier': 'simple',
        'question': 'Question $i ?',
        'reponse': 'Réponse $i',
        'propositions': <String>[],
        'eclaircissement': 'Éclaircissement $i',
      },
  ],
});

void main() {
  sqfliteFfiInit();
  late Database base;
  late ServiceIaFactice service;
  late ServiceLotFactice lots;
  late TacheDeFondFactice fond;
  late DepotCle depotCle;
  late CoffreMemoire coffre;
  late Generateur generateur;
  late int module;

  Generateur nouveauGenerateur() =>
      Generateur(base: base, service: service, depotCle: depotCle, lots: lots, fond: fond);

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    service = ServiceIaFactice();
    lots = ServiceLotFactice();
    fond = TacheDeFondFactice();
    coffre = CoffreMemoire();
    depotCle = DepotCle(coffre: coffre, base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    generateur = nouveauGenerateur();
    final cours = await DepotCours(base).creer(nom: 'Python');
    module = (await DepotModules(base).creer(coursId: cours.id, nom: 'Preprocessing')).id;
    await DepotRessources(base).ajouter(
      module,
      const RessourceLue(
        codeType: 'pdf',
        nomFichier: 'cours.pdf',
        contenu: 'Le cours',
        sections: [SectionLue(rang: 1, niveau: 1, titre: 'Split', contenu: 'On sépare les données.')],
      ),
    );
  });
  tearDown(() => base.close());

  Future<String> etatModule() async =>
      (await base.query('module', where: 'module_id = ?', whereArgs: [module])).single['etat_preparation']! as String;
  Future<int> nbCartes() async => (await base.query('carte', where: 'module_id = ?', whereArgs: [module])).length;

  test('US-84 CA-2 : « En différé » envoie au lot la demande de la génération directe, puis attend', () async {
    await generateur.lancerEnDiffere(module);
    expect(service.appels, isEmpty, reason: 'pas d’appel direct');
    final envoi = lots.envois.single;
    expect(envoi.fournisseur, Fournisseur.claude);
    final demande = envoi.demandes.single;
    expect(demande.consigne, contains('Motifs pour lesquels l’auteur rejette une carte'));
    expect(demande.message, contains('Module : Preprocessing'));
    expect(demande.message, contains('On sépare les données.'));
    expect(generateur.suivre(module).value, isA<GenerationEnAttente>());
    expect((await DepotGenerations(base).lotDuModule(module))?.lotId, 'lot-1');
    expect(fond.actif, isTrue, reason: 'la tâche de fond suit le lot');
    expect(await etatModule(), 'en_preparation');
  });

  test('US-84 CA-2 : un lot encore en cours ne change rien ; fini, ses cartes sont rangées', () async {
    await generateur.lancerEnDiffere(module);
    await generateur.verifierLots();
    expect(generateur.suivre(module).value, isA<GenerationEnAttente>());
    expect(await nbCartes(), 0);

    lots.repondre(
      'lot-1',
      ReponseIa(texte: cartes(3), modele: 'claude-sonnet-5-5', jetonsEntree: 1000, jetonsSortie: 2000),
    );
    await generateur.verifierLots();
    expect(await nbCartes(), 3);
    expect(await etatModule(), 'genere');
    final fin = generateur.suivre(module).value as GenerationTerminee;
    expect(fin.cartes, 3);
    expect(fond.actif, isFalse, reason: 'plus aucun lot à suivre');
  });

  test('US-84 CA-3 : des cartes prêtes sont annoncées par une notification qui nomme le module', () async {
    await generateur.lancerEnDiffere(module);
    lots.repondre('lot-1', ReponseIa(texte: cartes(2), modele: 'claude-sonnet-5-5'));
    await generateur.verifierLots();
    expect(fond.annonces, ['Preprocessing']);
  });

  test('US-84 CA-2 : la tâche de fond range les cartes sans l’application, une seule fois', () async {
    await generateur.lancerEnDiffere(module);
    lots.repondre('lot-1', ReponseIa(texte: cartes(2), modele: 'claude-sonnet-5-5'));
    final suiviDeFond = SuiviLots(base: base, service: lots, depotCle: depotCle, fond: fond);
    await suiviDeFond.verifier();
    await generateur.verifierLots();
    expect(await nbCartes(), 2);
    expect(fond.annonces, hasLength(1));
  });

  test('US-84 CA-2 : un lot échoué laisse le module en préparation et propose de relancer « Maintenant »', () async {
    await generateur.lancerEnDiffere(module);
    lots.etats['lot-1'] = const LotEchoue('expired');
    await generateur.verifierLots();
    expect(await etatModule(), 'en_preparation');
    expect(await DepotGenerations(base).lotDuModule(module), isNull);
    final erreur = generateur.suivre(module).value as GenerationEchoueeEtat;
    expect(erreur.message, contains('« Maintenant »'));
    expect(fond.actif, isFalse);
  });

  test('US-84 CA-2 : sans connexion, le lot reste en attente pour la vérification suivante', () async {
    await generateur.lancerEnDiffere(module);
    lots.erreur = const SansConnexion();
    await generateur.verifierLots();
    expect(generateur.suivre(module).value, isA<GenerationEnAttente>());
    expect(await DepotGenerations(base).lotDuModule(module), isNotNull);
    expect(fond.actif, isTrue);
  });

  test('US-84 CA-2 : un envoi refusé est une génération échouée, sans lot en attente', () async {
    lots.erreur = const CleRefuseeParLeService();
    await generateur.lancerEnDiffere(module);
    final erreur = generateur.suivre(module).value as GenerationEchoueeEtat;
    expect(erreur.versParametres, isTrue);
    expect(await DepotGenerations(base).lotDuModule(module), isNull);
    expect(fond.actif, isFalse);
  });

  test('US-84 CA-4 : après un redémarrage, la fiche retrouve l’heure d’envoi du lot', () async {
    await generateur.lancerEnDiffere(module);
    final apres = nouveauGenerateur();
    expect(apres.suivre(module).value, isNull);
    await apres.chargerAttentes();
    final attente = apres.suivre(module).value as GenerationEnAttente;
    expect(DateTime.now().difference(attente.envoyee).inMinutes, lessThan(1));
  });

  test('US-84 CA-4 : « Annuler » arrête le lot chez le fournisseur et laisse le module en préparation', () async {
    await generateur.lancerEnDiffere(module);
    await generateur.annulerDiffere(module);
    expect(lots.annulations, ['lot-1']);
    expect(await DepotGenerations(base).lotDuModule(module), isNull);
    expect(generateur.suivre(module).value, isA<GenerationArreteeEtat>());
    expect(await etatModule(), 'en_preparation');
    expect(fond.actif, isFalse);
  });

  test('US-84 CA-5 : la génération en différé compte à moitié prix dans le coût du mois', () async {
    await generateur.lancerEnDiffere(module);
    lots.repondre(
      'lot-1',
      ReponseIa(texte: cartes(1), modele: 'claude-sonnet-5-5', jetonsEntree: 1000000, jetonsSortie: 100000),
    );
    await generateur.verifierLots();
    expect((await DepotCouts(base).duMois(DateTime.now())).dollars, closeTo(1.5, 1e-9));
  });

  test(
    'US-84 CA-2 : la tâche de fond vérifie 3 min après l’envoi, puis 5 et 10 min plus tard, avant le quart d’heure',
    () {
      expect(delaiRapproche(1), const Duration(minutes: 3));
      expect(delaiRapproche(2), const Duration(minutes: 5));
      expect(delaiRapproche(3), const Duration(minutes: 10));
      expect(delaiRapproche(4), isNull, reason: 'ensuite, la tâche de chaque quart d’heure suffit');
    },
  );

  test('US-84 CA-2 : un lot que la tâche de fond n’a pas pu vérifier lui fait demander un nouvel essai', () async {
    await generateur.lancerEnDiffere(module);
    final suivi = SuiviLots(base: base, service: lots, depotCle: depotCle, fond: fond);
    lots.erreur = const SansConnexion();
    await suivi.verifier();
    expect(suivi.injoignable, isTrue);
    lots.erreur = null;
    await suivi.verifier();
    expect(suivi.injoignable, isFalse);
  });
}
