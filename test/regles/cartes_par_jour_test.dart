// US-81 : les cartes par jour d'un cours de langue, côté règles pures (composition de la série, encadré de la fiche).
import 'package:flutter_test/flutter_test.dart';
import 'package:strata/regles/charge_prevue.dart';
import 'package:strata/regles/serie_du_jour.dart';

void main() {
  List<CarteCandidate> cartes(int depuis, int n) => [
    for (var i = 0; i < n; i++) CarteCandidate(id: depuis + i, moduleId: 1),
  ];

  SerieDuJour composer({int revoir = 0, int suivantes = 0, int grammaire = 0, int mots = 50, bool enPlus = false}) =>
      composerSerieLangue(
        aRevoir: cartes(1000, revoir),
        suivantes: cartes(2000, suivantes),
        grammaire: cartes(3000, grammaire),
        nouvelles: cartes(4000, mots),
        cartesParJour: 30,
        motsParJour: 3,
        enPlus: enPlus,
      );

  test('US-81 CA-2 : à revoir, suivantes, grammaire, puis des mots nouveaux jusqu’aux cartes par jour', () {
    final s = composer(revoir: 10, suivantes: 4, grammaire: 3);
    expect(s.aRevoir.map((c) => c.id), cartes(1000, 10).map((c) => c.id));
    expect(s.nouvelles.map((c) => c.id), [
      ...cartes(2000, 4).map((c) => c.id),
      ...cartes(3000, 3).map((c) => c.id),
      ...cartes(4000, 13).map((c) => c.id),
    ]);
    expect(s.taille, 30);
    expect((s.motsNouveaux, s.deGrammaire), (17, 3), reason: 'les suivantes comptent avec les mots nouveaux');
  });

  test('US-81 CA-2 : sans carte à revoir, la série a la taille des cartes par jour', () {
    expect(composer().taille, 30);
    expect(composer(mots: 12).taille, 12, reason: 'pas plus de mots qu’il n’y en a');
  });

  test('US-81 CA-3 : plus de cartes à revoir que les cartes par jour, le minimum de mots nouveaux s’ajoute', () {
    final s = composer(revoir: 40, grammaire: 2);
    expect(s.aRevoir.length, 40);
    expect(s.nouvelles.length, 5, reason: '2 de grammaire et le minimum de 3 mots');
    expect(composer(revoir: 130).aRevoir.length, 100, reason: '100 cartes à revoir au plus, comme avant');
    expect(composer(revoir: 130).nouvelles.length, 3, reason: 'l’apprentissage ne s’arrête jamais');
  });

  test('US-81 CA-7 : une séance de plus garde ses 20 cartes, sans compter les mots', () {
    expect(composer(enPlus: true).taille, 20);
    expect(composer(revoir: 30, enPlus: true).taille, 30, reason: 'les cartes à revoir restantes, comme avant');
  });

  test('US-81 CA-6 : la durée de la série, et l’ambre quand les cartes à revoir dépasseront les cartes par jour', () {
    expect(const ChargePrevue(cartesParJour: 30, motsParJour: 3).duree, 'Environ 4 min par jour.');
    expect(const ChargePrevue(cartesParJour: 100, motsParJour: 3).duree, 'Environ 13 min par jour.');
    expect(const ChargePrevue(cartesParJour: 30, motsParJour: 3).deborde, isFalse, reason: '3 × 10 = 30');
    expect(const ChargePrevue(cartesParJour: 30, motsParJour: 4).deborde, isTrue);
    expect(const ChargePrevue(cartesParJour: 50, motsParJour: 5).deborde, isFalse);
  });
}
