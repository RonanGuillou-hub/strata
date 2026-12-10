// Génération des cartes d'un sujet de grammaire (US-56) : ce qu'on envoie au service d'IA et ce qu'on garde de sa
// réponse. Règles sans réseau ni base ; la consigne « sujet » est dans consignes.dart.
import 'dart:convert';

import '../donnees/depot_generations.dart' show CarteGeneree;
import '../donnees/depot_mots.dart' show Mot;
import '../donnees/langues.dart';
import 'exercices_mot.dart' show trou;
import 'generation.dart' show GenerationEchouee;

const _texteJson = {'type': 'string'};

Map<String, Object> _objet(Map<String, Object> champs) => {
  'type': 'object',
  'properties': champs,
  'required': [...champs.keys],
  'additionalProperties': false,
};

/// Forme imposée à la réponse : des phrases à compléter, ou une demande de précision.
final Map<String, Object> schemaCartesSujet = _objet({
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
});

/// Message de l'apprenant : les réglages du cours et le sujet, en une demande courte (coût).
String messageSujet({
  required String langueApprise,
  required String langueApprenant,
  required String niveau,
  required String sujet,
}) =>
    'Langue apprise : ${nomLangue(langueApprise)}\n'
    'Votre langue : ${nomLangue(langueApprenant)}\n'
    'Niveau : $niveau\n\n'
    '<sujet>${sujet.replaceAll('&', '&amp;').replaceAll('<', '&lt;')}</sujet>';

/// Les cartes déjà rédigées dans une réponse en cours de réception.
int compterCartesSujet(String recu) => RegExp(r'(?<!\\)"phrase"\s*:').allMatches(recu).length;

/// Les cartes gardées d'un sujet ; ou [precision], ce qu'il faut préciser (CA-7), sans carte.
class CartesDuSujet {
  const CartesDuSujet({this.cartes = const [], this.ecartees = 0, this.precision});
  final List<CarteGeneree> cartes;
  final int ecartees;
  final String? precision;
}

/// Lit la réponse du service pour le [sujet] : écarte une phrase sans trou unique, sans réponse ou en double. Les
/// phrases sont mélangées : celles d'un même temps ne se suivent pas (CA-5).
CartesDuSujet lireCartesSujet(String texte, {required Mot sujet}) {
  final String precision;
  final List<Object?> brutes;
  try {
    final json = jsonDecode(texte) as Map<String, Object?>;
    precision = (json['precision']! as String).trim();
    brutes = json['phrases']! as List<Object?>;
  } catch (_) {
    throw const GenerationEchouee('La réponse du service d’IA est illisible. Relancez la génération.');
  }
  if (brutes.isEmpty && precision.isNotEmpty) return CartesDuSujet(precision: precision);

  final vues = <String>{};
  final phrases = <CarteGeneree>[];
  for (final brute in brutes) {
    final c = _phrase(brute, sujet.id);
    if (c != null && vues.add(c.phrase!.toLowerCase())) phrases.add(c);
  }
  if (phrases.isEmpty) {
    throw GenerationEchouee('Les cartes de « ${sujet.mot} » sont inutilisables. Relancez la génération.');
  }
  phrases.shuffle();
  return CartesDuSujet(cartes: phrases, ecartees: brutes.length - phrases.length);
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
