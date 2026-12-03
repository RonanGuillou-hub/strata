// US-19 : les critères de réussite C1 et C2 de chaque cours, lus dans la base et jugés. Base en mémoire sur le PC.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/criteres.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_verification.dart';

import '../aides/cours_revisable.dart';
import '../aides/module_genere.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late Cours ml;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    ml = await DepotCours(base).creer(nom: 'Machine learning');
  });
  tearDown(() => base.close());

  /// Une séance comptée le [jour] (« 2026-11-03 ») : une carte révisée.
  Future<void> seance(String jour, {int revisees = 1, int? cours}) => base.insert('seance', {
    'cours_id': cours ?? ml.id,
    'date_jour': jour,
    'nb_cartes_prevues': 1,
    'nb_cartes_revisees': revisees,
    'comptee': revisees > 0 ? 1 : 0,
  });

  CriteresCours de(int seances, {int maitrises = 0, int? aLaMaitrise, int verifiees = 0, int acceptees = 0}) =>
      CriteresCours(
        cours: ml,
        seances: seances,
        maitrises: maitrises,
        seancesALaMaitrise: aLaMaitrise,
        verifiees: verifiees,
        acceptees: acceptees,
      );

  group('US-19 : les règles', () {
    test('US-19 CA-2 : C1 atteint, en cours, non atteint, pas encore de séance', () {
      expect(etatC1(de(12, maitrises: 1, aLaMaitrise: 12)), (
        etat: EtatCritere.atteint,
        texte: 'Atteint : 1 module maîtrisé en 12 séances',
      ));
      expect(etatC1(de(40, maitrises: 2, aLaMaitrise: 30)).etat, EtatCritere.atteint, reason: 'atteint, il le reste');
      expect(etatC1(de(12)), (etat: EtatCritere.enCours, texte: 'En cours : il reste 18 séances'));
      expect(etatC1(de(29)).texte, 'En cours : il reste 1 séance');
      expect(etatC1(de(30)), (etat: EtatCritere.nonAtteint, texte: 'Non atteint : 30 séances sans module maîtrisé'));
      expect(etatC1(de(35, maitrises: 1, aLaMaitrise: 33)).etat, EtatCritere.nonAtteint, reason: 'maîtrisé trop tard');
      expect(etatC1(de(0)), (etat: EtatCritere.attente, texte: 'Pas encore de séance'));
    });

    test('US-19 CA-3 : C2 atteint, sous l’objectif, pas encore mesurable', () {
      expect(etatC2(de(0, verifiees: 64, acceptees: 59)), (
        etat: EtatCritere.atteint,
        texte: 'Atteint : au moins 80 %',
      ));
      expect(etatC2(de(0, verifiees: 50, acceptees: 40)).etat, EtatCritere.atteint, reason: '80 % pile');
      expect(etatC2(de(0, verifiees: 98, acceptees: 70)), (
        etat: EtatCritere.nonAtteint,
        texte: 'Sous l’objectif : 71 % pour 80 %',
      ));
      expect(etatC2(de(0, verifiees: 34, acceptees: 34)), (
        etat: EtatCritere.attente,
        texte: 'Pas encore mesurable : 16 cartes à vérifier',
      ));
      expect(etatC2(de(0, verifiees: 49, acceptees: 49)).texte, 'Pas encore mesurable : 1 carte à vérifier');
      expect(de(0, verifiees: 64, acceptees: 59).pourcentage, 92, reason: 'arrondi vers le bas, comme la rétention');
    });

    test('US-19 CA-5 : le lecteur d’écran dit un critère en une phrase', () {
      final c = de(12, maitrises: 1, aLaMaitrise: 12, verifiees: 64, acceptees: 59);
      expect(phraseC1(c), 'Progression réelle, 1 module maîtrisé, 12 séances sur 30, atteint');
      expect(phraseC2(c), 'Fiabilité des cartes, 92 % des cartes acceptées, 64 vérifiées, atteint');
      expect(
        phraseC2(de(0, verifiees: 34, acceptees: 34)),
        'Fiabilité des cartes, 34 cartes vérifiées sur 50, pas encore mesurable',
      );
    });
  });

  group('US-19 : les données', () {
    test('US-19 CA-2 : les séances comptées, une par jour, et les modules déjà maîtrisés', () async {
      final a = await creerModuleValide(base, ml.id, 'Régression');
      await creerModuleValide(base, ml.id, 'Classification');
      for (final j in ['2026-11-01', '2026-11-02', '2026-11-02', '2026-11-05', '2026-11-09']) {
        await seance(j);
      }
      await seance('2026-11-10', revisees: 0); // aucune carte révisée : ne compte pas (RG-33)
      final python = await DepotCours(base).creer(nom: 'Python');
      await seance('2026-11-03', cours: python.id);
      await base.update(
        'module',
        {'date_premiere_maitrise': DateTime(2026, 11, 5, 9).toUtc().toIso8601String()},
        where: 'module_id = ?',
        whereArgs: [a],
      );
      final c = (await DepotCriteres(base).lire()).firstWhere((c) => c.cours.id == ml.id);
      expect([c.seances, c.maitrises, c.seancesALaMaitrise], [4, 1, 3]);
    });

    test('US-19 CA-3 : les cartes vérifiées et acceptées de tous les modules du cours', () async {
      final a = await creerModuleGenere(base, ml.id, 'Régression');
      final verification = DepotVerification(base);
      final cartes = [
        for (final l in await base.query('carte', where: 'module_id = ?', whereArgs: [a], orderBy: 'carte_id'))
          l['carte_id']! as int,
      ];
      await verification.accepter(cartes[0]);
      await verification.rejeter(cartes[1], 'fausse');
      final c = (await DepotCriteres(base).lire()).single;
      expect([c.verifiees, c.acceptees], [2, 1], reason: 'la carte à vérifier ne compte pas');
    });

    test('US-19 CA-1 : un cours par carte, dans l’ordre de l’onglet Cours ; un cours archivé n’y est pas', () async {
      await DepotCours(base).creer(nom: 'Anglais');
      final z = await DepotCours(base).creer(nom: 'Zoologie');
      await DepotCours(base).archiver(z.id);
      expect([for (final c in await DepotCriteres(base).lire()) c.cours.nom], ['Anglais', 'Machine learning']);
    });
  });
}
