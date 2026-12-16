// US-92 : les flammes, calculées à partir des séances terminées (règle sans écran ni base).
import 'package:flutter_test/flutter_test.dart';
import 'package:strata/regles/flammes.dart';

final lundi = DateTime(2026, 12, 7);
DateTime j(int n) => DateTime(lundi.year, lundi.month, lundi.day + n);

/// Une séance terminée de [points] le jour [n] (0 = lundi 7 décembre), sur le cours [cours].
SeanceComptee s(int n, int points, {int id = 0, int cours = 1}) =>
    SeanceComptee(id: id == 0 ? n + 1 : id, coursId: cours, jour: j(n), points: points);

/// Une séance de 10 points chaque jour, du jour 0 au jour [dernier].
List<SeanceComptee> chaqueJour(int dernier, {int points = 10}) => [for (var n = 0; n <= dernier; n++) s(n, points)];

void main() {
  test('US-92 CA-1 : le palier d’une carte vaut 1, 2 ou 3', () {
    expect(pointsDuPalier('simple'), 1);
    expect(pointsDuPalier('intermediaire'), 2);
    expect(pointsDuPalier('expert'), 3);
  });

  test('US-92 CA-1 : ×1 jusqu’au 6e jour de suite, ×2 du 7e au 29e, ×3 dès le 30e', () {
    expect(
      [
        for (final n in [1, 6, 7, 29, 30, 200]) multiplicateur(n),
      ],
      [1, 1, 2, 2, 3, 3],
    );
  });

  test('US-92 CA-1 : chaque séance rapporte ses points multipliés selon les jours de suite, ce jour compris', () {
    final f = calculerFlammes(chaqueJour(7), aujourdhui: j(7));
    // 6 jours à ×1 (60), puis le 7e et le 8e à ×2 (40).
    expect(f.total, 100);
    expect(f.suite, 8);
    // La séance n est celle du jour n - 1 : la 6e (6e jour) à ×1, la 7e (7e jour) à ×2.
    expect(f.gainDe(6), 10);
    expect(f.gainDe(7), 20);
  });

  test('US-92 CA-1 : une séance de plus le même jour rapporte au même multiplicateur', () {
    final f = calculerFlammes([...chaqueJour(6), s(6, 5, id: 99)], aujourdhui: j(6));
    expect(f.gainDe(99), 10);
    expect(f.suite, 7);
    expect(f.gainDuJour(1), 30);
  });

  test('US-92 CA-2 : un jour sans séance terminée ne compte pas dans la suite', () {
    final f = calculerFlammes([s(0, 10), s(1, 10)], aujourdhui: j(1));
    expect(f.suite, 2);
    expect(f.revisAujourdhui, isTrue);
    final avant = calculerFlammes([s(0, 10)], aujourdhui: j(1));
    expect(avant.suite, 1);
    expect(avant.revisAujourdhui, isFalse);
  });

  test(
    'US-92 CA-1 : une séance interrompue rapporte ses cartes faites ; seul un jour terminé compte dans la suite',
    () {
      // Jours 0 à 6 terminés (le 7e à ×2), puis le 7 : une séance interrompue de 5 points, au multiplicateur du jour.
      final interrompue = SeanceComptee(id: 50, coursId: 1, jour: j(7), points: 5, terminee: false);
      final f = calculerFlammes([...chaqueJour(6), interrompue], aujourdhui: j(7));
      expect(f.gainDe(50), 10);
      expect(f.suite, 7, reason: 'le jour 7 ne compte pas encore');
      expect(f.revisAujourdhui, isFalse);
      // Le lendemain, sans autre séance : le jour 7 est un jour de grâce, et les flammes restent.
      final lendemain = calculerFlammes([...chaqueJour(6), interrompue], aujourdhui: j(8));
      expect(lendemain.annonce, Annonce.jourDeGrace);
      expect(lendemain.total, f.total);
    },
  );

  test('US-92 CA-3 : un jour manqué sur 7 garde la suite, sans compter comme un jour de suite', () {
    // Jours 0 à 3, oubli le 4, puis 5 : la suite continue (5 jours), et c'est dit le lendemain de l'oubli.
    final f = calculerFlammes([...chaqueJour(3), s(5, 10)], aujourdhui: j(5));
    expect(f.suite, 5);
    expect(f.total, 50);
    final matin = calculerFlammes(chaqueJour(3), aujourdhui: j(5));
    expect(matin.annonce, Annonce.jourDeGrace);
    expect(matin.graceEnCours, isTrue);
  });

  test('US-92 CA-3 : un second oubli dans les 7 jours fait repartir la flamme de 0', () {
    // Oubli le 4 (pardonné), séance le 5, oubli le 6 : la flamme repart de 0.
    final f = calculerFlammes([...chaqueJour(3), s(5, 10)], aujourdhui: j(7));
    expect(f.total, 0);
    expect(f.suite, 0);
    expect(f.record, 50);
    expect(f.annonce, Annonce.remiseAZero);
    expect(f.joursSansSeance, 1);
  });

  test('US-92 CA-3 : deux jours de suite sans séance font repartir la flamme de 0', () {
    final f = calculerFlammes(chaqueJour(3), aujourdhui: j(6));
    expect(f.total, 0);
    expect(f.annonce, Annonce.remiseAZero);
    expect(f.flammePerdue, isTrue);
    expect(f.joursSansSeance, 2);
    expect(f.multiplicateurDuJour, 1);
  });

  test('US-92 CA-3 : la suite repart après un retour à 0, et la flamme à 0 n’est plus « perdue »', () {
    final f = calculerFlammes([...chaqueJour(3), s(6, 7)], aujourdhui: j(6));
    expect(f.total, 7);
    expect(f.suite, 1);
    expect(f.flammePerdue, isFalse);
    expect(f.annonce, isNull);
  });

  test('US-92 CA-3 : le jour de grâce n’est plus pris passé 7 jours', () {
    final f = calculerFlammes([...chaqueJour(3), for (var n = 5; n <= 11; n++) s(n, 10)], aujourdhui: j(11));
    expect(f.graceEnCours, isFalse);
    expect(f.suite, 11);
  });

  test('US-92 CA-5 : ce que rapportera une séance à faire aujourd’hui', () {
    // 6 jours faits : aujourd'hui serait le 7e, donc ×2.
    final f = calculerFlammes(chaqueJour(5), aujourdhui: j(6));
    expect(f.multiplicateurDuJour, 2);
    expect(f.gainPossible(36), 72);
  });

  test('US-92 CA-8 : le volet donne les jours avant le multiplicateur suivant', () {
    expect(calculerFlammes(chaqueJour(4), aujourdhui: j(4)).joursAvantSuivant, 2);
    expect(calculerFlammes(chaqueJour(12), aujourdhui: j(12)).joursAvantSuivant, 17);
    expect(calculerFlammes(chaqueJour(40), aujourdhui: j(40)).joursAvantSuivant, isNull);
  });

  test('US-92 CA-9 : sans séance, aucune flamme ni annonce', () {
    final f = calculerFlammes(const [], aujourdhui: j(0));
    expect((f.total, f.suite, f.record, f.annonce, f.flammePerdue), (0, 0, 0, null, false));
    expect(f.multiplicateurDuJour, 1);
  });

  test('US-92 CA-6 : le gain d’une journée sur un cours, pour la carte du jour et le fil', () {
    final f = calculerFlammes([s(0, 10, cours: 1), s(0, 4, id: 50, cours: 2)], aujourdhui: j(0));
    expect(f.gainDuJour(1, jour: j(0)), 10);
    expect(f.gainDuJour(2, jour: j(0)), 4);
    expect(f.gainDuJour(3, jour: j(0)), 0);
  });
}
