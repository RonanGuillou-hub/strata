// Génération des cartes (US-05) : ce qu'on envoie au service d'IA et ce qu'on garde de sa réponse.
// Règles sans réseau ni base, reprises du prototype T-09 (spikes/t09_consigne/generer.py, docs/spikes/T-09-consigne.md).
import 'dart:convert';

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
  final blocs = [
    for (final s in sections)
      '<section numero="${s.numero}"${s.titre == null ? '' : ' titre="${_attribut(s.titre!)}"'}>\n${s.contenu}\n</section>',
  ];
  return 'Module : $nomModule\nPlafond : $plafond cartes au plus.\n\n'
      '${lecons.isEmpty ? '' : '$lecons\n\n'}'
      '<module>\n${blocs.join('\n\n')}\n</module>';
}

/// Cartes gardées d'une réponse, et ce qui a été laissé de côté.
class CartesLues {
  const CartesLues({required this.cartes, required this.ecartees, required this.auDelaDuPlafond});

  final List<CarteGeneree> cartes;

  /// Cartes écartées par les contrôles automatiques (CA-8), annoncées à l'auteur (CA-2).
  final int ecartees;

  /// Cartes bonnes mais au-delà du plafond, non gardées (CA-4, RG-12).
  final int auDelaDuPlafond;
}

/// Lit la réponse du service : nettoie, contrôle (CA-8), puis impose le plafond (CA-4).
CartesLues lireCartes(String texte, {required List<SectionDuModule> sections, required int plafond}) {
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
  return CartesLues(
    cartes: bonnes.take(plafond).toList(),
    ecartees: brutes.length - bonnes.length,
    auDelaDuPlafond: bonnes.length > plafond ? bonnes.length - plafond : 0,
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
