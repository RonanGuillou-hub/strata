// Le choix des types de cartes d'un mot : le volet à cases de la fiche du cours (US-57) et de la fiche du module
// (US-62).
import 'package:material_ui/material_ui.dart';

import '../donnees/valeurs_depart.dart' show typesCarteMot;
import 'volet.dart';

/// Ce que l'apprenant fait devant chaque carte, avec un exemple : les noms des types (reconnaissance, définition) ne
/// disaient pas ce qui change de l'un à l'autre (remarque de l'utilisateur, 10/12).
const _cartesDuMot = {
  'reconnaissance': ('Comprendre', 'Vous lisez le mot, vous dites son sens : to wear → porter.'),
  'sens': ('Choisir', 'Vous lisez le sens, vous choisissez le mot parmi quatre.'),
  'definition': ('Retrouver', 'Vous lisez le sens, vous retrouvez le mot sans aide : porter → to wear.'),
  'formes': ('Formes du verbe', 'Vous donnez les formes d’un verbe irrégulier : wore, worn.'),
};

/// Le seul type coché qui vaut pour tout mot : il ne se décoche pas (US-57 CA-2).
String? _typeFige(List<String> codes) {
  final pourTous = codes.where((c) => c != 'formes').toList();
  return pourTous.length == 1 ? pourTous.single : null;
}

String _pied(List<String> codes) {
  final n = codes.where((c) => c != 'formes').length;
  final cartes = n == 1 ? '1 carte' : '$n cartes';
  final texte = codes.contains('formes')
      ? 'Un mot aura $cartes, ${n + 1} pour un verbe irrégulier.'
      : 'Un mot aura $cartes.';
  return n == 1 ? '$texte Il en faut au moins une.' : texte;
}

/// « 2 sur 4 ».
String texteTypes(List<String> codes) => '${codes.length} sur ${typesCarteMot.length}';

/// Le volet à cases des types de cartes, [coches] au départ ; chaque case est enregistrée par [auChangement] (règle
/// des champs).
Future<void> ouvrirVoletTypes(
  BuildContext context, {
  required List<String> coches,
  required Future<void> Function(List<String> codes) auChangement,
}) => ouvrirVoletCases(
  context,
  titre: 'Types de cartes',
  cases: [
    for (final t in typesCarteMot) CaseVolet(t.code, _cartesDuMot[t.code]!.$1, explication: _cartesDuMot[t.code]!.$2),
  ],
  figee: _typeFige,
  coches: coches,
  pied: _pied,
  auChangement: auChangement,
);
