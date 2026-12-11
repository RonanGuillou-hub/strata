// US-05 et US-06 : déroulement d'une génération (Generateur), avec une base en mémoire et un faux service d'IA.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/consignes.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/langues.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/donnees/lecture_ressources.dart';
import 'package:strata/donnees/service_ia.dart';
import 'package:strata/regles/generateur.dart';

import '../aides/cle.dart';
import '../aides/module_genere.dart';
import '../aides/service_ia.dart';

String cartes(int n, {int section = 1}) => jsonEncode({
  'cartes': [
    for (var i = 1; i <= n; i++)
      {
        'section': section,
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
  late CoffreMemoire coffre;
  late Generateur generateur;
  late int module;
  late int coursId;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    service = ServiceIaFactice();
    coffre = CoffreMemoire();
    final depotCle = DepotCle(coffre: coffre, base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    generateur = Generateur(base: base, service: service, depotCle: depotCle);
    final cours = await DepotCours(base).creer(nom: 'Python');
    coursId = cours.id;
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

  /// Laisse la génération avancer jusqu'à l'appel au service.
  Future<void> jusquAuService() async {
    for (var i = 0; i < 50 && !service.enAttente; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(service.enAttente, isTrue, reason: 'le service est appelé');
  }

  test('US-05 CA-1 : la génération montre l’étape en cours, avec le nombre de cartes rédigées', () async {
    final etats = <EtatGeneration?>[];
    generateur.suivre(module).addListener(() => etats.add(generateur.suivre(module).value));
    final fin = generateur.lancer(module);
    expect(generateur.suivre(module).value, isA<GenerationEnCours>());
    await jusquAuService();

    expect(service.appels.single.fournisseur, Fournisseur.claude);
    expect(service.appels.single.cle, 'sk-ant-cle-essai-1234');
    expect(service.appels.single.consigne, startsWith(consigneV1));
    expect(service.appels.single.message, contains('Module : Preprocessing\nPlafond : 30 cartes au plus.'));
    expect(service.appels.single.message, contains('<section numero="1" titre="Split">'));

    service.recevoir('{"cartes": [{"question": "Q1"');
    service.recevoir('{"cartes": [{"question": "Q1"}, {"question": "Q2"');
    final redaction = generateur.suivre(module).value! as GenerationEnCours;
    expect(redaction.etape, EtapeGeneration.redaction);
    expect(redaction.cartesRedigees, 2);

    service.repondre(cartes(3));
    await fin;
    expect(etats.whereType<GenerationEnCours>().map((e) => e.etape).toSet(), {
      EtapeGeneration.preparation,
      EtapeGeneration.redaction,
      EtapeGeneration.controles,
    });
  });

  test('US-05 CA-2 : une génération réussie passe le module à « généré » et annonce cartes et écartées', () async {
    final fin = generateur.lancer(module);
    await jusquAuService();
    final reponse = jsonDecode(cartes(3)) as Map<String, dynamic>;
    (reponse['cartes'] as List).add({...(reponse['cartes'] as List).first as Map, 'section': 9});
    service.repondre(jsonEncode(reponse), modele: 'claude-opus-4-8');
    await fin;

    final etat = generateur.suivre(module).value! as GenerationTerminee;
    expect(etat.cartes, 3);
    expect(etat.ecartees, 1);
    expect(etat.annonce, '3 cartes générées, 1 écartée');
    expect(await etatModule(), 'genere');
    expect(await base.query('carte'), hasLength(3));
    expect((await base.query('generation')).single['service_ia'], 'claude-opus-4-8');
    expect(generateur.enCours(module), isFalse);
  });

  test('US-05 CA-2 : l’annonce s’accorde au nombre de cartes', () {
    expect(const GenerationTerminee(cartes: 1, ecartees: 0).annonce, '1 carte générée');
    // US-56 CA-10 : le temps pris, à partir de quelques secondes.
    expect(
      const GenerationTerminee(cartes: 12, ecartees: 1, duree: Duration(seconds: 190)).annonce,
      '12 cartes générées en 3 min 10 s, 1 écartée',
    );
    expect(
      [
        for (final s in [0, 45, 120]) dureeEnClair(Duration(seconds: s)),
      ],
      ['0 s', '45 s', '2 min'],
    );
    expect(const GenerationTerminee(cartes: 28, ecartees: 2).annonce, '28 cartes générées, 2 écartées');
  });

  test('US-05 CA-4 : le plafond réglé dans les paramètres est envoyé et imposé', () async {
    await DepotParametres(base).reglerPlafond(5);
    final fin = generateur.lancer(module);
    await jusquAuService();
    expect(service.appels.single.message, contains('Plafond : 5 cartes au plus.'));
    service.repondre(cartes(8));
    await fin;
    expect(await base.query('carte'), hasLength(5));
    expect((generateur.suivre(module).value! as GenerationTerminee).ecartees, 0);
  });

  test('US-05 CA-6 : sans clé, la génération échoue tout de suite et renvoie vers les paramètres', () async {
    await coffre.effacer(DepotCle.entree);
    await generateur.lancer(module);
    final etat = generateur.suivre(module).value! as GenerationEchoueeEtat;
    expect(etat.message, contains('clé d’accès'));
    expect(etat.versParametres, isTrue);
    expect(service.appels, isEmpty);
    expect(await base.query('generation'), isEmpty);
    expect(await etatModule(), 'en_preparation');
  });

  test('US-05 CA-6 : une erreur du service laisse le module en préparation, avec son message', () async {
    for (final (erreur, parametres, cause) in [
      (const SansConnexion(), false, CauseEchec.connexion),
      (const ServiceIndisponible(), false, CauseEchec.service),
      (const CleRefuseeParLeService(), true, CauseEchec.cle),
      (const ReponseCoupee(), false, CauseEchec.reponse),
      (const ModeleRefuse(Fournisseur.claude), true, CauseEchec.modele),
    ]) {
      final fin = generateur.lancer(module);
      await jusquAuService();
      service.echouer(erreur);
      await fin;
      final etat = generateur.suivre(module).value! as GenerationEchoueeEtat;
      expect(etat.message, erreur.message);
      expect(etat.versParametres, parametres);
      // La cause reste connue après la fermeture du message, pour la ligne du module (maquette, cas 4).
      generateur.oublier(module);
      expect(generateur.causeEchec(module), cause);
    }
    expect(await etatModule(), 'en_preparation');
    expect((await base.query('generation')).map((g) => g['issue']), everyElement('echouee'));
  });

  test(
    'US-05 CA-8 : si toutes les cartes sont écartées, la génération échoue et le module reste en préparation',
    () async {
      final fin = generateur.lancer(module);
      await jusquAuService();
      service.repondre(cartes(2, section: 7));
      await fin;
      expect((generateur.suivre(module).value! as GenerationEchoueeEtat).message, contains('écartées'));
      expect(await base.query('carte'), isEmpty);
      expect(await etatModule(), 'en_preparation');
    },
  );

  test('US-05 CA-10 : « Arrêter » interrompt la génération, sans carte, module en préparation', () async {
    final fin = generateur.lancer(module);
    await jusquAuService();
    service.recevoir('{"cartes": [{"question": "Q1"');
    generateur.arreter(module);
    await fin;
    expect(generateur.suivre(module).value, isA<GenerationArreteeEtat>());
    expect((await base.query('generation')).single['issue'], 'interrompue');
    expect(await base.query('carte'), isEmpty);
    expect(await etatModule(), 'en_preparation');
    expect(generateur.enCours(module), isFalse);
  });

  test(
    'US-05 CA-11 : une seule génération à la fois par module ; on peut oublier son issue une fois montrée',
    () async {
      final fin = generateur.lancer(module);
      await jusquAuService();
      expect(generateur.enCours(module), isTrue);
      await generateur.lancer(module);
      expect(service.appels, hasLength(1), reason: 'pas de seconde génération pendant la première');
      service.repondre(cartes(1));
      await fin;
      generateur.oublier(module);
      expect(generateur.suivre(module).value, isNull);
    },
  );
  test('US-06 CA-1 : la génération envoie les leçons des modules déjà vérifiés du cours', () async {
    final voisin = await creerModuleGenere(base, coursId, 'Bases');
    final premiere = (await base.query('carte', where: 'module_id = ?', whereArgs: [voisin], orderBy: 'carte_id'));
    await DepotVerification(base).rejeter(premiere[1]['carte_id']! as int, 'hors_sujet');
    final fin = generateur.lancer(module);
    await jusquAuService();
    final message = service.appels.single.message;
    expect(
      message,
      contains(
        'Leçons de la vérification des modules précédents du cours : 0 carte acceptée, 1 '
        'rejetée.',
      ),
    );
    expect(message, contains('- [Hors sujet] Question 2 ? → Réponse 2'));
    expect(message.indexOf('Leçons'), lessThan(message.indexOf('<module>')));
    service.repondre(cartes(1));
    await fin;
  });

  test('US-06 CA-1 : sans module vérifié dans le cours, le message n’a pas de leçons', () async {
    final fin = generateur.lancer(module);
    await jusquAuService();
    expect(service.appels.single.message, isNot(contains('Leçons')));
    service.repondre(cartes(1));
    await fin;
  });

  test('US-06 CA-2 : une carte en double d’une carte du cours est écartée, comptée et annoncée (CA-3)', () async {
    await creerModuleGenere(base, coursId, 'Bases');
    final fin = generateur.lancer(module);
    await jusquAuService();
    service.repondre(cartes(4)); // « Question 2 ? » et « Question 3 ? » existent déjà dans « Bases ».
    await fin;
    final etat = generateur.suivre(module).value! as GenerationTerminee;
    expect(etat.cartes, 2);
    expect(etat.doublons, 2);
    expect(etat.annonce, '2 cartes générées, 2 écartées comme doublons');
    final cartesDuModule = await base.query('carte', where: 'module_id = ?', whereArgs: [module]);
    expect(cartesDuModule.map((c) => c['question']), ['Question 1 ?', 'Question 4 ?']);
    expect(
      (await base.query('generation', where: 'module_id = ?', whereArgs: [module])).single['nb_doublons_ecartes'],
      2,
    );
  });

  test('US-06 CA-3 : l’annonce distingue les cartes écartées par les contrôles et les doublons', () {
    expect(
      const GenerationTerminee(cartes: 26, ecartees: 0, doublons: 1).annonce,
      '26 cartes générées, 1 écartée comme doublon',
    );
    expect(
      const GenerationTerminee(cartes: 26, ecartees: 1, doublons: 2).annonce,
      '26 cartes générées, 3 écartées, dont 2 doublons',
    );
    expect(
      const GenerationTerminee(cartes: 26, ecartees: 2, doublons: 1).annonce,
      '26 cartes générées, 3 écartées, dont 1 doublon',
    );
  });

  test('US-39 CA-3 : la génération utilise le modèle choisi dans Paramètres', () async {
    await DepotParametres(base).reglerModele(Fournisseur.claude, 'claude-haiku-5-5');
    final fin = generateur.lancer(module);
    await jusquAuService();
    expect(service.modeles.single, 'claude-haiku-5-5');
    service.echouer(const ServiceIndisponible());
    await fin;
  });

  test('US-49 CA-5 : le modèle du cours passe avant celui des Paramètres, dans la gamme de la clé', () async {
    await DepotParametres(base).reglerModele(Fournisseur.claude, 'claude-opus-5-5');
    await DepotCours(base).reglerModele(coursId, GammeModele.economique);
    final fin = generateur.lancer(module);
    await jusquAuService();
    expect(service.modeles.single, 'claude-haiku-5-5');
    service.echouer(const ServiceIndisponible());
    await fin;
  });
}
