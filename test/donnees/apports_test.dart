// T-17 : un module validé ouvert aux apports (carte écrite à la main, mot), sans fausser sa rétention ni son état.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/configuration.dart' show seuilConsolidation;
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/donnees/lecture_ressources.dart';
import 'package:strata/donnees/sauvegarde.dart';
import 'package:strata/regles/progression.dart';

import '../aides/cours_revisable.dart';
import '../aides/module_genere.dart';

final fabrique = databaseFactoryFfiNoIsolate;

void main() {
  sqfliteFfiInit();
  late Directory dossier;

  setUp(() => dossier = Directory.systemTemp.createTempSync('strata_apports_'));
  tearDown(() => dossier.deleteSync(recursive: true));

  Future<Database> ouvrir([String nom = 'strata.db', int version = versionSchema]) =>
      ouvrirBase(fabrique: fabrique, chemin: p.join(dossier.path, nom), version: version);

  Future<Map<String, Object?>> carte(Database base, int id) async =>
      (await base.query('carte', where: 'carte_id = ?', whereArgs: [id])).single;

  /// Une carte écrite à la main dans le module, acceptée d'office (US-46), sans ressource ni génération.
  Future<int> carteALaMain(Database base, int module) async {
    final type = (await base.query('type_carte', where: "code = 'question_ouverte'")).single['type_carte_id'];
    return base.insert('carte', {
      'module_id': module,
      'origine': 'main',
      'type_carte_id': type,
      'question': 'Que veut dire « thorough » ?',
      'reponse': 'Minutieux',
      'palier': 'intermediaire',
      'eclaircissement': '',
      'decision': 'acceptee',
    });
  }

  group('T-17 CA-1 : la table des cartes', () {
    test('T-17 CA-1 : une carte écrite à la main n’a ni ressource ni génération', () async {
      final base = await ouvrir();
      addTearDown(base.close);
      final cours = (await DepotCours(base).creer(nom: 'Anglais')).id;
      final module = await creerModuleValide(base, cours, 'Semaine 1');
      final id = await carteALaMain(base, module);
      final lue = await carte(base, id);
      expect((lue['origine'], lue['ressource_id'], lue['generation_id']), ('main', null, null));
    });

    test('T-17 CA-1 : une carte générée garde sa ressource et sa génération, d’origine « generation »', () async {
      final base = await ouvrir();
      addTearDown(base.close);
      final cours = (await DepotCours(base).creer(nom: 'Anglais')).id;
      final module = await creerModuleGenere(base, cours, 'Semaine 1');
      final lignes = await base.query('carte', where: 'module_id = ?', whereArgs: [module]);
      expect(lignes.map((c) => c['origine']).toSet(), {'generation'});
      final modele = Map.of(lignes.first)
        ..remove('carte_id')
        ..['generation_id'] = null;
      await expectLater(base.insert('carte', modele), throwsA(isA<DatabaseException>()));
      final mainAvecRessource = Map.of(lignes.first)
        ..remove('carte_id')
        ..['origine'] = 'main'
        ..['generation_id'] = null;
      await expectLater(base.insert('carte', mainAvecRessource), throwsA(isA<DatabaseException>()));
    });

    test('T-17 CA-1 : la mise à jour recopie les cartes à l’identique, révisions et contrôles gardés', () async {
      final ancienne = await ouvrir('strata.db', 11);
      final cours = (await DepotCours(ancienne).creer(nom: 'Statistiques')).id;
      final module = await creerModuleValide(ancienne, cours, 'Module 1');
      final premiere = (await ancienne.query('carte', where: 'module_id = ?', whereArgs: [module])).first;
      final seance = await ancienne.insert('seance', {
        'cours_id': cours,
        'date_jour': '2026-12-07',
        'nb_cartes_prevues': 1,
      });
      await ancienne.insert('revision', {
        'carte_id': premiere['carte_id'],
        'seance_id': seance,
        'resultat': 'bien',
        'duree_secondes': 8,
      });
      final avant = await ancienne.query('carte', orderBy: 'carte_id');
      await ancienne.close();

      final base = await ouvrir();
      addTearDown(base.close);
      expect(await base.getVersion(), versionSchema);
      final apres = await base.query('carte', orderBy: 'carte_id');
      expect(apres, hasLength(avant.length));
      for (final (i, a) in avant.indexed) {
        for (final MapEntry(:key, :value) in a.entries) {
          expect(apres[i][key], value, reason: 'carte ${a['carte_id']}, $key');
        }
        expect(apres[i]['origine'], 'generation');
      }
      expect(await base.query('revision'), hasLength(1));
      expect(await base.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      await expectLater(
        base.insert('revision', {'carte_id': 9999, 'seance_id': seance, 'resultat': 'bien', 'duree_secondes': 1}),
        throwsA(isA<DatabaseException>()),
        reason: 'les identifiants externes sont de nouveau contrôlés',
      );
    });
  });

  test('T-17 CA-2 : le type « mot », sans sections, accepté en apport ; les fichiers ne le sont pas', () async {
    final base = await ouvrir();
    addTearDown(base.close);
    final types = {for (final t in await base.query('type_ressource')) t['code']: (t['structure'], t['apport'])};
    expect(types, {
      'pdf': (1, 0),
      'notebook': (1, 0),
      'markdown': (1, 0),
      'mot': (0, 1),
      'sujet': (0, 1),
      'photos': (1, 0),
    });
    expect(
      [for (final (code, _) in await DepotRessources(base).types()) code],
      ['pdf', 'notebook', 'markdown'],
      reason: 'le sélecteur de fichiers ne propose ni « mot » ni « photos » (US-82)',
    );
  });

  group('T-17 CA-3 : RG-06 assouplie', () {
    late Database base;
    late DepotRessources ressources;
    late int cours;
    setUp(() async {
      base = await ouvrir();
      ressources = DepotRessources(base);
      cours = (await DepotCours(base).creer(nom: 'Anglais')).id;
    });
    tearDown(() => base.close());

    test('T-17 CA-3 : un mot entre dans un module validé, ou en préparation', () async {
      final valide = await creerModuleValide(base, cours, 'Semaine 1');
      final r = await ressources.ajouterApport(valide, codeType: 'mot', titre: 'thorough', contenu: 'thorough');
      expect((r.titre, r.codeType, r.nbSections), ('thorough', 'mot', 0));
      final brouillon = (await DepotModules(base).creer(coursId: cours, nom: 'Semaine 2')).id;
      await ressources.ajouterApport(brouillon, codeType: 'mot', titre: 'bank', contenu: 'bank : la rive');
      expect([for (final r in await ressources.lister(brouillon)) r.titre], ['bank']);
    });

    test('T-17 CA-3 : un module généré, en attente de vérification, refuse un apport', () async {
      final genere = await creerModuleGenere(base, cours, 'Semaine 1');
      await expectLater(
        ressources.ajouterApport(genere, codeType: 'mot', titre: 'thorough', contenu: 'thorough'),
        throwsA(isA<ModuleFige>()),
      );
    });

    test(
      'T-17 CA-3 : un fichier reste refusé dans un module validé, et un type de fichier n’est pas un apport',
      () async {
        final valide = await creerModuleValide(base, cours, 'Semaine 1');
        await expectLater(
          ressources.ajouter(
            valide,
            const RessourceLue(codeType: 'markdown', nomFichier: 'notes.md', contenu: 'Texte', sections: []),
          ),
          throwsA(isA<ModuleFige>()),
        );
        await expectLater(
          ressources.ajouterApport(valide, codeType: 'pdf', titre: 'cours.pdf', contenu: 'Texte'),
          throwsA(isA<ModuleFige>()),
        );
      },
    );
  });

  group('T-17 CA-4 : « à consolider » se juge sur les cartes vues', () {
    Retention retention({required int retenu, required int vu, required int total}) =>
        Retention(total: total, retenu: retenu, vu: vu, cartes: total, vues: vu, retenues: retenu);

    test('T-17 CA-4 : des cartes jamais vues ne font pas passer un module maîtrisé à consolider', () {
      // 8 retenues sur 10 vues, 6 nouvelles : 50 % de l'ensemble, 80 % des cartes vues.
      final r = retention(retenu: 8, vu: 10, total: 16);
      expect(r.atteint(seuilConsolidation), isFalse, reason: 'la jauge, elle, compte toutes les cartes');
      expect(etatApres(EtatProgression.maitrise, r), EtatProgression.maitrise);
    });

    test('T-17 CA-4 : sous 70 % des cartes vues, il passe à consolider', () {
      expect(etatApres(EtatProgression.maitrise, retention(retenu: 6, vu: 10, total: 16)), EtatProgression.aConsolider);
    });
  });

  group('T-17 CA-5 : un module maîtrisé qui reçoit une carte', () {
    late Database base;
    late int cours;
    late int premier;
    late int deuxieme;
    final quand = DateTime.utc(2026, 12, 7, 9);
    setUp(() async {
      base = await ouvrir();
      cours = (await DepotCours(base).creer(nom: 'Anglais')).id;
      premier = await creerModuleValide(base, cours, 'Semaine 1');
      deuxieme = await creerModuleValide(base, cours, 'Semaine 2');
      await base.update('module', {'etat_progression': 'maitrise'}, where: 'module_id = ?', whereArgs: [premier]);
      await base.update('module', {'etat_progression': 'debloque'}, where: 'module_id = ?', whereArgs: [deuxieme]);
      await base.update('carte', {'etat_memorisation': 'revision', 'stabilite': 30.0, 'difficulte': 5.0});
    });
    tearDown(() => base.close());

    Future<String> etat(int module) async =>
        (await base.query('module', where: 'module_id = ?', whereArgs: [module])).single['etat_progression']! as String;

    test('T-17 CA-5 : il redevient débloqué, au journal hors séance, et le suivant reste débloqué', () async {
      await carteALaMain(base, premier);
      expect(await rouvrirApresApport(base, premier, quand: quand), isTrue);
      expect(await etat(premier), 'debloque');
      expect(await etat(deuxieme), 'debloque');
      final ligne = (await base.query('changement_etat')).single;
      expect(
        (ligne['module_id'], ligne['ancien_etat'], ligne['nouvel_etat'], ligne['seance_id'], ligne['a_la_main']),
        (premier, 'maitrise', 'debloque', null, 0),
      );
    });

    test('T-17 CA-5 : sans carte nouvelle acceptée, ou pas maîtrisé, rien ne change', () async {
      expect(await rouvrirApresApport(base, premier, quand: quand), isFalse, reason: 'aucune carte nouvelle');
      await carteALaMain(base, deuxieme);
      expect(await rouvrirApresApport(base, deuxieme, quand: quand), isFalse, reason: 'débloqué, pas maîtrisé');
      expect(await etat(premier), 'maitrise');
      expect(await base.query('changement_etat'), isEmpty);
    });
  });

  test('T-17 CA-6 : une sauvegarde d’avant la version 12 se restaure avec les mêmes cartes', () async {
    final chemin = p.join(dossier.path, 'ancienne.db');
    final ancienne = await ouvrirBase(fabrique: fabrique, chemin: chemin, version: 11);
    final cours = (await DepotCours(ancienne).creer(nom: 'Statistiques')).id;
    await creerModuleValide(ancienne, cours, 'Module 1');
    final avant = [for (final c in await ancienne.query('carte', orderBy: 'carte_id')) c['question']];
    await ancienne.close();
    final octets = await File(chemin).readAsBytes();

    final actuelle = await ouvrir();
    final restauree = await remplacerBase(actuelle, octets, fabrique: fabrique);
    addTearDown(restauree.close);
    expect(await restauree.getVersion(), versionSchema);
    expect([for (final c in await restauree.query('carte', orderBy: 'carte_id')) c['question']], avant);
  });

  test('T-17 CA-7 : une génération terminée garde ses jetons ; une génération d’avant n’en a pas', () async {
    final base = await ouvrir();
    addTearDown(base.close);
    final cours = (await DepotCours(base).creer(nom: 'Anglais')).id;
    final module = await creerModuleGenere(base, cours, 'Semaine 1');
    expect((await base.query('generation')).single['jetons_sortie'], isNull);
    final generations = DepotGenerations(base);
    final autre = (await DepotModules(base).creer(coursId: cours, nom: 'Semaine 2')).id;
    await DepotRessources(base).ajouterApport(autre, codeType: 'mot', titre: 'thorough', contenu: 'thorough');
    final g = await generations.commencer(moduleId: autre, serviceIa: 'claude-sonnet-5-5');
    await generations.terminer(
      g,
      cartes: const [],
      serviceIa: 'claude-sonnet-5-5',
      jetonsEntree: 2500,
      jetonsSortie: 1400,
    );
    final ligne = (await base.query('generation', where: 'generation_id = ?', whereArgs: [g])).single;
    expect((ligne['jetons_entree'], ligne['jetons_sortie']), (2500, 1400));
    expect(module, isNot(autre));
  });
}
