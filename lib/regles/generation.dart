// Génération des cartes (US-05, US-06) : ce qu'on envoie au service d'IA et ce qu'on garde de sa réponse.
// Règles sans réseau ni base, reprises du prototype T-09 (spikes/t09_consigne/generer.py, docs/spikes/T-09-consigne.md).
import 'dart:convert';

import '../configuration.dart' show seuilDoublon;
import '../donnees/depot_generations.dart';
import '../donnees/schema.dart' show paliers;

/// La génération ne donne aucune carte utilisable : le module reste en préparation (US-05 CA-6, CA-8).
class GenerationEchouee implements Exception {
  const GenerationEchouee(this.message);

  /// Message montré à l'auteur.
  final String message;

  @override
  String toString() => message;
}

/// Forme imposée à la réponse du service (sortie structurée) : la liste des cartes.
final Map<String, Object> schemaCartes = {
  'type': 'object',
  'properties': {
    'cartes': {
      'type': 'array',
      'items': {
        'type': 'object',
        'properties': {
          'section': {'type': 'integer', 'description': 'Numéro de la section qui justifie la réponse.'},
          'type': {
            'type': 'string',
            'enum': ['qcm', 'question_ouverte'],
          },
          'palier': {'type': 'string', 'enum': paliers},
          'question': {'type': 'string'},
          'reponse': {'type': 'string'},
          'eclaircissement': {
            'type': 'string',
            'description': 'Deux à quatre phrases ouvertes par « En savoir plus ».',
          },
          'propositions': {
            'type': 'array',
            'items': {'type': 'string'},
            'description': 'Quatre propositions pour un QCM, dont la réponse ; liste vide sinon.',
          },
        },
        'required': ['section', 'type', 'palier', 'question', 'reponse', 'propositions', 'eclaircissement'],
        'additionalProperties': false,
      },
    },
  },
  'required': ['cartes'],
  'additionalProperties': false,
};

/// Consigne système : la consigne en vigueur, puis les motifs de rejet de l'auteur (forme de la consigne v4 de T-09).
String consigneSysteme(String consigne, List<MotifRejet> motifs) {
  final lignes = [
    for (final (i, m) in motifs.indexed)
      '- ${m.libelle.toLowerCase()} : ${_sansPoint(m.definition)}${i == motifs.length - 1 ? '.' : ' ;'}',
  ];
  return '$consigne\n\nMotifs pour lesquels l’auteur rejette une carte :\n${lignes.join('\n')}';
}

/// Message de l'auteur : le module, le plafond, les leçons des modules déjà vérifiés (RG-09, US-06), puis les sections.
String messageModule({
  required String nomModule,
  required List<SectionDuModule> sections,
  required int plafond,
  String lecons = '',
}) {
  return 'Module : $nomModule\nPlafond : $plafond cartes au plus.\n\n'
      '${lecons.isEmpty ? '' : '$lecons\n\n'}'
      '<module>\n${sectionsEnTexte(sections)}\n</module>';
}

/// Les sections du module, chacune dans sa balise avec son numéro et son titre.
String sectionsEnTexte(List<SectionDuModule> sections) => [
  for (final s in sections)
    '<section numero="${s.numero}"${s.titre == null ? '' : ' titre="${_attribut(s.titre!)}"'}>\n${s.contenu}\n</section>',
].join('\n\n');

/// Leçons des modules déjà vérifiés du cours, ajoutées au message (RG-09, US-06 CA-1) ; vide sans carte décidée.
/// Forme du prototype T-09 (`lecons_des_rejets`), qui a mené à 99 % de cartes acceptées.
String texteLecons(LeconsDuCours l) {
  if (l.estVide) return '';
  final acceptees = l.acceptees > 1 ? '${l.acceptees} cartes acceptées' : '${l.acceptees} carte acceptée';
  final rejetees = l.rejetees > 1 ? '${l.rejetees} rejetées' : '${l.rejetees} rejetée';
  return [
    'Leçons de la vérification des modules précédents du cours : $acceptees, $rejetees.',
    if (l.regles.isNotEmpty) ...['Règles tirées des rejets :', for (final r in l.regles) '- $r'],
    if (l.rejets.isNotEmpty) ...[
      'Cartes rejetées, avec leur motif — évite ces défauts :',
      for (final r in l.rejets) '- [${r.motif}] ${r.question} → ${r.reponse}',
    ],
    if (l.exemples.isNotEmpty) ...[
      'Exemples de cartes acceptées — inspire-toi de leur forme :',
      for (final e in l.exemples) '- ${e.question} → ${e.reponse}',
    ],
    if (l.paliers.isNotEmpty) ...[
      'Paliers corrigés par l’auteur — ajuste ton jugement du palier :',
      for (final p in l.paliers) '- ${p.question} : ${_palier(p.propose)} → ${_palier(p.corrige)}',
    ],
  ].join('\n');
}

String _palier(String code) => code == 'intermediaire' ? 'intermédiaire' : code;

/// Ressemblance de deux questions (DT-13) : part de mots communs (indice de Jaccard), une fois les textes mis en
/// forme commune (minuscules, sans accents ni ponctuation, sans petits mots). Même liste de petits mots que T-09,
/// où le seuil a été réglé.
double ressemblance(String a, String b) {
  final x = _mots(a), y = _mots(b);
  final union = x.union(y);
  return union.isEmpty ? 0 : x.intersection(y).length / union.length;
}

Set<String> _mots(String texte) {
  final t = texte.toLowerCase().split('').map((c) => _sansAccent[c] ?? c).join();
  return {
    for (final m in RegExp('[a-z0-9]+').allMatches(t))
      if (!_petitsMots.contains(m[0])) m[0]!,
  };
}

const _sansAccent = {
  'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', 'ã': 'a', //
  'ç': 'c', 'ñ': 'n', 'ÿ': 'y', 'œ': 'oe', 'æ': 'ae', //
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
  'î': 'i', 'ï': 'i', 'í': 'i', //
  'ô': 'o', 'ö': 'o', 'ó': 'o', 'õ': 'o', //
  'ù': 'u', 'û': 'u', 'ü': 'u', 'ú': 'u', //
};

const _petitsMots = {
  'a', 'an', 'the', 'of', 'to', 'in', 'on', 'for', 'and', 'or', 'is', 'are', 'be', 'by', 'with', 'what', //
  'which', 'how', 'why', 'does', 'do', 'it', 'its', 'this', 'that', 'as', //
  'le', 'la', 'les', 'un', 'une', 'des', 'de', 'du', 'et', 'ou', 'est', 'sont', 'en', 'au', 'aux', 'pour', //
  'par', 'avec', 'que', 'quoi', 'quel', 'quelle', //
};

/// Cartes gardées d'une réponse, et ce qui a été laissé de côté.
class CartesLues {
  const CartesLues({required this.cartes, required this.ecartees, required this.auDelaDuPlafond, this.doublons = 0});

  final List<CarteGeneree> cartes;

  /// Cartes écartées par les contrôles automatiques (CA-8), annoncées à l'auteur (CA-2).
  final int ecartees;

  /// Cartes écartées comme doublons d'une carte du cours ou du même lot (RG-10, US-06 CA-2).
  final int doublons;

  /// Cartes bonnes mais au-delà du plafond, non gardées (CA-4, RG-12).
  final int auDelaDuPlafond;
}

/// Lit la réponse du service : nettoie, contrôle (CA-8), écarte les doublons des [questionsDuCours] et du même lot
/// (US-06 CA-2), puis impose le plafond (CA-4) aux cartes gardées.
CartesLues lireCartes(
  String texte, {
  required List<SectionDuModule> sections,
  required int plafond,
  List<String> questionsDuCours = const [],
}) {
  final List<Object?> brutes;
  try {
    brutes = (jsonDecode(texte) as Map<String, Object?>)['cartes']! as List<Object?>;
  } catch (_) {
    throw const GenerationEchouee('La réponse du service d’IA est illisible. Relancez la génération.');
  }
  final parNumero = {for (final s in sections) s.numero: s};
  final bonnes = <CarteGeneree>[];
  for (final brute in brutes) {
    final c = _controler(brute, parNumero);
    if (c != null) bonnes.add(c);
  }
  if (brutes.isEmpty) {
    throw const GenerationEchouee('Le service d’IA n’a produit aucune carte. Relancez la génération.');
  }
  if (bonnes.isEmpty) {
    throw GenerationEchouee(
      'Les ${brutes.length} cartes produites ont toutes été écartées par les contrôles '
      '(QCM mal formé ou section inconnue). Relancez la génération.',
    );
  }
  final deja = [...questionsDuCours];
  final gardees = <CarteGeneree>[];
  for (final c in bonnes) {
    if (deja.any((q) => ressemblance(q, c.question) >= seuilDoublon)) continue;
    gardees.add(c);
    deja.add(c.question);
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

/// Une carte bien formée, ou null si un contrôle l'écarte (CA-8) : section inconnue, QCM sans quatre propositions
/// ou dont la réponse n'est pas l'une d'elles, champ manquant, type ou palier hors liste.
CarteGeneree? _controler(Object? brute, Map<int, SectionDuModule> sections) {
  if (brute is! Map<String, Object?>) return null;
  final section = sections[brute['section']];
  final type = brute['type'];
  final palier = brute['palier'];
  final question = brute['question'];
  final reponse = brute['reponse'];
  final eclaircissement = brute['eclaircissement'];
  final propositions = brute['propositions'];
  if (section == null || question is! String || reponse is! String || eclaircissement is! String) return null;
  if (question.trim().isEmpty || reponse.trim().isEmpty || !paliers.contains(palier)) return null;
  List<String>? choix;
  if (type == 'qcm') {
    if (propositions is! List || propositions.length != 4 || propositions.any((p) => p is! String)) return null;
    choix = propositions.cast<String>();
    if (!choix.contains(reponse)) return null;
  } else if (type != 'question_ouverte') {
    return null;
  }
  return CarteGeneree(
    section: section,
    type: type! as String,
    question: question.trim(),
    reponse: reponse.trim(),
    propositions: choix,
    palier: palier! as String,
    eclaircissement: _sansLibelle(eclaircissement),
  );
}

/// Nombre de cartes déjà rédigées dans une réponse reçue en partie : le compteur de l'étape « Rédaction des cartes »
/// (CA-1, proposé le 26/11). On compte les clés « question », pas une valeur qui contiendrait ce mot.
int compterCartesRedigees(String recu) => _cleQuestion.allMatches(recu).length;

final _cleQuestion = RegExp(r'(?<!\\)"question"\s*:');

/// Le libellé « En savoir plus : » est déjà sur le bouton : on le retire s'il est répété en tête (T-09).
String _sansLibelle(String texte) {
  final t = texte.trim().replaceFirst(RegExp(r'^En savoir plus\s*:\s*', caseSensitive: false), '');
  return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
}

String _sansPoint(String texte) => texte.trim().replaceFirst(RegExp(r'\.$'), '');

String _attribut(String texte) => texte.replaceAll('&', '&amp;').replaceAll('"', '&quot;').replaceAll('<', '&lt;');
