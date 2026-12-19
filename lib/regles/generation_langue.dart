// Génération des cartes d'un cours écrit (fichier, photos) dans un cours de langue (US-97 CA-3) : ce qu'on envoie au
// service d'IA et ce qu'on garde de sa réponse. Règles sans réseau ni base ; la consigne « langue » est dans
// consignes.dart.
//
// Coût (essais du 19/12/2026, Sonnet 5.5, effort moyen) : 0,09 $ pour 21 cartes, la transcription de la photo comprise.
import 'dart:convert';

import '../configuration.dart' show seuilDoublon;
import '../donnees/depot_generations.dart' show CarteGeneree, SectionDuModule;
import '../donnees/langues.dart';
import '../donnees/schema.dart' show paliers;
import 'ecoute.dart' show debutTraduction;
import 'exercices_mot.dart' show trou;
import 'generation.dart' show CartesLues, GenerationEchouee, ressemblance, sectionsEnTexte;

/// L'effort des essais, qui a donné les cartes retenues par l'utilisateur.
const effortLangue = 'medium';

/// Le nom, dans la consigne, de chaque type de carte que le service écrit (valeurs_depart.dart).
const _nomsConsigne = {
  'phrase_a_completer': 'trou',
  'qcm': 'qcm',
  'traduction': 'traduction',
  'question_ouverte': 'question_ouverte',
};

const _texteJson = {'type': 'string'};
const _listeJson = {'type': 'array', 'items': _texteJson};

/// Forme imposée à la réponse : celle des essais (spikes/us97_cours_langue/essai.py).
final Map<String, Object> schemaCartesLangue = _objet({
  'cartes': {
    'type': 'array',
    'items': _objet({
      'section': {'type': 'integer'},
      'type': {'type': 'string', 'enum': _nomsConsigne.values.toList()},
      'palier': {'type': 'string', 'enum': paliers},
      'question': _texteJson,
      'indice': _texteJson,
      'propositions': _listeJson,
      'reponse': _texteJson,
      'autres_reponses': _listeJson,
      'explication': _texteJson,
      'phrase': _texteJson,
    }),
  },
});

Map<String, Object> _objet(Map<String, Object> champs) => {
  'type': 'object',
  'properties': champs,
  'required': [...champs.keys],
  'additionalProperties': false,
};

/// Message de l'apprenant : les réglages du cours, les [types] voulus, le plafond, puis le cours en sections.
String messageLangue({
  required String langueApprise,
  required String langueApprenant,
  required String niveau,
  required List<String> types,
  required int plafond,
  required List<SectionDuModule> sections,
}) =>
    'Langue apprise : ${nomLangue(langueApprise)}. Votre langue : ${nomLangue(langueApprenant)}. Niveau : $niveau.\n'
    'Types voulus : ${[for (final t in types) ?_nomsConsigne[t]].join(', ')}.\n'
    'Plafond : $plafond cartes au plus.\n\n'
    '<cours>\n${sectionsEnTexte(sections)}\n</cours>';

/// Lit la réponse du service : écarte les cartes mal formées et les doublons, puis impose le [plafond]. Une carte d'un
/// type qui n'est pas dans [types] n'est pas gardée, sans compter parmi les cartes mal formées (comme US-89 CA-4).
/// [dejaLa] : question et réponse de chaque carte des autres modules du cours.
CartesLues lireCartesLangue(
  String texte, {
  required List<SectionDuModule> sections,
  required List<String> types,
  required int plafond,
  List<String> dejaLa = const [],
}) {
  final List<Object?> recues;
  try {
    recues = (jsonDecode(texte) as Map<String, Object?>)['cartes']! as List<Object?>;
  } catch (_) {
    throw const GenerationEchouee('La réponse du service d’IA est illisible. Relancez la génération.');
  }
  final voulus = {for (final t in types) _nomsConsigne[t]};
  final brutes = [
    for (final b in recues)
      if (b is! Map || voulus.contains(b['type'])) b,
  ];
  if (brutes.isEmpty) {
    throw const GenerationEchouee('Le service d’IA n’a produit aucune carte. Relancez la génération.');
  }
  final parNumero = {for (final s in sections) s.numero: s};
  final bonnes = [for (final b in brutes) ?_carte(b, parNumero)];
  if (bonnes.isEmpty) {
    throw GenerationEchouee(
      'Les ${brutes.length} cartes produites ont toutes été écartées par les contrôles. Relancez la génération.',
    );
  }
  // La réponse compte aussi : deux QCM peuvent demander « Quelle phrase est correcte ? ».
  final deja = [...dejaLa];
  final gardees = <CarteGeneree>[];
  for (final c in bonnes) {
    final contenu = '${c.question} ${c.reponse}';
    if (deja.any((d) => ressemblance(d, contenu) >= seuilDoublon)) continue;
    gardees.add(c);
    deja.add(contenu);
  }
  if (gardees.isEmpty) {
    throw const GenerationEchouee(
      'Toutes les cartes produites sont des doublons de cartes déjà présentes dans le cours. '
      'Vérifiez les documents du module.',
    );
  }
  return CartesLues(
    cartes: gardees.take(plafond).toList(),
    ecartees: brutes.length - bonnes.length,
    doublons: bonnes.length - gardees.length,
    auDelaDuPlafond: gardees.length > plafond ? gardees.length - plafond : 0,
  );
}

/// Une carte bien formée ; null si un contrôle l'écarte : section inconnue, champ vide, phrase sans trou unique ou sans
/// indice, QCM sans trois propositions différentes dont la réponse.
CarteGeneree? _carte(Object? brute, Map<int, SectionDuModule> sections) {
  if (brute is! Map<String, Object?>) return null;
  String? lire(String champ) => switch (brute[champ]) {
    final String t => t.trim(),
    _ => null,
  };
  final section = sections[brute['section']];
  final palier = brute['palier'];
  final (question, reponse, explication) = (lire('question'), lire('reponse'), lire('explication'));
  if (section == null || !paliers.contains(palier) || explication == null) return null;
  if (question == null || question.isEmpty || reponse == null || reponse.isEmpty) return null;
  final exemple = switch (lire('phrase')) {
    null || '' => null,
    final p => p,
  };

  CarteGeneree carte({
    required String type,
    String? enonce,
    String? phrase,
    String? indice,
    List<String>? propositions,
    List<String> autres = const [],
    String? phraseExemple,
  }) => CarteGeneree(
    section: section,
    type: type,
    question: enonce ?? question,
    reponse: reponse,
    propositions: propositions,
    palier: palier! as String,
    eclaircissement: explication,
    phrase: phrase,
    autresReponses: autres,
    indice: indice,
    phraseExemple: phraseExemple ?? exemple,
  );

  switch (brute['type']) {
    case 'trou':
      final phrase = question.replaceAll(RegExp('_{2,}'), trou);
      final indice = lire('indice');
      // Sans indice, plusieurs mots conviendraient : la carte ne se juge pas.
      if (trou.allMatches(phrase).length != 1 || indice == null || indice.isEmpty) return null;
      final autres = brute['autres_reponses'];
      return carte(
        type: 'phrase_a_completer',
        enonce: phrase,
        phrase: phrase,
        indice: indice,
        autres: [
          if (autres is List)
            for (final a in autres)
              if (a is String && a.trim().isNotEmpty && a.trim() != reponse) a.trim(),
        ],
        // La phrase complétée par Strata : toujours celle de la carte.
        phraseExemple: phrase.replaceFirst(trou, reponse),
      );
    case 'qcm':
      final propositions = brute['propositions'];
      if (propositions is! List) return null;
      final choix = [for (final p in propositions) p is String ? p.trim() : ''];
      if (choix.length != 3 || choix.any((p) => p.isEmpty) || !choix.contains(reponse)) return null;
      if (choix.map((p) => p.toLowerCase()).toSet().length != 3) return null;
      return carte(type: 'qcm', propositions: choix);
    case 'traduction':
      return carte(type: 'question_ouverte', enonce: '$debutTraduction$question');
    case 'question_ouverte':
      return carte(type: 'question_ouverte');
    default:
      return null;
  }
}
