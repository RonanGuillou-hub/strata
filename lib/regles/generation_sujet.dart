// Génération des cartes d'un sujet de grammaire (US-56) : ce qu'on envoie au service d'IA et ce qu'on garde de sa
// réponse. Règles sans réseau ni base ; la consigne « sujet » est dans consignes.dart.
import 'dart:convert';

import '../donnees/depot_generations.dart' show CarteGeneree;
import '../donnees/depot_mots.dart' show Mot;
import '../donnees/langues.dart';
import 'ecoute.dart' show debutTraduction;
import 'exercices_mot.dart' show trou;
import 'generation.dart' show GenerationEchouee;

const _texteJson = {'type': 'string'};

Map<String, Object> _objet(Map<String, Object> champs) => {
  'type': 'object',
  'properties': champs,
  'required': [...champs.keys],
  'additionalProperties': false,
};

/// Forme imposée à la réponse : des phrases à compléter, et pour un sujet qui oppose des mots des QCM et des
/// traductions (US-66) ; ou une demande de précision.
final Map<String, Object> schemaCartesSujet = _objet({
  // Écrit en premier, il fait choisir le format avant les cartes (essais du 13/12) ; l'application ne le lit pas.
  'genre': {
    'type': 'string',
    'enum': ['mots', 'autre'],
  },
  'precision': _texteJson,
  'phrases': {
    'type': 'array',
    'items': _objet({
      'phrase': _texteJson,
      'reponse': _texteJson,
      'autres_reponses': {'type': 'array', 'items': _texteJson},
      'explication': _texteJson,
    }),
  },
  'qcm': {
    'type': 'array',
    'items': _objet({
      'question': _texteJson,
      'propositions': {'type': 'array', 'items': _texteJson},
      'reponse': _texteJson,
      'explication': _texteJson,
    }),
  },
  'traductions': {
    'type': 'array',
    'items': _objet({'phrase': _texteJson, 'reponse': _texteJson, 'explication': _texteJson}),
  },
});

/// Message de l'apprenant : les réglages du cours et le sujet, en une demande courte (coût).
/// [qcm] et [traductions] : les exercices voulus en plus des phrases, d'après les types cochés (US-89 CA-1).
String messageSujet({
  required String langueApprise,
  required String langueApprenant,
  required String niveau,
  required String sujet,
  bool qcm = true,
  bool traductions = true,
}) =>
    'Langue apprise : ${nomLangue(langueApprise)}\n'
    'Votre langue : ${nomLangue(langueApprenant)}\n'
    'Niveau : $niveau\n'
    'Exercices voulus : ${[if (qcm) 'QCM', if (traductions) 'traductions'].join(', ').ifEmpty('aucun')}\n\n'
    '<sujet>${sujet.replaceAll('&', '&amp;').replaceAll('<', '&lt;')}</sujet>';

extension on String {
  String ifEmpty(String autre) => isEmpty ? autre : this;
}

/// Les exercices d'un sujet qui oppose des mots, d'après les types cochés (US-89 CA-1) : « Choisir » (choisir parmi
/// plusieurs) donne les QCM, « Retrouver » (écrire dans la langue apprise) les traductions.
({bool qcm, bool traductions}) exercicesDuSujet(List<String> types) =>
    (qcm: types.contains('sens'), traductions: types.contains('definition'));

/// Les cartes déjà rédigées dans une réponse en cours de réception : phrases et traductions, puis QCM (US-66).
int compterCartesSujet(String recu) => RegExp(r'(?<!\\)"(phrase|question)"\s*:').allMatches(recu).length;

/// Les cartes gardées d'un sujet ; ou [precision], ce qu'il faut préciser (CA-7), sans carte.
class CartesDuSujet {
  const CartesDuSujet({this.cartes = const [], this.ecartees = 0, this.precision});
  final List<CarteGeneree> cartes;
  final int ecartees;
  final String? precision;
}

/// Lit la réponse du service pour le [sujet] : écarte une phrase sans trou unique, sans réponse ou en double, un QCM
/// sans trois propositions différentes dont la réponse, une traduction vide (US-66 CA-6). Les cartes sont mélangées :
/// celles d'un même temps ne se suivent pas (CA-5). « qcm » et « traductions » manquent dans les réponses d'avant la
/// consigne 1.3.
/// Les QCM ou les traductions écartés par les types cochés ne sont pas rangés, même renvoyés (US-89 CA-4), sans
/// compter parmi les cartes écartées pour malfaçon.
CartesDuSujet lireCartesSujet(String texte, {required Mot sujet, bool qcm = true, bool traductions = true}) {
  final String precision;
  final List<Object?> brutes, qcmRecus, traductionsRecues;
  try {
    final json = jsonDecode(texte) as Map<String, Object?>;
    precision = (json['precision']! as String).trim();
    brutes = json['phrases']! as List<Object?>;
    qcmRecus = qcm ? (json['qcm'] as List<Object?>?) ?? const [] : const [];
    traductionsRecues = traductions ? (json['traductions'] as List<Object?>?) ?? const [] : const [];
  } catch (_) {
    throw const GenerationEchouee('La réponse du service d’IA est illisible. Relancez la génération.');
  }
  final total = brutes.length + qcmRecus.length + traductionsRecues.length;
  if (total == 0 && precision.isNotEmpty) return CartesDuSujet(precision: precision);

  final vues = <String>{};
  final cartes = <CarteGeneree>[
    for (final c in [
      for (final b in brutes) _phrase(b, sujet.id),
      for (final b in qcmRecus) _qcm(b, sujet.id),
      for (final b in traductionsRecues) _traduction(b, sujet.id),
    ])
      if (c != null && vues.add('${c.question}|${c.reponse}'.toLowerCase())) c,
  ];
  if (cartes.isEmpty) {
    throw GenerationEchouee('Les cartes de « ${sujet.mot} » sont inutilisables. Relancez la génération.');
  }
  cartes.shuffle();
  return CartesDuSujet(cartes: cartes, ecartees: total - cartes.length);
}

/// Un QCM du sujet (US-66 CA-2) : la phrase correcte parmi trois phrases proches ; l'explication dit pourquoi.
CarteGeneree? _qcm(Object? brute, int sujetId) {
  if (brute is! Map<String, Object?>) return null;
  final (question, propositions, reponse, explication) = (
    brute['question'],
    brute['propositions'],
    brute['reponse'],
    brute['explication'],
  );
  if (question is! String || reponse is! String || explication is! String || propositions is! List) return null;
  final choix = [for (final p in propositions) p is String ? p.trim() : ''];
  if (choix.length != 3 || choix.any((p) => p.isEmpty)) return null;
  if (choix.map((p) => p.toLowerCase()).toSet().length != 3 || !choix.contains(reponse.trim())) return null;
  return CarteGeneree(
    motId: sujetId,
    type: 'qcm',
    question: question.trim().isEmpty ? 'Quelle phrase est correcte ?' : question.trim(),
    reponse: reponse.trim(),
    propositions: choix,
    palier: 'intermediaire',
    eclaircissement: explication.trim(),
  );
}

/// Une traduction du sujet (US-66 CA-3) : une question ouverte, que l'apprenant note lui-même, plusieurs traductions
/// étant souvent justes.
CarteGeneree? _traduction(Object? brute, int sujetId) {
  if (brute is! Map<String, Object?>) return null;
  final (phrase, reponse, explication) = (brute['phrase'], brute['reponse'], brute['explication']);
  if (phrase is! String || reponse is! String || explication is! String) return null;
  if (phrase.trim().isEmpty || reponse.trim().isEmpty) return null;
  return CarteGeneree(
    motId: sujetId,
    type: 'question_ouverte',
    question: '$debutTraduction${phrase.trim()}',
    reponse: reponse.trim(),
    propositions: null,
    palier: 'intermediaire',
    eclaircissement: explication.trim(),
  );
}

CarteGeneree? _phrase(Object? brute, int sujetId) {
  if (brute is! Map<String, Object?>) return null;
  final (phrase, reponse) = (brute['phrase'], brute['reponse']);
  final (explication, autres) = (brute['explication'], brute['autres_reponses']);
  if (phrase is! String || reponse is! String || explication is! String || reponse.trim().isEmpty) return null;
  final propre = phrase.trim().replaceAll(RegExp('_{2,}'), trou);
  if (trou.allMatches(propre).length != 1) return null;
  return CarteGeneree(
    motId: sujetId,
    type: 'phrase_a_completer',
    // La phrase est aussi la question : c'est elle qu'on lit dans les listes de cartes, et qu'« Approfondir » envoie.
    question: propre,
    phrase: propre,
    reponse: reponse.trim(),
    autresReponses: [
      if (autres is List)
        for (final a in autres)
          if (a is String && a.trim().isNotEmpty && a.trim() != reponse.trim()) a.trim(),
    ],
    propositions: null,
    palier: 'intermediaire',
    eclaircissement: explication.trim(),
  );
}
