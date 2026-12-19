// US-82 : transcrire les photos d'un cours imprimé, côté règles (appels, relance, arrêt, ressource, doubles). Le
// service d'IA est une doublure.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/donnees/langues.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/donnees/service_ia.dart';
import 'package:strata/regles/transcription.dart';

import '../aides/cle.dart';
import '../aides/service_ia.dart';

final photo1 = Uint8List.fromList([1, 2, 3]);
final photo2 = Uint8List.fromList([4, 5, 6]);
final photo3 = Uint8List.fromList([7, 8, 9]);

/// Une image réduite en gris : un dégradé décalé de [decalage], plus un [bruit] sur quelques points.
List<int> gris(int decalage, {int bruit = 0}) => [
  for (var i = 0; i < largeurEmpreinte * hauteurEmpreinte; i++)
    ((i * 37 + decalage * 101) % 251) + (i % 9 == 0 ? bruit : 0),
];

void main() {
  sqfliteFfiInit();
  late Database base;
  late ServiceIaFactice service;
  late DepotCle depotCle;
  late Transcripteur transcripteur;
  late List<Duration> attentes;
  late int moduleId;
  late Cours cours;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    service = ServiceIaFactice();
    attentes = [];
    cours = await DepotCours(base).creer(nom: 'Méthode');
    moduleId = (await DepotModules(base).creer(coursId: cours.id, nom: 'Lean Canvas')).id;
    depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    transcripteur = Transcripteur(
      base: base,
      service: service,
      depotCle: depotCle,
      attendre: (d) async => attentes.add(d),
    );
  });

  tearDown(() => base.close());

  /// Répond [texte] à l'appel en attente, puis laisse la boucle passer à la page suivante.
  Future<void> repondre(String texte) async {
    await pumpEventQueue();
    service.repondre(texte, modele: 'claude-sonnet-5-5', jetonsEntree: 1800, jetonsSortie: 1050);
    await pumpEventQueue();
  }

  test('US-82 CA-4 : chaque photo part en un appel, avec la consigne, le modèle et l’effort choisis', () async {
    final suivi = <(int, EtatPage)>[];
    final fin = transcripteur.transcrire([photo1, photo2], moduleId: moduleId, suivi: (p, e) => suivi.add((p, e)));
    await repondre('# Le Lean Canvas\nUne page.');
    await repondre('## Bloc 1\nLe problème.');
    expect(await fin, ['# Le Lean Canvas\nUne page.', '## Bloc 1\nLe problème.']);
    expect(service.images, [photo1, photo2]);
    expect(service.modeles, ['claude-sonnet-5-5', 'claude-sonnet-5-5'], reason: '« Équilibré » sans choix');
    expect(service.efforts, ['low', 'low']);
    expect(service.appels.first.consigne, consigneTranscription);
    expect(suivi, [(0, EtatPage.enCours), (0, EtatPage.faite), (1, EtatPage.enCours), (1, EtatPage.faite)]);
  });

  test('US-82 CA-4 : « Arrêter » garde les pages déjà transcrites', () async {
    final annulation = Annulation();
    final fin = transcripteur.transcrire([photo1, photo2, photo3], moduleId: moduleId, annulation: annulation);
    await repondre('# Page 1');
    annulation.annuler();
    expect(await fin, ['# Page 1', null, null]);
    expect(service.appels, hasLength(2), reason: 'l’appel de la page 2 est coupé, la page 3 ne part pas');
  });

  test('US-82 CA-6 : une page en échec se relance seule une fois, puis est laissée', () async {
    final suivi = <(int, EtatPage)>[];
    final fin = transcripteur.transcrire([photo1, photo2], moduleId: moduleId, suivi: (p, e) => suivi.add((p, e)));
    await pumpEventQueue();
    service.echouer(const ServiceIndisponible());
    await pumpEventQueue();
    service.echouer(const SansConnexion());
    await repondre('# Page 2');
    expect(await fin, [null, '# Page 2']);
    expect(attentes, [delaiNouvelEssai]);
    expect(suivi.where((s) => s.$1 == 0).map((s) => s.$2), [
      EtatPage.enCours,
      EtatPage.nouvelEssai,
      EtatPage.enCours,
      EtatPage.echec,
    ]);
  });

  test('US-82 CA-6 : une clé refusée arrête tout ; sans clé d’accès, rien ne part', () async {
    final fin = transcripteur.transcrire([photo1, photo2], moduleId: moduleId);
    await pumpEventQueue();
    service.echouer(const CleRefuseeParLeService());
    await expectLater(fin, throwsA(isA<CleRefuseeParLeService>()));

    depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    transcripteur = Transcripteur(base: base, service: service, depotCle: depotCle);
    await expectLater(transcripteur.transcrire([photo1], moduleId: moduleId), throwsA(isA<TranscriptionSansCle>()));
    expect(service.appels, hasLength(1));
  });

  test('US-82 CA-3 : l’avertissement vaut pour Medium et Small, pas pour Large ni Claude', () {
    expect(avertissementModele('mistral-medium-latest'), startsWith('Medium peut oublier'));
    expect(avertissementModele('mistral-small-latest'), startsWith('Small peut oublier'));
    expect(avertissementModele('mistral-large-latest'), isNull);
    expect(avertissementModele('claude-haiku-5-5'), isNull);
  });

  test('US-82 CA-3 : avec une clé Mistral, le modèle Mistral choisi pour le cours transcrit', () async {
    depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    transcripteur = Transcripteur(base: base, service: service, depotCle: depotCle);
    await depotCle.enregistrer('mstrl_cle-essai-1234');
    expect(await transcripteur.modele(moduleId, Fournisseur.mistral), 'mistral-medium-latest');
    await DepotCours(base).reglerModele(cours.id, GammeModele.qualite);
    final fin = transcripteur.transcrire([photo1], moduleId: moduleId);
    await repondre('# Page');
    expect(await fin, ['# Page']);
    expect(service.modeles.single, 'mistral-large-latest');
  });

  test('US-82 CA-5 : les pages forment une ressource « Photos », découpée d’après ses titres', () async {
    final pages = ['# Le Lean Canvas\nIl tient sur une page.', '## Bloc 1 – Problème\nTrois problèmes.', ''];
    final nom = titreDeTranscription(pages.first);
    expect(nom, 'Le Lean Canvas');
    final lue = ressourceDesPages(pages, nom: nom);
    expect(lue.codeType, 'photos');
    expect(lue.nomFichier, 'Le Lean Canvas');
    expect([for (final s in lue.sections) s.titre], ['Le Lean Canvas', 'Bloc 1 – Problème']);
    expect(lue.contenu, contains('Trois problèmes.'));

    final depot = DepotRessources(base);
    final ressource = await depot.ajouter(moduleId, lue);
    expect(ressource.libelleType, 'Photos');
    expect(ressource.nbSections, 2);
    expect(await depot.dejaPresent(moduleId, 'le lean canvas'), isTrue);
    expect(await depot.contenu(ressource.id), contains('Trois problèmes.'));
  });

  test('US-82 CA-5 : le nom vient du premier titre, sans marques ; un nom déjà pris reçoit un numéro', () {
    expect(
      titreDeTranscription('Texte avant.\n\n## **1. Qu’est-ce que le Lean Canvas ?**\n# Autre'),
      '1. Qu’est-ce que le Lean Canvas ?',
    );
    expect(titreDeTranscription('Pas de titre.'), '');
    final pris = {'Lean', 'Lean (2)'};
    expect(nomDisponible('Lean', pris.contains), 'Lean (3)');
    expect(nomDisponible('Autre', pris.contains), 'Autre');
  });

  test('US-82 CA-2 : la même page photographiée deux fois est signalée, pas deux pages différentes', () {
    final a = empreinte(gris(0));
    final aBis = empreinte(gris(0, bruit: 3));
    final b = empreinte(gris(7));
    expect(ecartEmpreintes(a, aBis), lessThanOrEqualTo(seuilDouble));
    expect(ecartEmpreintes(a, b), greaterThan(seuilDouble));
    expect(photosEnDouble([a, b, null, aBis]), [null, null, null, 0]);
  });

  test(
    'US-82 CA-3 : le modèle est celui du cours, sinon celui de Paramètres, sinon « Équilibré » ; l’effort est bas',
    () async {
      expect(
        await transcripteur.modele(moduleId, Fournisseur.claude),
        'claude-sonnet-5-5',
        reason: '« Équilibré » sans choix',
      );
      await DepotParametres(base).reglerModele(Fournisseur.claude, 'claude-haiku-5-5');
      expect(await transcripteur.modele(moduleId, Fournisseur.claude), 'claude-haiku-5-5');
      await DepotCours(base).reglerModele(cours.id, GammeModele.qualite);
      expect(await transcripteur.modele(moduleId, Fournisseur.claude), 'claude-opus-5-5');
      final fin = transcripteur.transcrire([photo1], moduleId: moduleId);
      await repondre('# Page');
      await fin;
      expect(service.modeles.single, 'claude-opus-5-5');
      expect(service.efforts.single, effortTranscription);
    },
  );
}
