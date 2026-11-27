// US-05 : ce qu'on envoie au service d'IA et ce qu'on garde de sa réponse (règles sans réseau ni base).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:strata/donnees/consignes.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/regles/generation.dart';

const sections = [
  SectionDuModule(numero: 1, id: 11, ressourceId: 5, titre: 'Introduction', contenu: 'Bienvenue.'),
  SectionDuModule(numero: 2, id: 12, ressourceId: 5, titre: 'Le "train-test split"', contenu: 'On sépare…'),
  SectionDuModule(numero: 3, id: 21, ressourceId: 6, titre: null, contenu: 'Le One-Hot Encoding…'),
];

const motifs = [
  MotifRejet(code: 'fausse', libelle: 'Fausse', definition: definitionFausse),
  MotifRejet(
    code: 'hors_sujet',
    libelle: 'Hors sujet',
    definition: 'La carte ne porte pas sur ce que le module enseigne.',
  ),
];

Map<String, Object?> carte({
  int section = 2,
  String type = 'question_ouverte',
  String question = 'Pourquoi séparer les données ?',
  String reponse = 'Pour évaluer le modèle sur des données jamais vues.',
  List<String> propositions = const [],
  String palier = 'simple',
  String eclaircissement = 'Sinon, on mesure la mémoire du modèle.',
}) => {
  'section': section,
  'type': type,
  'palier': palier,
  'question': question,
  'reponse': reponse,
  'propositions': propositions,
  'eclaircissement': eclaircissement,
};

String reponse(List<Map<String, Object?>> cartes) => jsonEncode({'cartes': cartes});

void main() {
  test('US-05 CA-3 : la consigne système reprend la consigne en vigueur, puis les motifs de rejet', () {
    final texte = consigneSysteme(consigneV1, motifs);
    expect(texte, startsWith(consigneV1));
    expect(texte, contains('Motifs pour lesquels l’auteur rejette une carte :'));
    expect(texte, contains('- fausse : La réponse ou l’éclaircissement est inexact'));
    expect(texte, contains('- hors sujet : La carte ne porte pas sur ce que le module enseigne'));
  });

  test('US-05 CA-4 : le message donne le module, le plafond et les sections numérotées', () {
    final message = messageModule(nomModule: 'Preprocessing', sections: sections, plafond: 30);
    expect(message, startsWith('Module : Preprocessing\nPlafond : 30 cartes au plus.'));
    expect(message, contains('<section numero="1" titre="Introduction">\nBienvenue.\n</section>'));
    expect(message, contains('<section numero="2" titre="Le &quot;train-test split&quot;">'));
    expect(message, contains('<section numero="3">\nLe One-Hot Encoding…\n</section>'));
    expect(message, endsWith('</module>'));
    expect(
      messageModule(nomModule: 'M', sections: sections, plafond: 10, lecons: 'Leçons : …'),
      contains('Plafond : 10 cartes au plus.\n\nLeçons : …\n\n<module>'),
    );
  });

  test('US-05 CA-3 : le schéma de sortie impose type, palier et section de chaque carte', () {
    final carte = (schemaCartes['properties']! as Map)['cartes']! as Map;
    final champs = (carte['items']! as Map)['properties']! as Map;
    expect((champs['type']! as Map)['enum'], ['qcm', 'question_ouverte']);
    expect((champs['palier']! as Map)['enum'], ['simple', 'intermediaire', 'expert']);
    expect((carte['items']! as Map)['required'], containsAll(['section', 'eclaircissement', 'propositions']));
  });

  test(
    'US-05 CA-3 : chaque carte gardée est rattachée à sa section, avec son type, son palier et son éclaircissement',
    () {
      final r = lireCartes(
        reponse([
          carte(),
          carte(
            section: 3,
            type: 'qcm',
            propositions: ['A', 'B', 'Réponse', 'D'],
            reponse: 'Réponse',
            palier: 'expert',
          ),
        ]),
        sections: sections,
        plafond: 30,
      );
      expect(r.cartes, hasLength(2));
      expect(r.ecartees, 0);
      expect(r.cartes[0].section.id, 12);
      expect(r.cartes[0].type, 'question_ouverte');
      expect(r.cartes[0].propositions, isNull, reason: 'pas de propositions pour une question ouverte');
      expect(r.cartes[0].eclaircissement, 'Sinon, on mesure la mémoire du modèle.');
      expect(r.cartes[1].section.ressourceId, 6);
      expect(r.cartes[1].propositions, ['A', 'B', 'Réponse', 'D']);
      expect(r.cartes[1].palier, 'expert');
    },
  );

  test('US-05 CA-3 : un libellé « En savoir plus : » répété en tête de l’éclaircissement est retiré', () {
    final r = lireCartes(
      reponse([carte(eclaircissement: 'En savoir plus : sinon, on mesure la mémoire.')]),
      sections: sections,
      plafond: 30,
    );
    expect(r.cartes.single.eclaircissement, 'Sinon, on mesure la mémoire.');
  });

  test('US-05 CA-8 : un QCM mal formé ou une section inconnue sont écartés avant la vérification', () {
    final r = lireCartes(
      reponse([
        carte(),
        carte(type: 'qcm', propositions: ['A', 'B', 'C'], reponse: 'A'), // trois propositions
        carte(type: 'qcm', propositions: ['A', 'B', 'C', 'D'], reponse: 'E'), // réponse absente
        carte(section: 9), // section inconnue
      ]),
      sections: sections,
      plafond: 30,
    );
    expect(r.cartes, hasLength(1));
    expect(r.ecartees, 3);
  });

  test('US-05 CA-8 : si toutes les cartes sont écartées, la génération échoue avec un message', () {
    expect(
      () => lireCartes(reponse([carte(section: 9), carte(section: 0)]), sections: sections, plafond: 30),
      throwsA(isA<GenerationEchouee>().having((e) => e.message, 'message', contains('2 cartes produites'))),
    );
    expect(
      () => lireCartes(reponse([]), sections: sections, plafond: 30),
      throwsA(isA<GenerationEchouee>().having((e) => e.message, 'message', contains('aucune carte'))),
    );
  });

  test('US-05 CA-4 : au-delà du plafond, seules les premières cartes sont gardées', () {
    final r = lireCartes(
      reponse([for (var i = 1; i <= 7; i++) carte(question: 'Question $i ?')]),
      sections: sections,
      plafond: 5,
    );
    expect(r.cartes.map((c) => c.question), [
      'Question 1 ?',
      'Question 2 ?',
      'Question 3 ?',
      'Question 4 ?',
      'Question 5 ?',
    ]);
    expect(r.auDelaDuPlafond, 2);
    expect(r.ecartees, 0, reason: 'le plafond n’est pas un contrôle : rien d’écarté n’est annoncé');
  });

  test('US-05 CA-6 : une réponse illisible fait échouer la génération', () {
    expect(() => lireCartes('{"cartes": [', sections: sections, plafond: 30), throwsA(isA<GenerationEchouee>()));
  });

  test('US-05 CA-1 : le compteur suit les cartes rédigées pendant la réception de la réponse', () {
    expect(compterCartesRedigees(''), 0);
    expect(
      compterCartesRedigees('{"cartes": [{"section": 2, "type": "qcm", "palier": "simple", "question": "Pourq'),
      1,
    );
    expect(compterCartesRedigees(reponse([carte(), carte(), carte()])), 3);
    expect(compterCartesRedigees('{"cartes": [{"section": 2, "question" : "a", "reponse": "\\"question\\": b"}'), 1);
  });
}
