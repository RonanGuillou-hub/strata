// US-51 : génération des cartes des mots, règles sans réseau ni base (message, lecture de la réponse).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/regles/generation.dart' show GenerationEchouee;
import 'package:strata/regles/generation_mots.dart';

void main() {
  final ajoute = DateTime(2026, 12, 9);
  final bank = Mot(id: 11, mot: 'bank', sens: 'la rive', ajoute: ajoute);
  final go = Mot(id: 12, mot: 'go', ajoute: ajoute);

  Map<String, Object?> carte(int mot, String type, {List<String> propositions = const [], String reponse = 'r'}) => {
    'mot': mot,
    'type': type,
    'palier': 'simple',
    'question': 'q $type',
    'reponse': reponse,
    'propositions': propositions,
    'eclaircissement': 'En savoir plus : un emploi courant.',
  };

  String reponse(List<Map<String, Object?>> cartes) => jsonEncode({'cartes': cartes});

  test('US-51 CA-1 : le message donne la langue apprise, votre langue, le niveau et les mots avec leur sens', () {
    final m = messageMots(langueApprise: 'en', langueApprenant: 'fr', niveau: 'B1', mots: [bank, go]);
    expect(m, contains('Langue apprise : Anglais'));
    expect(m, contains('Votre langue : Français'));
    expect(m, contains('Niveau : B1'));
    expect(m, contains('reconnaissance, sens, definition, formes'));
    expect(m, contains('<mot numero="11">bank : la rive</mot>'));
    expect(m, contains('<mot numero="12">go</mot>'));
  });

  test('US-64 CA-4 : les types alternés, le message donne ceux de chaque mot, et les autres cartes sont écartées', () {
    List<String> typesDe(int id) => id == 11 ? ['reconnaissance', 'sens'] : ['reconnaissance', 'definition'];
    final m = messageMots(langueApprise: 'en', langueApprenant: 'fr', niveau: 'B1', mots: [bank, go], typesDe: typesDe);
    expect(m, contains('Types de cartes voulus : ceux indiqués pour chaque mot'));
    expect(m, contains('<mot numero="11" types="reconnaissance, sens">bank : la rive</mot>'));
    expect(m, contains('<mot numero="12" types="reconnaissance, definition">go</mot>'));
    final lues = lireCartesMots(
      reponse([carte(11, 'reconnaissance'), carte(11, 'definition'), carte(12, 'definition')]),
      mots: [bank, go],
      typesDe: typesDe,
    );
    expect([for (final c in lues.cartes) (c.motId, c.type)], [(11, 'reconnaissance'), (12, 'definition')]);
  });

  test('US-51 CA-1 : les mots déjà appris suivent la liste, et rien sans eux', () {
    final sans = messageMots(langueApprise: 'en', langueApprenant: 'fr', niveau: 'B1', mots: [bank]);
    expect(sans, isNot(contains('mots_appris')));
    final avec = messageMots(
      langueApprise: 'en',
      langueApprenant: 'fr',
      niveau: 'B1',
      mots: [bank],
      dejaAppris: ['seek', 'R&D'],
    );
    expect(avec, endsWith('<mots_appris>seek, R&amp;D</mots_appris>'));
  });

  test('US-51 CA-2 : les cartes d’un mot se gardent dans l’ordre de l’échelle, chacune avec son mot', () {
    final lues = lireCartesMots(
      reponse([
        carte(12, 'formes', reponse: 'went, gone'),
        carte(11, 'sens', propositions: ['bank', 'shore', 'coast', 'beach'], reponse: 'bank'),
        carte(12, 'reconnaissance'),
        carte(11, 'reconnaissance'),
      ]),
      mots: [bank, go],
    );
    expect(
      [for (final c in lues.cartes) (c.motId, c.type)],
      [(11, 'reconnaissance'), (11, 'sens'), (12, 'reconnaissance'), (12, 'formes')],
    );
    expect(lues.cartes[1].propositions, ['bank', 'shore', 'coast', 'beach']);
    expect(lues.cartes.first.eclaircissement, 'Un emploi courant.');
    expect(lues.motsServis, {11, 12});
  });

  test('US-51 CA-2 : sont écartés un mot inconnu, un type hors liste, un sens mal formé, un type en double', () {
    final lues = lireCartesMots(
      reponse([
        carte(11, 'reconnaissance'),
        carte(99, 'reconnaissance'),
        carte(11, 'qcm'),
        carte(11, 'sens', propositions: ['bank', 'shore', 'coast'], reponse: 'bank'),
        carte(11, 'sens', propositions: ['bank', 'Bank', 'coast', 'beach'], reponse: 'bank'),
        carte(11, 'sens', propositions: ['shore', 'coast', 'beach', 'river'], reponse: 'bank'),
        carte(11, 'reconnaissance'),
      ]),
      mots: [bank, go],
    );
    expect(lues.cartes, hasLength(1));
    expect(lues.ecartees, 6);
    expect(lues.motsServis, {11}, reason: 'go reste en attente (CA-5)');
  });

  test('US-51 CA-5 : une réponse illisible ou sans carte utilisable fait échouer la génération', () {
    expect(() => lireCartesMots('pas du JSON', mots: [bank]), throwsA(isA<GenerationEchouee>()));
    expect(() => lireCartesMots(reponse([]), mots: [bank]), throwsA(isA<GenerationEchouee>()));
    expect(() => lireCartesMots(reponse([carte(99, 'sens')]), mots: [bank]), throwsA(isA<GenerationEchouee>()));
  });
}
