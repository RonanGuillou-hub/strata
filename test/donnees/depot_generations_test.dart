// US-05 et US-06 : enregistrer une génération et ses cartes (DepotGenerations). Base en mémoire sur le PC.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/consignes.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/donnees/lecture_ressources.dart';

import '../aides/module_genere.dart';

RessourceLue lue(String nom, int sections) => RessourceLue(
  codeType: 'pdf',
  nomFichier: nom,
  contenu: 'Texte de $nom',
  sections: [
    for (var i = 1; i <= sections; i++) SectionLue(rang: i, niveau: 1, titre: '$nom $i', contenu: 'Contenu $nom $i'),
  ],
);

CarteGeneree carte(SectionDuModule section, {String type = 'question_ouverte', String palier = 'simple'}) =>
    CarteGeneree(
      section: section,
      type: type,
      question: 'Question sur ${section.titre} ?',
      reponse: 'Réponse',
      propositions: type == 'qcm' ? const ['Réponse', 'B', 'C', 'D'] : null,
      palier: palier,
      eclaircissement: 'Parce que.',
    );

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotGenerations depot;
  late int module;
  late int coursId;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotGenerations(base);
    final cours = await DepotCours(base).creer(nom: 'Python');
    coursId = cours.id;
    module = (await DepotModules(base).creer(coursId: cours.id, nom: 'Preprocessing')).id;
    await DepotRessources(base).ajouter(module, lue('B-cours.pdf', 2));
    await DepotRessources(base).ajouter(module, lue('A-annexe.pdf', 1));
  });
  tearDown(() => base.close());

  Future<String> etat() async =>
      (await base.query('module', where: 'module_id = ?', whereArgs: [module])).single['etat_preparation']! as String;

  test(
    'US-05 CA-3 : les sections du module sont numérotées de 1 à n, dans l’ordre des ressources puis de leur rang',
    () async {
      final sections = await depot.sections(module);
      expect(sections.map((s) => s.numero), [1, 2, 3]);
      expect(sections.map((s) => s.titre), ['B-cours.pdf 1', 'B-cours.pdf 2', 'A-annexe.pdf 1']);
      expect(sections.first.contenu, 'Contenu B-cours.pdf 1');
    },
  );

  test('US-05 CA-3 : la génération part de la consigne en vigueur et des motifs de rejet', () async {
    final consigne = await depot.consigneEnVigueur();
    expect(consigne.numeroVersion, '1.0');
    expect(consigne.contenu, consigneV1);
    final motifs = await depot.motifs();
    expect(motifs, hasLength(4));
    expect(motifs.map((m) => m.libelle), everyElement(isNotEmpty));
    expect(motifs.map((m) => m.definition), contains(definitionFausse));
  });

  test('US-05 CA-2 : une génération terminée enregistre ses cartes, et le module passe à « généré »', () async {
    final sections = await depot.sections(module);
    final id = await depot.commencer(moduleId: module, serviceIa: 'claude-opus-5-5');
    expect(await depot.enCours(module), id);

    await depot.terminer(
      id,
      cartes: [
        carte(sections[0]),
        carte(sections[2], type: 'qcm', palier: 'expert'),
      ],
      serviceIa: 'claude-opus-5-5',
    );

    expect(await etat(), 'genere');
    expect(await depot.enCours(module), isNull);
    final g = (await base.query('generation')).single;
    expect(g['issue'], 'terminee');
    expect(g['nb_cartes_produites'], 2);
    expect(g['date_fin'], isNotNull);
    expect(g['service_ia'], 'claude-opus-5-5');
    expect(g['consigne_id'], (await depot.consigneEnVigueur()).id);

    final cartes = await base.rawQuery(
      'SELECT c.*, t.code AS type FROM carte c JOIN type_carte t USING (type_carte_id) ORDER BY carte_id',
    );
    expect(cartes, hasLength(2));
    expect(cartes[0]['type'], 'question_ouverte');
    expect(cartes[0]['section_id'], sections[0].id);
    expect(cartes[0]['ressource_id'], sections[0].ressourceId);
    expect(cartes[0]['propositions'], isNull);
    expect(cartes[0]['decision'], 'a_verifier');
    expect(cartes[0]['generation_id'], id);
    expect(cartes[1]['type'], 'qcm');
    expect(cartes[1]['section_id'], sections[2].id);
    expect(jsonDecode(cartes[1]['propositions']! as String), ['Réponse', 'B', 'C', 'D']);
    expect(cartes[1]['palier'], 'expert');
    expect(cartes[1]['palier_corrige'], isNull);
    expect(cartes[1]['eclaircissement'], 'Parce que.');
  });

  test('US-05 CA-12 : généré, le module passe après les modules figés, devant ceux en préparation, et prend '
      'le déblocage s’il devient premier', () async {
    final modules = DepotModules(base);
    final coursId =
        (await base.query('module', where: 'module_id = ?', whereArgs: [module])).single['cours_id']! as int;
    final avant = await modules.creer(coursId: coursId, nom: 'Avant');
    final dernier = await modules.creer(coursId: coursId, nom: 'Dernier');
    // Preprocessing (en préparation) est premier ; on génère « Dernier », troisième.
    await DepotRessources(base).ajouter(dernier.id, lue('C.pdf', 1));
    final sections = await depot.sections(dernier.id);
    final id = await depot.commencer(moduleId: dernier.id, serviceIa: 'claude-opus-5-5');
    await depot.terminer(id, cartes: [carte(sections.first)], serviceIa: 'claude-opus-5-5');

    var liste = await modules.lister(coursId);
    expect([for (final m in liste) m.nom], ['Dernier', 'Preprocessing', 'Avant']);
    expect([for (final m in liste) m.rang], [1, 2, 3]);
    expect(
      [for (final m in liste) m.etatProgression],
      [EtatProgression.debloque, EtatProgression.bloque, EtatProgression.bloque],
    );

    // Un second module généré se range à la suite du premier, pas devant.
    await DepotRessources(base).ajouter(avant.id, lue('D.pdf', 1));
    final id2 = await depot.commencer(moduleId: avant.id, serviceIa: 'claude-opus-5-5');
    await depot.terminer(id2, cartes: [carte((await depot.sections(avant.id)).first)], serviceIa: 'claude-opus-5-5');
    liste = await modules.lister(coursId);
    expect([for (final m in liste) m.nom], ['Dernier', 'Avant', 'Preprocessing']);
    expect(liste.first.etatProgression, EtatProgression.debloque);
  });

  test('US-05 CA-10 : une génération arrêtée ou échouée n’a aucune carte, et le module reste en préparation', () async {
    for (final issue in [IssueGeneration.interrompue, IssueGeneration.echouee]) {
      final id = await depot.commencer(moduleId: module, serviceIa: 'claude-opus-5-5');
      await depot.abandonner(id, issue);
      final g = (await base.query('generation', where: 'generation_id = ?', whereArgs: [id])).single;
      expect(g['issue'], issue.name);
      expect(g['date_fin'], isNotNull);
    }
    expect(await base.query('carte'), isEmpty);
    expect(await etat(), 'en_preparation');
    expect(await depot.enCours(module), isNull);
  });

  test('US-05 CA-7 : une génération restée « en cours » (application fermée) est marquée interrompue', () async {
    await depot.commencer(moduleId: module, serviceIa: 'claude-opus-5-5');
    expect(await depot.nettoyerInterrompues(), 1);
    expect((await base.query('generation')).single['issue'], 'interrompue');
    expect(await base.query('carte'), isEmpty);
    expect(await etat(), 'en_preparation');
  });

  test('US-05 CA-3 : la base refuse un palier hors liste', () async {
    final sections = await depot.sections(module);
    final id = await depot.commencer(moduleId: module, serviceIa: 'claude-opus-5-5');
    await expectLater(
      depot.terminer(
        id,
        cartes: [carte(sections[0], palier: 'facile')],
        serviceIa: 'claude-opus-5-5',
      ),
      throwsA(isA<DatabaseException>()),
    );
    expect(await base.query('carte'), isEmpty, reason: 'rien n’est enregistré à moitié');
    expect(await etat(), 'en_preparation');
  });

  /// Un module voisin du même cours, généré (trois cartes) puis vérifié : la première acceptée, la deuxième rejetée
  /// « en double », la troisième acceptée avec un palier corrigé.
  Future<int> moduleVerifie(int cours, String nom) async {
    final id = await creerModuleGenere(base, cours, nom);
    final cartes = [
      for (final l in await base.query('carte', where: 'module_id = ?', whereArgs: [id], orderBy: 'carte_id'))
        l['carte_id']! as int,
    ];
    final verification = DepotVerification(base);
    await verification.accepter(cartes[0]);
    await verification.rejeter(cartes[1], 'en_double');
    await verification.corrigerPalier(cartes[2], 'expert');
    await verification.accepter(cartes[2]);
    return id;
  }

  test('US-06 CA-1 : un cours sans carte décidée ne donne pas de leçons', () async {
    await creerModuleGenere(base, coursId, 'Pas encore vérifié');
    final lecons = await depot.lecons(module);
    expect(lecons.acceptees + lecons.rejetees, 0);
    expect(lecons.estVide, isTrue);
  });

  test('US-06 CA-1 : les leçons viennent des cartes décidées des autres modules du même cours', () async {
    await moduleVerifie(coursId, 'Bases');
    final autre = await DepotCours(base).creer(nom: 'Statistiques');
    await moduleVerifie(autre.id, 'Lois');
    final lecons = await depot.lecons(module);
    expect(lecons.acceptees, 2);
    expect(lecons.rejetees, 1, reason: 'les cartes d’un autre cours ne comptent pas');
    expect(lecons.rejets, [(question: 'Question 2 ?', reponse: 'Réponse 2', motif: 'En double')]);
    expect(lecons.regles, ['Ne pas produire deux cartes qui demandent la même chose, même formulées autrement.']);
    expect(lecons.exemples.map((e) => e.question), [
      'Question 3 ?',
      'À quel moment faut-il faire le train/test split ?',
    ], reason: 'les plus récentes d’abord');
    expect(lecons.paliers, [(question: 'Question 3 ?', propose: 'simple', corrige: 'expert')]);
  });

  test(
    'US-06 CA-2 : les questions du cours sont celles des autres modules du cours, toutes décisions comprises',
    () async {
      await moduleVerifie(coursId, 'Bases');
      final autre = await DepotCours(base).creer(nom: 'Statistiques');
      await creerModuleGenere(base, autre.id, 'Lois');
      expect(await depot.questionsDuCours(module), [
        'À quel moment faut-il faire le train/test split ?',
        'Question 2 ?',
        'Question 3 ?',
      ]);
    },
  );

  test('US-06 CA-3 : une génération terminée enregistre le nombre de doublons écartés', () async {
    final sections = await depot.sections(module);
    final id = await depot.commencer(moduleId: module, serviceIa: 'claude-opus-5-5');
    await depot.terminer(id, cartes: [carte(sections[0])], serviceIa: 'claude-opus-5-5', doublons: 2);
    expect((await base.query('generation')).single['nb_doublons_ecartes'], 2);
  });
}
