// US-11 : la série du jour d'un cours, lue dans la base (DepotSeances). Base en mémoire sur le PC.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/regles/repetition_espacee.dart' show Note, RepetitionEspacee;

import '../aides/cours_revisable.dart';
import '../aides/module_genere.dart';

final maintenant = DateTime(2026, 11, 29, 8);

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotSeances depot;
  late int cours;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotSeances(base, horloge: () => maintenant);
    cours = (await DepotCours(base).creer(nom: 'Machine learning')).id;
  });
  tearDown(() => base.close());

  Future<void> debloquer(int module) =>
      base.update('module', {'etat_progression': 'debloque'}, where: 'module_id = ?', whereArgs: [module]);

  test('US-11 CA-2 : 15 cartes à revoir et 20 nouvelles donnent 15 à revoir puis 5 nouvelles', () async {
    final m = await creerModuleValide(base, cours, 'Preprocessing');
    final dates = [for (var i = 0; i < 15; i++) maintenant.subtract(Duration(days: 15 - i))];
    final revoir = await reglerCartes(base, m, nouvelles: 20, echeances: dates);
    final serie = await depot.serieDuJour(cours);
    expect([for (final c in serie.aRevoir) c.id], revoir, reason: 'de la plus en retard à la plus récente');
    expect(serie.nouvelles, hasLength(5));
    expect(serie.taille, 20);
  });

  test('US-11 CA-3 : 3 cartes à revoir et 30 nouvelles donnent 3 à revoir et 10 nouvelles', () async {
    final m = await creerModuleValide(base, cours, 'Preprocessing');
    await reglerCartes(
      base,
      m,
      nouvelles: 30,
      echeances: [for (var i = 1; i <= 3; i++) maintenant.subtract(Duration(days: i))],
    );
    final serie = await depot.serieDuJour(cours);
    expect(serie.aRevoir, hasLength(3));
    expect(serie.nouvelles, hasLength(10));
  });

  test(
    'US-11 RG-25 : une carte due ce soir est déjà dans la série du matin ; une carte due demain n’y est pas',
    () async {
      final m = await creerModuleValide(base, cours, 'Preprocessing');
      final [ceSoir, _] = await reglerCartes(
        base,
        m,
        echeances: [DateTime(2026, 11, 29, 18), DateTime(2026, 11, 30, 7)],
      );
      expect([for (final c in (await depot.serieDuJour(cours)).cartes) c.id], [ceSoir]);
    },
  );

  test('US-11 CA-1 : la série ne prend que les cartes actives des modules validés et débloqués du cours', () async {
    final premier = await creerModuleValide(base, cours, 'Preprocessing');
    final bloque = await creerModuleValide(base, cours, 'Linear regressions');
    await creerModuleGenere(base, cours, 'Classification'); // généré : cartes encore à vérifier
    final autreCours = (await DepotCours(base).creer(nom: 'Python')).id;
    await creerModuleValide(base, autreCours, 'Pandas');
    await base.update(
      'carte',
      {'decision': 'rejetee', 'motif_rejet_id': 1},
      where: 'carte_id = (SELECT MIN(carte_id) FROM carte WHERE module_id = ?)',
      whereArgs: [premier],
    );
    final serie = await depot.serieDuJour(cours);
    expect(serie.parModule, {premier: 2}, reason: 'module bloqué, module généré, autre cours et carte rejetée exclus');
    await debloquer(bloque);
    expect((await depot.serieDuJour(cours)).parModule, {premier: 2, bloque: 3}, reason: 'dans l’ordre des modules');
  });

  test('US-11 CA-4 : une série composée ne change pas quand un module est débloqué ensuite (RG-26, RG-40)', () async {
    final premier = await creerModuleValide(base, cours, 'Preprocessing');
    final second = await creerModuleValide(base, cours, 'Linear regressions');
    final serie = await depot.serieDuJour(cours);
    final avant = [for (final c in serie.cartes) c.id];
    await debloquer(second);
    expect([for (final c in serie.cartes) c.id], avant, reason: 'la série lancée reste la même');
    expect((await depot.serieDuJour(cours)).parModule.keys, containsAll([premier, second]), reason: 'le lendemain');
  });

  test('US-11 CA-6 : un cours à jour donne la date de la prochaine révision et son nombre de cartes', () async {
    final m = await creerModuleValide(base, cours, 'Preprocessing');
    await reglerCartes(
      base,
      m,
      echeances: [DateTime(2026, 11, 30, 9), DateTime(2026, 11, 30, 20), DateTime(2026, 12, 2, 9)],
    );
    expect((await depot.serieDuJour(cours)).estVide, isTrue);
    expect(await depot.revisable(cours), isTrue);
    final prochaine = (await depot.prochaineRevision(cours))!;
    expect(prochaine.jour, DateTime(2026, 11, 30));
    expect(prochaine.nbCartes, 2);
  });

  test('US-11 CA-5 : un cours sans module validé et débloqué n’est pas révisable', () async {
    await creerModuleGenere(base, cours, 'Preprocessing');
    expect(await depot.revisable(cours), isFalse);
    expect((await depot.serieDuJour(cours)).estVide, isTrue);
    expect(await depot.prochaineRevision(cours), isNull);
  });

  test('US-11 CA-1 : les cartes de la série se lisent dans son ordre, avec leur question et leur type', () async {
    await creerModuleValide(base, cours, 'Preprocessing');
    final cartes = await depot.cartes((await depot.serieDuJour(cours)).ids);
    expect(
      [for (final c in cartes) (c.question, c.qcm)],
      [('À quel moment faut-il faire le train/test split ?', true), ('Question 2 ?', false), ('Question 3 ?', false)],
    );
  });

  test(
    'US-11 CA-13 : la ligne de module compte ses cartes de la série du jour, plafond partagé entre modules',
    () async {
      final premier = await creerModuleValide(base, cours, 'Preprocessing');
      final second = await creerModuleValide(base, cours, 'Linear regressions');
      await debloquer(second);
      await reglerCartes(base, premier, nouvelles: 8);
      await reglerCartes(base, second, nouvelles: 8, echeances: [maintenant.subtract(const Duration(days: 1))]);
      final modules = await DepotModules(base, horloge: () => maintenant).lister(cours);
      expect(
        [for (final m in modules) m.cartesDuJour],
        [5, 6],
        reason: '10 nouvelles au plus, à tour de rôle (US-47 CA-6) : 5 + 5, plus 1 à revoir',
      );
    },
  );

  group('US-12 : répondre à un QCM', () {
    late DepotSeances seances;
    late int seance;
    late CarteDeSeance qcm;

    setUp(() async {
      seances = DepotSeances(base, horloge: () => maintenant, fsrs: RepetitionEspacee(flou: false));
      await creerModuleValide(base, cours, 'Preprocessing');
      final serie = await seances.serieDuJour(cours);
      seance = await seances.commencer(cours, serie);
      qcm = (await seances.cartes(serie.ids)).first;
    });

    test('US-12 CA-1 : « Réviser » crée la séance du jour, avec ses cartes prévues', () async {
      final ligne = (await base.query('seance', where: 'seance_id = ?', whereArgs: [seance])).single;
      expect(ligne['cours_id'], cours);
      expect(ligne['date_jour'], '2026-11-29');
      expect(ligne['nb_cartes_prevues'], 3);
      expect(ligne['nb_cartes_revisees'], 0);
      expect(qcm.qcm, isTrue);
      expect(qcm.propositions, hasLength(4));
      expect(qcm.palier, 'intermediaire');
      expect(qcm.section?.titre, 'Train-test splitting');
    });

    test('US-12 CA-2 : la bonne proposition est enregistrée « bien », jugée par l’application', () async {
      final verdict = await seances.repondreQcm(
        seanceId: seance,
        carte: qcm,
        choix: 'Avant toute transformation',
        duree: const Duration(seconds: 7),
      );
      expect(verdict.juste, isTrue);
      final revision = (await base.query('revision')).single;
      expect(revision['resultat'], 'bien');
      expect(revision['reponse_choisie'], 'Avant toute transformation');
      expect(revision['seance_id'], seance);
      final carte = (await base.query('carte', where: 'carte_id = ?', whereArgs: [qcm.id])).single;
      expect(carte['etat_memorisation'], isNot('nouvelle'));
      expect(DateTime.parse(carte['date_echeance']! as String), verdict.echeance);
      expect((await base.query('seance')).single['nb_cartes_revisees'], 1);
    });

    test(
      'US-12 CA-3 : une mauvaise proposition est enregistrée « à revoir », avec la réponse choisie (PO-01)',
      () async {
        final verdict = await seances.repondreQcm(
          seanceId: seance,
          carte: qcm,
          choix: 'Jamais',
          duree: const Duration(seconds: 4),
        );
        expect(verdict.juste, isFalse);
        final revision = (await base.query('revision')).single;
        expect([revision['resultat'], revision['reponse_choisie']], ['a_revoir', 'Jamais']);
      },
    );

    test('US-12 CA-5 : la révision porte sa date, son résultat, sa durée et qui l’a jugée (RG-31)', () async {
      await seances.repondreQcm(seanceId: seance, carte: qcm, choix: 'Jamais', duree: const Duration(seconds: 12));
      final r = (await base.rawQuery('''
        SELECT r.date_creation, r.resultat, r.duree_secondes, t.juge_par FROM revision r
        JOIN carte c ON c.carte_id = r.carte_id JOIN type_carte t ON t.type_carte_id = c.type_carte_id''')).single;
      expect(r['date_creation'], isNotNull);
      expect(r['resultat'], 'a_revoir');
      expect(r['duree_secondes'], 12);
      expect(r['juge_par'], 'application');
    });

    test('US-12 CA-4 : une carte révisée aujourd’hui ne revient pas dans la série avant demain (RG-30)', () async {
      await seances.repondreQcm(seanceId: seance, carte: qcm, choix: 'Jamais', duree: const Duration(seconds: 3));
      final apres = await seances.serieDuJour(cours);
      expect([for (final c in apres.cartes) c.id], isNot(contains(qcm.id)));
      expect(apres.taille, 2);
      final demain = DepotSeances(base, horloge: () => maintenant.add(const Duration(days: 1)));
      expect([for (final c in (await demain.serieDuJour(cours)).cartes) c.id], contains(qcm.id));
    });
  });

  group('US-13 : répondre à une question ouverte', () {
    late DepotSeances seances;
    late int seance;
    late CarteDeSeance ouverte;

    setUp(() async {
      seances = DepotSeances(base, horloge: () => maintenant, fsrs: RepetitionEspacee(flou: false));
      await creerModuleValide(base, cours, 'Preprocessing');
      final serie = await seances.serieDuJour(cours);
      seance = await seances.commencer(cours, serie);
      ouverte = (await seances.cartes(serie.ids))[1];
    });

    test(
      'T-08 CA-6 : une carte juste revient au plus tôt dans 2 jours, même « Hésitant » ; une fausse, demain',
      () async {
        // Une carte nouvelle notée ★★ : FSRS prévoit 1 jour, le plancher le porte à 2 (décision du 1/12/2026).
        final hesitant = await seances.repondreOuverte(
          seanceId: seance,
          carte: ouverte,
          etoiles: 2,
          duree: const Duration(seconds: 9),
        );
        expect(hesitant.echeance.difference(maintenant), const Duration(days: 2));
        final carte = (await base.query('carte', where: 'carte_id = ?', whereArgs: [ouverte.id])).single;
        expect(DateTime.parse(carte['date_echeance']! as String), hesitant.echeance.toUtc());
        await base.update(
          'carte',
          {
            'etat_memorisation': 'nouvelle',
            'date_echeance': null,
            'date_revision': null,
            'stabilite': null,
            'difficulte': null,
            'etape': null,
          },
          where: 'carte_id = ?',
          whereArgs: [ouverte.id],
        );
        final faux = await seances.repondreOuverte(
          seanceId: seance,
          carte: ouverte,
          etoiles: 1,
          duree: const Duration(seconds: 9),
        );
        expect(
          faux.echeance.difference(maintenant),
          const Duration(days: 1),
          reason: 'pas de plancher pour une fausse',
        );
      },
    );

    test('US-13 CA-3 : chaque niveau donne sa note, jugée par l’apprenant, sans réponse choisie', () async {
      for (final (etoiles, code) in [(1, 'a_revoir'), (2, 'difficile'), (3, 'bien'), (4, 'facile')]) {
        await base.delete('revision');
        final verdict = await seances.repondreOuverte(
          seanceId: seance,
          carte: ouverte,
          etoiles: etoiles,
          duree: const Duration(seconds: 9),
        );
        expect(verdict.juste, etoiles > 1, reason: 'US-13 CA-7 : ★ compte comme une fausse');
        final r = (await base.rawQuery('''
          SELECT r.resultat, r.reponse_choisie, r.duree_secondes, t.juge_par FROM revision r
          JOIN carte c ON c.carte_id = r.carte_id JOIN type_carte t ON t.type_carte_id = c.type_carte_id''')).single;
        expect([r['resultat'], r['reponse_choisie'], r['duree_secondes'], r['juge_par']], [code, null, 9, 'apprenant']);
      }
    });

    test('US-13 CA-4 : une carte notée ★ ne revient pas dans la série du jour (RG-30)', () async {
      await seances.repondreOuverte(seanceId: seance, carte: ouverte, etoiles: 1, duree: const Duration(seconds: 3));
      final apres = await seances.serieDuJour(cours);
      expect([for (final c in apres.cartes) c.id], isNot(contains(ouverte.id)));
      expect((await base.query('seance')).single['nb_cartes_revisees'], 1);
    });
  });

  group('US-15 : pause, reprise et fin de séance', () {
    late DepotSeances seances;
    late int moduleId;

    setUp(() async {
      seances = DepotSeances(base, horloge: () => maintenant, fsrs: RepetitionEspacee(flou: false));
      moduleId = await creerModuleValide(base, cours, 'Preprocessing');
    });

    Future<SeanceOuverte> lancer() async {
      await seances.commencer(cours, await seances.serieDuJour(cours));
      return (await seances.seanceDuJour(cours))!;
    }

    Future<List<CarteDeSeance>> cartesDe(SeanceOuverte s) => seances.cartes(s.serie);

    test('US-15 CA-6 : la série est enregistrée au lancement, dans son ordre', () async {
      final serie = await seances.serieDuJour(cours);
      final ouverte = await lancer();
      expect(ouverte.serie, [for (final c in serie.cartes) c.id]);
      expect([ouverte.resultats, ouverte.terminee, ouverte.restantes.taille], [<bool>[], false, 3]);
    });

    test('US-15 CA-6 : reprise, la même séance continue à la première carte non notée', () async {
      final ouverte = await lancer();
      final cartes = await cartesDe(ouverte);
      await seances.repondreQcm(
        seanceId: ouverte.id,
        carte: cartes[0],
        choix: 'Jamais',
        duree: const Duration(seconds: 4),
      );
      final reprise = (await seances.seanceDuJour(cours))!;
      expect(reprise.id, ouverte.id);
      expect(reprise.resultats, [false]);
      expect([for (final c in reprise.restantes.cartes) c.id], ouverte.serie.sublist(1));
      expect(reprise.derniereActivite, maintenant.toUtc());
      expect(await base.query('seance'), hasLength(1), reason: 'une seule séance pour le jour (RG-33)');
    });

    test('US-15 CA-6 : un module débloqué pendant la pause n’entre pas dans la série (RG-26)', () async {
      final ouverte = await lancer();
      final autre = await creerModuleValide(base, cours, 'Training');
      await debloquer(autre);
      final reprise = (await seances.seanceDuJour(cours))!;
      expect(reprise.serie, ouverte.serie);
      expect(reprise.restantes.taille, 3);
      expect(moduleId, isNot(autre));
    });

    test('US-15 CA-5 : la séance compte pour C1 dès la première carte notée', () async {
      final ouverte = await lancer();
      expect((await base.query('seance')).single['comptee'], 0);
      final carte = (await cartesDe(ouverte))[1];
      await seances.repondreOuverte(seanceId: ouverte.id, carte: carte, etoiles: 3, duree: const Duration(seconds: 5));
      expect((await base.query('seance')).single['comptee'], 1);
    });

    test('US-15 CA-4 : la fin est enregistrée, avec la durée des cartes, pauses exclues (RG-32)', () async {
      final ouverte = await lancer();
      final cartes = await cartesDe(ouverte);
      await seances.repondreQcm(
        seanceId: ouverte.id,
        carte: cartes[0],
        choix: 'Jamais',
        duree: const Duration(seconds: 7),
      );
      await seances.repondreOuverte(
        seanceId: ouverte.id,
        carte: cartes[1],
        etoiles: 4,
        duree: const Duration(seconds: 50),
      );
      await seances.repondreOuverte(
        seanceId: ouverte.id,
        carte: cartes[2],
        etoiles: 1,
        duree: const Duration(seconds: 9),
      );
      await seances.terminer(ouverte.id);
      final ligne = (await base.query('seance')).single;
      expect(ligne['date_fin'], maintenant.toUtc().toIso8601String());
      expect(ligne['duree_secondes'], 66);
      final fin = (await seances.seanceDuJour(cours))!;
      expect(
        [fin.terminee, fin.resultats, fin.duree],
        [
          true,
          [false, true, false],
          const Duration(seconds: 66),
        ],
      );
    });

    test('US-15 CA-10 : une séance en pause la veille n’est pas reprise ; une nouvelle série se compose', () async {
      final hier = DepotSeances(base, horloge: () => maintenant.subtract(const Duration(days: 1)));
      await hier.commencer(cours, await hier.serieDuJour(cours));
      expect(await seances.seanceDuJour(cours), isNull);
      expect((await seances.serieDuJour(cours)).taille, 3);
    });
  });

  group('US-26 : le fil des séances', () {
    late int carte;
    late int python;

    setUp(() async {
      final m = await creerModuleValide(base, cours, 'Preprocessing');
      carte = (await base.query('carte', where: 'module_id = ?', whereArgs: [m])).first['carte_id']! as int;
      python = (await DepotCours(base).creer(nom: 'Python')).id;
    });

    /// Une séance du [jour] sur le cours, avec une révision par résultat (true : « bien », false : « à revoir »).
    Future<void> seance(String jour, List<bool> resultats, {int? surCours, int duree = 30, DateTime? debut}) async {
      final id = await base.insert('seance', {
        'cours_id': surCours ?? cours,
        'date_jour': jour,
        'date_debut': ?debut?.toUtc().toIso8601String(),
        'nb_cartes_prevues': resultats.length,
        'nb_cartes_revisees': resultats.length,
        'comptee': resultats.isEmpty ? 0 : 1,
      });
      for (final r in resultats) {
        await base.insert('revision', {
          'carte_id': carte,
          'seance_id': id,
          'resultat': r ? 'bien' : 'a_revoir',
          'duree_secondes': duree,
        });
      }
    }

    test('US-26 CA-1 : les séances passées, du plus récent au plus ancien jour, avec leur cours', () async {
      await seance('2026-11-26', [true, true, false]);
      await seance('2026-11-28', [true]);
      await seance('2026-11-28', [false, false], surCours: python);
      final fil = await depot.fil();
      expect(
        [for (final s in fil) (s.jour, s.cours)],
        [
          (DateTime(2026, 11, 28), 'Machine learning'),
          (DateTime(2026, 11, 28), 'Python'),
          (DateTime(2026, 11, 26), 'Machine learning'),
        ],
      );
    });

    test('US-26 CA-3 : chaque séance donne ses cartes justes sur révisées, dans l’ordre', () async {
      await seance('2026-11-26', [true, false, true, true]);
      final [s] = await depot.fil();
      expect((s.justes, s.revisees), (3, 4));
      expect(s.resultats, [true, false, true, true]);
    });

    test('US-26 CA-4 : deux séances le même jour sur le même cours ne font qu’une', () async {
      await seance('2026-11-27', [true, true]);
      await seance('2026-11-27', [false]);
      final [s] = await depot.fil();
      expect(s.resultats, [true, true, false]);
    });

    test(
      'US-26 CA-5 : la séance d’aujourd’hui n’est pas dans le fil ; une séance sans carte révisée non plus',
      () async {
        await seance('2026-11-29', [true]);
        await seance('2026-11-25', []);
        expect(await depot.fil(), isEmpty);
      },
    );

    test('US-88 CA-1 : une séance passée donne l’heure de son début, en heure locale', () async {
      await seance('2026-11-26', [true], debut: DateTime(2026, 11, 26, 18, 42));
      final [s] = await depot.fil();
      expect(s.debut, DateTime(2026, 11, 26, 18, 42));
    });

    test('US-88 CA-2 : le temps passé est la somme des temps de réponse de ses cartes', () async {
      await seance('2026-11-26', [true, false, true], duree: 50);
      final [s] = await depot.fil();
      expect(s.duree, const Duration(seconds: 150));
    });

    test('US-88 CA-3 : deux séances du même jour : l’heure de la première, la somme des temps', () async {
      await seance('2026-11-27', [true, true], debut: DateTime(2026, 11, 27, 20, 5), duree: 40);
      await seance('2026-11-27', [false], debut: DateTime(2026, 11, 27, 7, 30), duree: 20);
      final [s] = await depot.fil();
      expect((s.debut, s.duree), (DateTime(2026, 11, 27, 7, 30), const Duration(seconds: 100)));
    });

    test('US-88 CA-4 : l’horaire d’une séance revue est celui du fil', () async {
      await seance('2026-11-27', [true, true], debut: DateTime(2026, 11, 27, 20, 5), duree: 40);
      await seance('2026-11-27', [false], debut: DateTime(2026, 11, 27, 7, 30), duree: 20);
      final h = await depot.horaire(jour: DateTime(2026, 11, 27), coursId: cours);
      expect((h.debut, h.duree), (DateTime(2026, 11, 27, 7, 30), const Duration(seconds: 100)));
    });

    test('US-26 CA-2 : le fil se lit par pages, des plus récentes aux plus anciennes', () async {
      for (var j = 1; j <= 5; j++) {
        await seance('2026-11-0$j', [true]);
      }
      final premiere = await depot.fil(limite: 3);
      final suite = await depot.fil(depuis: 3, limite: 3);
      expect([for (final s in premiere) s.jour.day], [5, 4, 3]);
      expect([for (final s in suite) s.jour.day], [2, 1]);
    });

    test('US-18 CA-5 : les séances des 7 derniers jours, aujourd’hui compris, une par jour et par cours', () async {
      await seance('2026-11-22', [true]); // 8 jours avant : non
      await seance('2026-11-23', [true]);
      await seance('2026-11-27', [true]);
      await seance('2026-11-27', [false]); // même jour, même cours : une seule
      await seance('2026-11-27', [true], surCours: python);
      await seance('2026-11-28', []); // aucune carte révisée : non
      await seance('2026-11-29', [true]);
      expect(await depot.seancesSur7Jours(), 4);
    });

    test('US-26 CA-7 : la durée moyenne d’une carte vient des séances passées', () async {
      expect(await depot.dureeParCarte(), isNull);
      await seance('2026-11-27', [true, true], duree: 20);
      await seance('2026-11-28', [true, true], duree: 40);
      await seance('2026-11-29', [true], duree: 300); // aujourd'hui : pas compté
      expect(await depot.dureeParCarte(), const Duration(seconds: 30));
    });
  });
  group('US-31 : revoir les cartes d’une séance', () {
    late List<int> cartes;
    late int python;

    setUp(() async {
      final m = await creerModuleValide(base, cours, 'Preprocessing');
      cartes = [
        for (final l in await base.query('carte', where: 'module_id = ?', whereArgs: [m], orderBy: 'carte_id'))
          l['carte_id']! as int,
      ];
      python = (await DepotCours(base).creer(nom: 'Python')).id;
    });

    /// Une séance du [jour] sur le cours, avec ses révisions : (carte, résultat, réponse choisie).
    Future<void> seance(String jour, List<(int, String, String?)> revisions, {int? surCours}) async {
      final id = await base.insert('seance', {
        'cours_id': surCours ?? cours,
        'date_jour': jour,
        'nb_cartes_prevues': revisions.length,
        'nb_cartes_revisees': revisions.length,
        'comptee': 1,
      });
      for (final (carte, resultat, choix) in revisions) {
        await base.insert('revision', {
          'carte_id': carte,
          'seance_id': id,
          'resultat': resultat,
          'reponse_choisie': choix,
          'duree_secondes': 30,
        });
      }
    }

    test('US-31 CA-2 : les cartes de la séance, dans l’ordre, avec leur note et la réponse choisie (CA-3)', () async {
      await seance('2026-11-26', [(cartes[1], 'bien', null), (cartes[0], 'a_revoir', 'Jamais')]);
      await seance('2026-11-26', [(cartes[2], 'difficile', null)]); // même jour, même cours : la même séance
      await seance('2026-11-26', [(cartes[0], 'bien', 'Avant toute transformation')], surCours: python);
      await seance('2026-11-27', [(cartes[2], 'facile', null)]);
      final revues = await depot.cartesRevues(jour: DateTime(2026, 11, 26), coursId: cours);
      expect([for (final r in revues) r.rang], [1, 2, 3]);
      expect([for (final r in revues) r.carte.id], [cartes[1], cartes[0], cartes[2]]);
      expect([for (final r in revues) r.note], [Note.bien, Note.aRevoir, Note.difficile]);
      expect([for (final r in revues) r.juste], [true, false, true]);
      expect([for (final r in revues) r.etoiles], [3, 1, 2]);
      expect(revues[1].choix, 'Jamais');
      expect(revues[1].carte.qcm, isTrue);
      expect(revues[1].carte.propositions, hasLength(4), reason: 'la carte entière, comme en séance');
      expect(revues[0].choix, isNull, reason: 'question ouverte : pas de réponse choisie');
    });

    test('US-31 CA-7 : revoir une séance ne change ni les cartes, ni les révisions, ni les séances', () async {
      await seance('2026-11-26', [(cartes[0], 'a_revoir', 'Jamais'), (cartes[1], 'bien', null)]);
      Future<List<Object>> etat() async => [
        await base.query('carte', orderBy: 'carte_id'),
        await base.query('revision', orderBy: 'revision_id'),
        await base.query('seance', orderBy: 'seance_id'),
      ];
      final avant = await etat();
      await depot.cartesRevues(jour: DateTime(2026, 11, 26), coursId: cours);
      expect(await etat(), avant);
      expect(await depot.seancesSur7Jours(), 1, reason: 'la séance ne compte pas une deuxième fois (RG-33)');
    });
  });

  group('US-92 : les flammes', () {
    late List<int> cartes;

    setUp(() async {
      final m = await creerModuleValide(base, cours, 'Preprocessing');
      cartes = [
        for (final l in await base.query('carte', where: 'module_id = ?', whereArgs: [m], orderBy: 'carte_id'))
          l['carte_id']! as int,
      ];
      // Paliers : simple, intermédiaire (proposé expert, corrigé), expert.
      await base.update('carte', {'palier': 'simple'}, where: 'carte_id = ?', whereArgs: [cartes[0]]);
      await base.update(
        'carte',
        {'palier': 'expert', 'palier_corrige': 'intermediaire'},
        where: 'carte_id = ?',
        whereArgs: [cartes[1]],
      );
      await base.update('carte', {'palier': 'expert'}, where: 'carte_id = ?', whereArgs: [cartes[2]]);
    });

    /// Une séance du [jour] avec une révision par carte de [revues], terminée ou non.
    Future<int> seance(String jour, List<int> revues, {bool terminee = true, int prevues = 0}) async {
      final id = await base.insert('seance', {
        'cours_id': cours,
        'date_jour': jour,
        'date_fin': terminee ? '${jour}T20:00:00.000Z' : null,
        'nb_cartes_prevues': prevues == 0 ? revues.length : prevues,
        'nb_cartes_revisees': revues.length,
        'comptee': revues.isEmpty ? 0 : 1,
      });
      for (final c in revues) {
        await base.insert('revision', {'carte_id': c, 'seance_id': id, 'resultat': 'a_revoir', 'duree_secondes': 9});
      }
      return id;
    }

    test('US-92 CA-1 : une séance compte le palier de chaque carte révisée, une fois, juste ou fausse', () async {
      // La première carte revue deux fois (à revoir) ne compte qu'une fois : 1 + 2 + 3.
      await seance('2026-11-28', [cartes[0], cartes[1], cartes[2], cartes[0]]);
      final [s] = await depot.seancesComptees();
      expect((s.jour, s.coursId, s.points), (DateTime(2026, 11, 28), cours, 6));
    });

    test(
      'US-92 CA-1 : une séance interrompue compte ses cartes faites, sans être terminée ; sans carte, rien',
      () async {
        await seance('2026-11-27', [cartes[0]], terminee: false, prevues: 3);
        await seance('2026-11-28', []);
        final [s] = await depot.seancesComptees();
        expect((s.points, s.terminee), (1, false));
      },
    );

    test('US-92 CA-9 : les flammes se calculent sur tout l’historique', () async {
      await seance('2026-11-27', [cartes[0]]);
      await seance('2026-11-28', [cartes[2]]);
      final f = await depot.flammes();
      expect((f.total, f.suite, f.revisAujourdhui), (4, 2, false));
      expect(f.multiplicateurDuJour, 1);
    });

    test('US-92 CA-5 : ce que vaut une série, d’après les paliers de ses cartes', () async {
      expect(await depot.points([cartes[0], cartes[1], cartes[2], cartes[2]]), 6);
      expect(await depot.points(const []), 0);
    });
  });
}
