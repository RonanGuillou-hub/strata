// US-86 : le fichier d'échange d'un cours, écrit par un Strata et lu par un autre. Deux bases en mémoire : celle qui
// envoie, celle qui reçoit.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/donnees/echange_cours.dart';

import '../aides/cours_revisable.dart';
import '../aides/module_genere.dart';

void main() {
  sqfliteFfiInit();
  late Database envoie;
  late Database recoit;

  late Directory dossier;

  // Deux bases distinctes : les bases en mémoire du même chemin n'en font qu'une.
  setUp(() async {
    dossier = Directory.systemTemp.createTempSync('us86');
    envoie = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    recoit = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: '${dossier.path}/recoit.db');
  });
  tearDown(() async {
    await envoie.close();
    await recoit.close();
    dossier.deleteSync(recursive: true);
  });

  /// Python : deux modules validés de trois cartes acceptées, puis un module généré dont une seule est acceptée.
  Future<int> coursPython() async {
    final cours = (await DepotCours(envoie).creer(nom: 'Python', description: 'Le cours écrit')).id;
    await creerModuleValide(envoie, cours, 'Numpy');
    await creerModuleValide(envoie, cours, 'Preprocessing');
    final enCours = await creerModuleGenere(envoie, cours, 'Clustering');
    final premiere = (await envoie.query('carte', where: 'module_id = ?', whereArgs: [enCours])).first;
    await DepotVerification(envoie).accepter(premiere['carte_id']! as int);
    return cours;
  }

  /// Un cours de langue : un module validé, un mot et ses deux cartes acceptées, d'où un exercice fabriqué.
  Future<int> coursAnglais() async {
    final depot = DepotCours(envoie);
    final cours = (await depot.reglerLangueApprise((await depot.creer(nom: 'Londres')).id, 'en')).id;
    await depot.reglerNiveau(cours, 'B2');
    // La phrase à trous, un exercice que Strata fabrique d'après la carte de reconnaissance (US-53).
    await envoie.rawUpdate("UPDATE cours SET types_carte = 'reconnaissance,sens,phrase_a_trous' WHERE cours_id = ?", [
      cours,
    ]);
    final module = (await DepotModules(envoie).creer(coursId: cours, nom: 'Semaine 1')).id;
    final mot = await DepotMots(envoie).ajouter(module, 'to wear', sens: 'porter');
    final generations = DepotGenerations(envoie);
    final g = await generations.commencer(moduleId: module, serviceIa: 'claude', sujet: 'mot');
    await generations.terminer(
      g,
      serviceIa: 'claude',
      cartes: [
        CarteGeneree(
          motId: mot.id,
          type: 'reconnaissance',
          question: 'to wear',
          reponse: 'porter (un vêtement)\nShe wears a red coat.\n« Elle porte un manteau rouge. »',
          propositions: null,
          palier: 'simple',
          eclaircissement: 'Usage.',
        ),
        CarteGeneree(
          motId: mot.id,
          type: 'sens',
          question: 'porter',
          reponse: 'to wear',
          propositions: const ['to wear', 'to carry', 'to bring', 'to hold'],
          palier: 'simple',
          eclaircissement: 'Usage.',
        ),
      ],
    );
    final verification = DepotVerification(envoie);
    for (final c in await envoie.query('carte', where: 'module_id = ?', whereArgs: [module])) {
      await verification.accepter(c['carte_id']! as int);
    }
    await verification.valider(module);
    final exercices = await envoie.query('carte', where: "origine = 'exercice'");
    expect(exercices, hasLength(1), reason: 'la phrase à trous, fabriquée chez celui qui envoie');
    return cours;
  }

  Map<String, Object?> contenu(Uint8List octets) => jsonDecode(utf8.decode(octets)) as Map<String, Object?>;

  test('US-86 CA-2 : le fichier porte le cours, ses modules dans l’ordre et leurs cartes acceptées', () async {
    final octets = await exporterCours(envoie, await coursPython());
    final fichier = contenu(octets);
    expect(fichier['format'], 'strata-cours');
    expect((fichier['cours']! as Map)['nom'], 'Python');
    expect((fichier['cours']! as Map)['description'], 'Le cours écrit');
    final modules = (fichier['modules']! as List).cast<Map<String, Object?>>();
    expect([for (final m in modules) m['nom']], ['Numpy', 'Preprocessing', 'Clustering']);
    expect([for (final m in modules) (m['cartes']! as List).length], [3, 3, 1], reason: 'les cartes acceptées');
    final qcm = (modules.first['cartes']! as List).first as Map<String, Object?>;
    expect(qcm['type'], 'qcm');
    expect(qcm['palier'], 'intermediaire');
    expect(qcm['propositions'], hasLength(4));
    expect(qcm['eclaircissement'], contains('pandas'));
  });

  test('US-86 CA-2 : ni la progression, ni les séances, ni la clé, ni le texte des ressources', () async {
    final texte = utf8.decode(await exporterCours(envoie, await coursPython()));
    for (final absent in ['Before doing any preprocessing', 'Train-test splitting', 'stabilite', 'date_echeance']) {
      expect(texte, isNot(contains(absent)), reason: absent);
    }
    expect(texte, isNot(contains('sk-')));
  });

  test('US-86 CA-2 : un cours de langue envoie ses réglages et ses mots, sans les exercices fabriqués', () async {
    final fichier = contenu(await exporterCours(envoie, await coursAnglais()));
    final cours = fichier['cours']! as Map<String, Object?>;
    expect(cours['langue_apprise'], 'en');
    expect(cours['niveau'], 'B2');
    final module = (fichier['modules']! as List).single as Map<String, Object?>;
    expect((module['mots']! as List).single, containsPair('titre', 'to wear'));
    final types = [for (final c in module['cartes']! as List) (c as Map)['type']];
    expect(types, ['reconnaissance', 'sens'], reason: 'l’exercice se fabrique chez celui qui reçoit');
  });

  test('US-86 CA-3 : l’aperçu dit le cours, ses modules et ses cartes', () async {
    final recu = await lireEchange(recoit, await exporterCours(envoie, await coursPython()));
    expect(recu.nom, 'Python');
    expect(recu.nomFinal, 'Python');
    expect(recu.deLangue, isFalse);
    expect([for (final m in recu.modules) (m.nom, m.cartes)], [('Numpy', 3), ('Preprocessing', 3), ('Clustering', 1)]);
    expect(recu.cartes, 7);
    expect(recu.partage.day, DateTime.now().day);
  });

  test('US-86 CA-4 : importées, les cartes sont prêtes à réviser et les modules suivent le déblocage', () async {
    final recu = await lireEchange(recoit, await exporterCours(envoie, await coursPython()));
    final id = await importerCours(recoit, recu);
    final cours = await DepotCours(recoit).lire(id);
    expect(cours.nom, 'Python');
    expect(cours.description, 'Le cours écrit');
    final modules = await DepotModules(recoit).lister(id);
    expect([for (final m in modules) m.nom], ['Numpy', 'Preprocessing', 'Clustering']);
    expect(modules.every((m) => m.etatPreparation == EtatPreparation.valide), isTrue);
    expect(modules.first.etatProgression, EtatProgression.debloque);
    expect(modules[1].etatProgression, EtatProgression.bloque);
    final cartes = await recoit.query('carte');
    expect(cartes, hasLength(7));
    expect(cartes.every((c) => c['decision'] == 'acceptee' && c['etat_memorisation'] == 'nouvelle'), isTrue);
    expect(cartes.every((c) => c['origine'] == 'import' && c['ressource_id'] == null), isTrue);
    expect(cartes.first['propositions'], contains('Avant toute transformation'));
  });

  test('US-86 CA-4 : un cours de langue arrive avec ses mots servis et leurs exercices', () async {
    final recu = await lireEchange(recoit, await exporterCours(envoie, await coursAnglais()));
    expect(recu.deLangue, isTrue);
    final id = await importerCours(recoit, recu);
    final cours = await DepotCours(recoit).lire(id);
    expect((cours.langueApprise, cours.niveau), ('en', 'B2'));
    final module = (await DepotModules(recoit).lister(id)).single;
    final mot = (await DepotMots(recoit).lister(module.id)).single;
    expect(mot.mot, 'to wear');
    expect(mot.sens, 'porter');
    expect(mot.enAttente, isFalse, reason: 'ses cartes sont arrivées avec lui');
    final origines = [for (final c in await recoit.query('carte')) c['origine']];
    expect(origines, containsAll(['import', 'exercice']));
  });

  test('US-86 CA-5 : un nom déjà pris donne « Python (2) », puis « Python (3) » ; rien n’est remplacé', () async {
    await DepotCours(recoit).creer(nom: 'Python');
    final octets = await exporterCours(envoie, await coursPython());
    final recu = await lireEchange(recoit, octets);
    expect(recu.nomFinal, 'Python (2)');
    await importerCours(recoit, recu);
    expect((await lireEchange(recoit, octets)).nomFinal, 'Python (3)');
    expect([for (final c in await DepotCours(recoit).lister()) c.nom], unorderedEquals(['Python', 'Python (2)']));
  });

  test('US-86 CA-6 : un fichier abîmé, ou qui n’est pas un cours Strata, est refusé', () async {
    for (final octets in [
      Uint8List.fromList([0x50, 0x4b, 3, 4, 0xff]),
      Uint8List.fromList(utf8.encode('{"format":"autre"}')),
      Uint8List.fromList(utf8.encode('{"format":"strata-cours","version":1,"cours":{}}')),
    ]) {
      await expectLater(
        lireEchange(recoit, octets),
        throwsA(isA<EchangeRefuse>().having((e) => e.plusRecent, 'plus récent', isFalse)),
      );
    }
  });

  test('US-86 CA-6 : un fichier d’une version plus récente de Strata est refusé, avec quoi faire', () async {
    final fichier = contenu(await exporterCours(envoie, await coursPython()))..['version'] = versionEchange + 1;
    final octets = Uint8List.fromList(utf8.encode(jsonEncode(fichier)));
    await expectLater(
      lireEchange(recoit, octets),
      throwsA(isA<EchangeRefuse>().having((e) => e.message, 'message', contains('Mettez Strata à jour'))),
    );
  });

  test('US-86 CA-6 : un type de carte inconnu refuse tout le fichier ; rien n’est ajouté', () async {
    final fichier = contenu(await exporterCours(envoie, await coursPython()));
    ((((fichier['modules']! as List).last as Map)['cartes']! as List).first as Map)['type'] = 'hologramme';
    final octets = Uint8List.fromList(utf8.encode(jsonEncode(fichier)));
    await expectLater(lireEchange(recoit, octets), throwsA(isA<EchangeRefuse>()));
    expect(await recoit.query('cours'), isEmpty);
  });
}
