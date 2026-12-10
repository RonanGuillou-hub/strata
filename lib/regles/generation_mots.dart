// Génération des cartes des mots d'un cours de langue (US-51) : ce qu'on envoie au service d'IA et ce qu'on garde de
// sa réponse. Règles sans réseau ni base ; la consigne « mot » est dans consignes.dart.
import 'dart:convert';

import '../donnees/depot_generations.dart' show CarteGeneree;
import '../donnees/depot_mots.dart' show Mot;
import '../donnees/langues.dart';
import '../donnees/schema.dart' show paliers;
import '../donnees/valeurs_depart.dart' show typesCarteMot;
import 'generation.dart' show GenerationEchouee;

/// Mots envoyés au plus par demande : au-delà, plusieurs demandes à la suite, pour qu'une réponse trop longue ne
/// soit pas coupée (décision du 9/12/2026).
const motsParDemande = 20;

/// Les codes des types de carte d'un mot, dans l'ordre de l'échelle (reconnaissance, sens, definition, formes).
final codesCarteMot = [for (final t in typesCarteMot) t.code];

/// Forme imposée à la réponse : la liste des cartes, chacune avec le numéro de son mot.
final Map<String, Object> schemaCartesMots = {
  'type': 'object',
  'properties': {
    'cartes': {
      'type': 'array',
      'items': {
        'type': 'object',
        'properties': {
          'mot': {'type': 'integer', 'description': 'Numéro du mot.'},
          'type': {'type': 'string', 'enum': codesCarteMot},
          'palier': {'type': 'string', 'enum': paliers},
          'question': {'type': 'string'},
          'reponse': {'type': 'string'},
          'propositions': {
            'type': 'array',
            'items': {'type': 'string'},
            'description': 'Quatre propositions pour une carte « sens », dont la réponse ; liste vide sinon.',
          },
          'eclaircissement': {'type': 'string', 'description': 'Une à trois phrases, dans votre langue.'},
        },
        'required': ['mot', 'type', 'palier', 'question', 'reponse', 'propositions', 'eclaircissement'],
        'additionalProperties': false,
      },
    },
  },
  'required': ['cartes'],
  'additionalProperties': false,
};

/// Message de l'apprenant : les réglages du cours, les types voulus, puis les mots numérotés par leur identifiant,
/// avec leur sens voulu (US-51 CA-1) et la phrase où l'apprenant les a lus (US-55 CA-3) ; avec [typesDe], chaque mot a ses propres types (US-64 CA-4).
String messageMots({
  required String langueApprise,
  required String langueApprenant,
  required String niveau,
  required List<Mot> mots,
  List<String>? types,
  List<String> Function(int motId)? typesDe,
  List<String> dejaAppris = const [],
}) {
  final description = niveaux.where((n) => n.code == niveau).firstOrNull?.description;
  final lignes = [
    for (final m in mots)
      '<mot numero="${m.id}"${typesDe == null ? '' : ' types="${typesDe(m.id).join(', ')}"'}>${_texte(m.mot)}${m.sens == null ? '' : ' : ${_texte(m.sens!)}'}${m.phrase == null ? '' : '<phrase_lue>${_texte(m.phrase!)}</phrase_lue>'}</mot>',
  ];
  return 'Langue apprise : ${nomLangue(langueApprise)}\n'
      'Votre langue : ${nomLangue(langueApprenant)}\n'
      'Niveau : $niveau${description == null ? '' : ' (${description.toLowerCase()})'}\n'
      'Types de cartes voulus : ${typesDe != null ? 'ceux indiqués pour chaque mot' : (types ?? codesCarteMot).join(', ')}\n\n'
      '<mots>\n${lignes.join('\n')}\n</mots>'
      '${dejaAppris.isEmpty ? '' : '\n\nMots déjà appris, à réemployer si c\'est naturel :\n<mots_appris>${dejaAppris.map(_texte).join(', ')}</mots_appris>'}';
}

/// Les cartes gardées d'une réponse, et le nombre de cartes écartées par les contrôles.
class CartesDesMots {
  const CartesDesMots({required this.cartes, required this.ecartees});
  final List<CarteGeneree> cartes;
  final int ecartees;

  /// Les mots qui ont reçu au moins une carte ; les autres restent en attente (US-51 CA-5).
  Set<int> get motsServis => {for (final c in cartes) c.motId!};
}

/// Lit la réponse du service pour les [mots] envoyés : écarte une carte d'un mot inconnu, d'un type hors liste ou mal
/// formée (une carte « sens » sans quatre propositions distinctes dont la réponse), d'un type que le cours n'a pas
/// coché ([types], US-57), et une deuxième carte du même type pour un mot. Les cartes d'un mot se suivent, dans l'ordre de l'échelle (CA-7).
CartesDesMots lireCartesMots(
  String texte, {
  required List<Mot> mots,
  List<String>? types,
  List<String> Function(int motId)? typesDe,
}) {
  final List<Object?> brutes;
  try {
    brutes = (jsonDecode(texte) as Map<String, Object?>)['cartes']! as List<Object?>;
  } catch (_) {
    throw const GenerationEchouee('La réponse du service d’IA est illisible. Relancez la génération.');
  }
  if (brutes.isEmpty) {
    throw const GenerationEchouee('Le service d’IA n’a produit aucune carte. Relancez la génération.');
  }
  final ids = {for (final m in mots) m.id};
  final vues = <(int, String)>{};
  final bonnes = <CarteGeneree>[];
  for (final brute in brutes) {
    final c = _controler(brute, ids);
    if (c == null) continue;
    // US-57, US-64 : un type que le cours n'a pas coché, ou pas pour ce mot, est écarté.
    final voulus = typesDe?.call(c.motId!) ?? types;
    if ((voulus != null && !voulus.contains(c.type)) || !vues.add((c.motId!, c.type))) continue;
    bonnes.add(c);
  }
  if (bonnes.isEmpty) {
    throw GenerationEchouee(
      'Les ${brutes.length} cartes produites ont toutes été écartées par les contrôles. Relancez la génération.',
    );
  }
  final ordreMots = [for (final m in mots) m.id];
  bonnes.sort((a, b) {
    final parMot = ordreMots.indexOf(a.motId!).compareTo(ordreMots.indexOf(b.motId!));
    return parMot != 0 ? parMot : codesCarteMot.indexOf(a.type).compareTo(codesCarteMot.indexOf(b.type));
  });
  return CartesDesMots(cartes: bonnes, ecartees: brutes.length - bonnes.length);
}

CarteGeneree? _controler(Object? brute, Set<int> mots) {
  if (brute is! Map<String, Object?>) return null;
  final mot = brute['mot'];
  final type = brute['type'];
  final palier = brute['palier'];
  final question = brute['question'];
  final reponse = brute['reponse'];
  final eclaircissement = brute['eclaircissement'];
  final propositions = brute['propositions'];
  if (mot is! int || !mots.contains(mot) || type is! String || !codesCarteMot.contains(type)) return null;
  if (question is! String || reponse is! String || eclaircissement is! String || !paliers.contains(palier)) {
    return null;
  }
  if (question.trim().isEmpty || reponse.trim().isEmpty) return null;
  List<String>? choix;
  if (type == 'sens') {
    if (propositions is! List || propositions.length != 4 || propositions.any((p) => p is! String)) return null;
    choix = [for (final p in propositions.cast<String>()) p.trim()];
    if (choix.map((p) => p.toLowerCase()).toSet().length != 4 || !choix.contains(reponse.trim())) return null;
  }
  return CarteGeneree(
    motId: mot,
    type: type,
    question: question.trim(),
    reponse: reponse.trim(),
    propositions: choix,
    palier: palier! as String,
    eclaircissement: _sansLibelle(eclaircissement),
  );
}

/// Le libellé « En savoir plus : » est déjà sur le bouton : on le retire s'il est répété en tête.
String _sansLibelle(String texte) {
  final t = texte.trim().replaceFirst(RegExp(r'^En savoir plus\s*:\s*', caseSensitive: false), '');
  return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
}

String _texte(String texte) => texte.replaceAll('&', '&amp;').replaceAll('<', '&lt;');
