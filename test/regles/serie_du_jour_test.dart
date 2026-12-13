// US-11 : composition de la série du jour (RG-25), règle pure sans base.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:strata/regles/serie_du_jour.dart';

final hier = DateTime(2026, 11, 28, 9);

List<CarteCandidate> aRevoir(int n) => [
  for (var i = 0; i < n; i++)
    CarteCandidate(
      id: i,
      moduleId: 1,
      echeance: hier.add(Duration(minutes: i)),
    ),
];
List<CarteCandidate> nouvelles(int n, {int module = 2}) => [
  for (var i = 0; i < n; i++) CarteCandidate(id: 100 + i, moduleId: module),
];

void main() {
  test('US-11 CA-2 : 15 cartes à revoir et 20 nouvelles donnent les 15 à revoir, puis 5 nouvelles', () {
    final serie = composerSerie(aRevoir: aRevoir(15), nouvelles: nouvelles(20));
    expect(serie.aRevoir, hasLength(15));
    expect(serie.nouvelles, hasLength(5));
    expect(serie.taille, 20);
    expect(serie.cartes.take(15).every((c) => !c.nouvelle), isTrue, reason: 'les cartes à revoir d’abord');
  });

  test('US-11 CA-3 : 3 cartes à revoir et 30 nouvelles donnent les 3 à revoir et 10 nouvelles, pas plus', () {
    final serie = composerSerie(aRevoir: aRevoir(3), nouvelles: nouvelles(30));
    expect(serie.aRevoir, hasLength(3));
    expect(serie.nouvelles, hasLength(10));
  });

  test('US-11 CA-2 : 25 cartes à revoir donnent 20 cartes à revoir, sans carte nouvelle', () {
    final serie = composerSerie(aRevoir: aRevoir(25), nouvelles: nouvelles(5));
    expect(serie.aRevoir, hasLength(20));
    expect(serie.nouvelles, isEmpty);
    expect([for (final c in serie.aRevoir) c.id], [for (var i = 0; i < 20; i++) i], reason: 'dans l’ordre reçu');
  });

  test('US-11 RG-25 : sans carte, la série est vide', () {
    expect(composerSerie(aRevoir: const [], nouvelles: const []).estVide, isTrue);
  });

  test('US-11 CA-13 : la série compte ses cartes par module (ligne de module)', () {
    final serie = composerSerie(aRevoir: aRevoir(2), nouvelles: [...nouvelles(3), ...nouvelles(2, module: 3)]);
    expect(serie.parModule, {1: 2, 2: 3, 3: 2});
  });

  test(
    'US-11 RG-25 : une carte est à revoir aujourd’hui si sa date tombe avant minuit, en date locale (au jour près)',
    () {
      final matin = DateTime(2026, 11, 29, 8);
      expect(aRevoirAujourdhui(DateTime(2026, 11, 29, 18), matin), isTrue, reason: 'ce soir : déjà ce matin');
      expect(aRevoirAujourdhui(DateTime(2026, 11, 29, 23, 59), matin), isTrue);
      expect(aRevoirAujourdhui(DateTime(2026, 11, 30), matin), isFalse, reason: 'demain');
      expect(aRevoirAujourdhui(DateTime(2026, 11, 20), matin), isTrue, reason: 'en retard');
      expect(aRevoirAujourdhui(DateTime(2026, 11, 29, 18).toUtc(), matin), isTrue, reason: 'date en temps universel');
    },
  );

  test('US-47 CA-6 : les cartes nouvelles sont prises à tour de rôle entre les modules, dans leur ordre', () {
    final rangees = [
      for (final (id, module) in [(1, 7), (2, 7), (3, 7), (4, 3), (5, 3), (6, 9)])
        CarteCandidate(id: id, moduleId: module),
    ];
    expect([for (final c in aTourDeRole(rangees)) c.id], [1, 4, 6, 2, 5, 3]);
  });

  test('US-47 CA-6 : avec un seul module, l’ordre ne change pas ; le nombre de cartes nouvelles non plus', () {
    final seul = nouvelles(30);
    expect([for (final c in aTourDeRole(seul)) c.id], [for (final c in seul) c.id]);
    final serie = composerSerie(
      aRevoir: aRevoir(3),
      nouvelles: aTourDeRole([...nouvelles(8), ...nouvelles(8, module: 3)]),
    );
    expect(serie.nouvelles, hasLength(10));
  });

  group('US-73 : l’ordre de passage d’une séance est tiré au hasard', () {
    final serie = [for (var i = 1; i <= 20; i++) i];

    test('US-73 CA-1 : les cartes passent dans un ordre tiré au hasard, qui change d’une séance à l’autre', () {
      final une = ordreDePassage(serie, serie, Random(1));
      final autre = ordreDePassage(serie, serie, Random(2));
      expect(une, isNot(serie), reason: 'pas l’ordre de la composition');
      expect(une, isNot(autre));
    });

    test('US-73 CA-2 : le mélange ne change pas les cartes de la série', () {
      expect(ordreDePassage(serie, serie, Random(3)).toSet(), serie.toSet());
      expect(ordreDePassage(serie, serie, Random(3)), hasLength(serie.length));
    });

    test(
      'US-73 CA-3 : à la reprise, les cartes notées restent devant, dans leur ordre ; les autres sont mélangées',
      () {
        final restantes = serie.skip(5).toList();
        final ordre = ordreDePassage(serie, restantes, Random(4));
        expect(ordre.take(5), [1, 2, 3, 4, 5]);
        expect(ordre.skip(5).toSet(), restantes.toSet());
        expect(ordre.skip(5), isNot(restantes));
      },
    );
  });
}
