// US-18 : le prochain cap, parmi les modules révisables de tous les cours (règle sans écran ni base).
import 'package:flutter_test/flutter_test.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/regles/prochain_cap.dart';

/// Un module validé de 100 cartes de poids 1, dont [retenues] retenues durablement.
Module m(
  int id,
  EtatProgression etat, {
  int retenues = 0,
  int cartes = 100,
  EtatPreparation preparation = EtatPreparation.valide,
}) => Module(
  id: id,
  coursId: 1,
  nom: 'Module $id',
  rang: id,
  etatPreparation: preparation,
  etatProgression: etat,
  nbCartes: cartes,
  nbCartesGenerees: cartes == 0 ? 3 : cartes,
  retention: Retention(total: cartes, retenu: retenues, cartes: cartes, vues: retenues, retenues: retenues),
);

const d = EtatProgression.debloque, b = EtatProgression.bloque, ok = EtatProgression.maitrise;

void main() {
  test('US-18 CA-2 : le module le plus proche de son cap, avec l’écart restant', () {
    final cap = prochainCap([
      [m(1, ok, retenues: 85), m(2, d, retenues: 72), m(3, d, retenues: 30), m(4, b)],
    ])!;
    expect(cap.module.nom, 'Module 2');
    expect((cap.pourcentage, cap.seuil, cap.ecart), (72, 80, 8));
    expect(cap.reste, 'encore 8 points pour le maîtriser');
  });

  test('US-18 CA-3 : tant que le suivant est bloqué, le cap est 50 % (son déblocage)', () {
    final cap = prochainCap([
      [m(1, d, retenues: 46), m(2, b)],
    ])!;
    expect((cap.seuil, cap.ecart, cap.deblocage), (50, 4, true));
    expect(cap.reste, 'encore 4 points pour débloquer le suivant');
  });

  test('US-18 CA-2 : tous cours confondus ; à écart égal, le premier', () {
    final cap = prochainCap([
      [m(1, d, retenues: 70), m(2, d)],
      [m(3, d, retenues: 75), m(4, d)],
    ])!;
    expect(cap.module.id, 3);
    expect(
      prochainCap([
        [m(1, d, retenues: 75)],
        [m(2, d, retenues: 75)],
      ])!.module.id,
      1,
    );
  });

  test('US-18 CA-2 : un module maîtrisé dont le suivant est débloqué n’a plus de cap ; un module bloqué non plus', () {
    expect(
      prochainCap([
        [m(1, ok, retenues: 90), m(2, b, retenues: 79)],
      ]),
      isNull,
      reason: 'le premier est à 90 % : son suivant devrait être débloqué ; le second est bloqué',
    );
    expect(
      prochainCap([
        [m(1, ok, retenues: 90), m(2, d, retenues: 10)],
      ])!.module.id,
      2,
    );
  });

  test('US-18 CA-3 : un module « sans carte » est sauté : le cap regarde le module d’après (RG-23)', () {
    final cap = prochainCap([
      [m(1, d, retenues: 40), m(2, b, cartes: 0), m(3, b)],
    ])!;
    expect(cap.seuil, 50, reason: 'le module 3, après le module sans carte, est bloqué');
  });

  test('US-18 CA-2 : un module en préparation ou sans rétention mesurable n’a pas de cap', () {
    expect(
      prochainCap([
        [m(1, d, preparation: EtatPreparation.enPreparation, cartes: 0)],
      ]),
      isNull,
    );
    expect(prochainCap([<Module>[]]), isNull);
  });
}
