// US-17 : rétention d'un module et état de progression (règles sans écran ni base).
import 'package:flutter_test/flutter_test.dart';
import 'package:strata/donnees/depot_modules.dart' show EtatProgression;
import 'package:strata/regles/progression.dart';
import 'package:strata/regles/repetition_espacee.dart';

final revision = DateTime.utc(2026, 11, 30, 8);

/// Une carte vue dont la prochaine révision est prévue dans [jours] jours.
MemoireCarte vue(int jours) => MemoireCarte(
  etat: EtatMemorisation.revision,
  dateRevision: revision,
  dateEcheance: revision.add(Duration(days: jours)),
);

/// [n] cartes de poids [poids] : [retenues] retenues durablement, [vues] vues sans l'être, les autres nouvelles.
List<CarteSuivie> cartes(int n, {int poids = 1, int retenues = 0, int vues = 0}) => [
  for (var i = 0; i < n; i++)
    CarteSuivie(poids: poids, memoire: i < retenues ? vue(30) : (i < retenues + vues ? vue(3) : MemoireCarte.nouvelle)),
];

void main() {
  test('US-17 CA-1 : une carte dont la prochaine révision est dans 21 jours ou plus est retenue durablement', () {
    expect(Retention.de([CarteSuivie(poids: 1, memoire: vue(21))]).retenues, 1);
    expect(Retention.de([CarteSuivie(poids: 1, memoire: vue(20))]).retenues, 0);
  });

  test('US-17 CA-2 : 30 QCM et 40 questions ouvertes, dont 20 et 24 retenues, donnent 64 %', () {
    final r = Retention.de([...cartes(30, poids: 2, retenues: 20), ...cartes(40, retenues: 24)]);
    expect(r.pourcentage, 64);
    expect((r.total, r.retenu, r.cartes, r.retenues), (100, 64, 70, 44));
  });

  test('US-17 CA-2 : les cartes jamais vues comptent dans le total', () {
    final r = Retention.de(cartes(4, retenues: 1));
    expect(r.pourcentage, 25);
    expect(r.vues, 1);
    expect(r.revise, isTrue);
    expect(Retention.de(cartes(4)).revise, isFalse);
  });

  test('US-17 CA-4 : 50 % débloquent le suivant, 49 % non (calcul exact, sans arrondi)', () {
    expect(Retention.de(cartes(10, retenues: 5)).debloqueLeSuivant, isTrue);
    expect(Retention.de(cartes(10, retenues: 4)).debloqueLeSuivant, isFalse);
    // 99 sur 200 : 49,5 %, affiché 49 % (arrondi vers le bas, US-18) : le seuil n'est pas atteint.
    final presque = Retention.de(cartes(200, retenues: 99));
    expect(presque.pourcentage, 49);
    expect(presque.debloqueLeSuivant, isFalse);
  });

  test('US-17 CA-5 : à 80 %, le module devient maîtrisé si toutes ses cartes ont été vues', () {
    expect(
      etatApres(EtatProgression.debloque, Retention.de(cartes(10, retenues: 8, vues: 2))),
      EtatProgression.maitrise,
    );
    // Une carte jamais vue : pas encore maîtrisé.
    expect(
      etatApres(EtatProgression.debloque, Retention.de(cartes(10, retenues: 8, vues: 1))),
      EtatProgression.debloque,
    );
    expect(
      etatApres(EtatProgression.debloque, Retention.de(cartes(10, retenues: 7, vues: 3))),
      EtatProgression.debloque,
    );
  });

  test('US-17 CA-6 : maîtrisé, il passe à consolider sous 70 % et ne redevient maîtrisé qu’à 80 %', () {
    Retention r(int retenues) => Retention.de(cartes(10, retenues: retenues, vues: 10 - retenues));
    expect(etatApres(EtatProgression.maitrise, r(7)), EtatProgression.maitrise);
    expect(etatApres(EtatProgression.maitrise, r(6)), EtatProgression.aConsolider);
    expect(etatApres(EtatProgression.aConsolider, r(7)), EtatProgression.aConsolider);
    expect(etatApres(EtatProgression.aConsolider, r(8)), EtatProgression.maitrise);
  });

  test('US-17 CA-4 : un module bloqué le reste, et un module débloqué ne se rebloque jamais', () {
    expect(etatApres(EtatProgression.bloque, Retention.de(cartes(10, retenues: 10))), EtatProgression.bloque);
    expect(etatApres(EtatProgression.debloque, Retention.de(cartes(10))), EtatProgression.debloque);
  });

  test('US-17 CA-7 : sans carte, pas de rétention', () {
    const r = Retention();
    expect(r.mesurable, isFalse);
    expect(r.debloqueLeSuivant, isFalse);
    expect(r.valeur, 0);
  });

  test('US-28 CA-1 : la part des cartes vues est pondérée comme la rétention (un QCM compte double)', () {
    // 2 QCM (poids 2) et 4 questions ouvertes (poids 1) : total 8. Vus : 1 QCM retenu, 1 QCM vu, 1 ouverte vue.
    final r = Retention.de([
      CarteSuivie(poids: 2, memoire: vue(30)),
      CarteSuivie(poids: 2, memoire: vue(3)),
      CarteSuivie(poids: 1, memoire: vue(3)),
      for (var i = 0; i < 3; i++) const CarteSuivie(poids: 1, memoire: MemoireCarte.nouvelle),
    ]);
    expect(r.vu, 5);
    expect(r.pourcentageVues, 62, reason: '5 sur 8 : 62,5 %, arrondi vers le bas');
    expect(r.valeurVues, 5 / 8);
    expect(r.pourcentage, 25);
    expect(r.vues, 3, reason: 'le compte en cartes reste pour la fiche');
  });

  test('US-28 CA-3 : les cartes vues ne débloquent ni ne maîtrisent rien', () {
    final r = Retention.de([for (var i = 0; i < 4; i++) CarteSuivie(poids: 1, memoire: vue(3))]);
    expect(r.pourcentageVues, 100);
    expect(r.debloqueLeSuivant, isFalse);
    expect(etatApres(EtatProgression.debloque, r), EtatProgression.debloque);
  });

  test('US-30 CA-2 : la rétention d’un cours additionne celles de ses modules, pondérées', () {
    final a = Retention.de([
      CarteSuivie(poids: 2, memoire: vue(30)),
      CarteSuivie(poids: 1, memoire: vue(3)),
    ]); // total 3, retenu 2, vu 3
    final b = Retention.de([
      const CarteSuivie(poids: 1, memoire: MemoireCarte.nouvelle),
      CarteSuivie(poids: 2, memoire: vue(3)),
    ]); // total 3, retenu 0, vu 2
    final cours = Retention.somme([a, b]);
    expect([cours.total, cours.retenu, cours.vu, cours.cartes, cours.vues, cours.retenues], [6, 2, 5, 4, 3, 1]);
    expect(cours.pourcentage, 33);
    expect(cours.pourcentageVues, 83);
    expect(Retention.somme(const []).mesurable, isFalse);
  });
}
