// Le choix des types de cartes d'un mot : le volet à cases de la fiche du cours (US-57) et de la fiche du module
// (US-62).
import 'package:material_ui/material_ui.dart';

import '../donnees/valeurs_depart.dart' show exercicesDocuments, exercicesMot, typesDuMot, typesGeneresDocuments;
import '../regles/alternance.dart';
import '../regles/generation_sujet.dart' show exercicesDuSujet;
import 'volet.dart';

/// Ce que l'apprenant fait devant chaque carte, avec un exemple : les noms des types (reconnaissance, définition) ne
/// disaient pas ce qui change de l'un à l'autre (remarque de l'utilisateur, 10/12).
const _cartesDuMot = {
  'reconnaissance': ('Comprendre', 'Vous lisez le mot, vous dites son sens : to wear → porter.'),
  'sens': ('Choisir', 'Vous lisez le sens, vous choisissez le mot parmi quatre.'),
  'definition': ('Retrouver', 'Vous lisez le sens, vous retrouvez le mot sans aide : porter → to wear.'),
  'formes': ('Formes du verbe', 'Vous donnez les formes d’un verbe irrégulier : wore, worn.'),
  'phrase_a_trous': ('Phrase à trous', 'Vous complétez une phrase en tapant le mot.'),
  'phrase_a_reconstruire': ('Phrase à reconstruire', 'Vous remettez les mots d’une phrase dans l’ordre.'),
  'dictee': ('Dictée', 'Vous écoutez une phrase, vous la tapez.'),
  'lecture': ('À voix haute', 'Vous lisez une phrase au micro : êtes-vous compris ?'),
};

/// Les mêmes, pour un module de documents d'un cours de langue (US-97 CA-3).
const _cartesDuDocument = {
  'phrase_a_completer': ('Phrase à trous', 'Vous complétez une phrase, le sens de ce qui manque au-dessus.'),
  'qcm': ('QCM', 'Vous choisissez la bonne phrase parmi trois.'),
  'traduction': ('Traduction', 'Vous traduisez une phrase dans la langue apprise.'),
  'question_ouverte': ('Question ouverte', 'Vous expliquez une règle ou une différence de sens.'),
  'phrase_a_reconstruire': ('Phrase à reconstruire', 'Vous remettez les mots d’une phrase dans l’ordre.'),
  'dictee': ('Dictée', 'Vous écoutez une phrase, vous la tapez.'),
  'lecture': ('À voix haute', 'Vous lisez une phrase au micro : êtes-vous compris ?'),
};

/// Ce que le choix donne pour une carte tirée d'un document ; [alternes] : un seul exercice par carte (US-64).
String _piedDocument(List<String> codes, bool alternes) {
  final exercices = codes.where(exercicesDocuments.contains).length;
  final n = alternes && exercices > 1 ? 1 : exercices;
  final generes = codes.where(typesGeneresDocuments.contains).length;
  return [
    if (generes == 1) 'Il faut au moins un type de carte à générer.',
    switch (n) {
      0 => 'Aucun exercice en plus.',
      1 => 'Chaque carte avec une phrase aura aussi un exercice, sans vérification.',
      _ => 'Chaque carte avec une phrase aura aussi $n exercices, sans vérification.',
    },
  ].join(' ');
}

/// « 5 sur 7 ».
String texteTypesDocuments(List<String> codes) => '${codes.length} sur ${_cartesDuDocument.length}';

/// Le volet à cases des types de cartes d'un module de documents. Ses cartes déjà générées ([generees]), seuls les
/// exercices se choisissent encore : rien n'est régénéré.
Future<void> ouvrirVoletTypesDocuments(
  BuildContext context, {
  required List<String> coches,
  required bool alternes,
  required bool generees,
  required Future<void> Function(List<String> codes) auChangement,
}) {
  final figes = [
    if (generees)
      for (final c in coches)
        if (typesGeneresDocuments.contains(c)) c,
  ];
  return ouvrirVoletCases(
    context,
    titre: generees ? 'Exercices' : 'Types de cartes',
    cases: [
      for (final MapEntry(:key, :value) in _cartesDuDocument.entries)
        if (!generees || exercicesDocuments.contains(key)) CaseVolet(key, value.$1, explication: value.$2),
    ],
    figee: (codes) {
      final generes = codes.where(typesGeneresDocuments.contains).toList();
      return generes.length == 1 ? generes.single : null;
    },
    coches: [
      for (final c in coches)
        if (!figes.contains(c)) c,
    ],
    pied: (codes, _) => _piedDocument([...figes, ...codes], alternes),
    auChangement: (codes) => auChangement([...figes, ...codes]),
  );
}

/// Les types qui valent pour tout mot : ni les formes d'un verbe irrégulier, ni les exercices, qui ne se fabriquent pas
/// pour tous (US-53 CA-9).
Iterable<String> _pourTous(List<String> codes) =>
    codes.where((c) => c != 'formes' && !exercicesMot.any((e) => e.code == c));

/// Le seul type coché qui vaut pour tout mot : il ne se décoche pas (US-57 CA-2).
String? _typeFige(List<String> codes) {
  final pourTous = _pourTous(codes).toList();
  return pourTous.length == 1 ? pourTous.single : null;
}

/// Ce que le choix donne pour un mot ; [alternes] : un seul type de chaque groupe (US-64).
String _pied(List<String> coches, bool alternes) {
  final codes = alternes ? typesAlternes(coches, 0) : coches;
  final n = _pourTous(codes).length;
  final exercices = codes.where((c) => exercicesMot.any((e) => e.code == c)).length;
  final cartes = n == 1 ? '1 carte' : '$n cartes';
  final mot = codes.contains('formes')
      ? 'Un mot aura $cartes, ${n + 1} pour un verbe irrégulier.'
      : 'Un mot aura $cartes.';
  final texte = _pourTous(coches).length == 1 ? '$mot Il en faut au moins une.' : mot;
  final duMot = switch (exercices) {
    0 => texte,
    1 => '$texte Et un exercice, sans vérification.',
    _ => '$texte Et $exercices exercices, sans vérification.',
  };
  return '$duMot ${_piedSujet(coches)}';
}

/// Ce que donne un sujet de grammaire qui oppose deux mots (US-89 CA-5) : dix cartes, dont les QCM et les
/// traductions voulus ; les phrases à compléter prennent le reste.
String _piedSujet(List<String> coches) {
  final e = exercicesDuSujet(coches);
  final phrases = 10 - (e.qcm ? 3 : 0) - (e.traductions ? 2 : 0);
  return 'Un sujet qui oppose deux mots : '
      '${[('$phrases phrases'), if (e.qcm) '3 QCM', if (e.traductions) '2 traductions'].join(', ')}.';
}

/// « 2 sur 6 ».
String texteTypes(List<String> codes) => '${codes.length} sur ${typesDuMot.length}';

/// Le volet à cases des types de cartes, [coches] au départ ; chaque case est enregistrée par [auChangement] (règle
/// des champs). [auAlterner], sur la fiche du cours, y ajoute l'alternance (US-64) ; un module suit son cours.
Future<void> ouvrirVoletTypes(
  BuildContext context, {
  required List<String> coches,
  required Future<void> Function(List<String> codes) auChangement,
  bool alternes = false,
  Future<void> Function(bool alternes)? auAlterner,
}) => ouvrirVoletCases(
  context,
  titre: 'Types de cartes',
  cases: [
    for (final t in typesDuMot) CaseVolet(t.code, _cartesDuMot[t.code]!.$1, explication: _cartesDuMot[t.code]!.$2),
  ],
  figee: _typeFige,
  coches: coches,
  pied: (codes, option) => _pied(codes, auAlterner == null ? alternes : option),
  option: auAlterner == null
      ? null
      : (
          libelle: 'Alterner les types d’un mot à l’autre',
          explication: 'Un mot a Choisir, le suivant Retrouver. De même pour les exercices : moins de cartes par mot.',
          valeur: alternes,
          auChangement: auAlterner,
        ),
  auChangement: auChangement,
);
