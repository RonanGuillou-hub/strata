// Aide commune aux tests de la série du jour et de l'accueil (US-11) : des modules validés dont on règle les cartes.
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/depot_verification.dart';

import 'module_genere.dart';

/// Crée le module [nom], généré puis validé, ses trois cartes acceptées (nouvelles). Renvoie son identifiant.
Future<int> creerModuleValide(Database base, int coursId, String nom) async {
  final id = await creerModuleGenere(base, coursId, nom);
  final verification = DepotVerification(base);
  for (final l in await base.query('carte', columns: ['carte_id'], where: 'module_id = ?', whereArgs: [id])) {
    await verification.accepter(l['carte_id']! as int);
  }
  await verification.valider(id);
  return id;
}

/// Donne au module [moduleId] exactement [nouvelles] cartes nouvelles et une carte à revoir pour chaque date de
/// [echeances], en copiant sa première carte. Renvoie les identifiants des cartes à revoir, dans l'ordre des dates.
Future<List<int>> reglerCartes(
  Database base,
  int moduleId, {
  int nouvelles = 0,
  List<DateTime> echeances = const [],
}) async {
  final colonnes = [
    for (final c in await base.rawQuery('PRAGMA table_info(carte)'))
      if (c['name'] != 'carte_id') c['name']! as String,
  ].join(', ');
  final modele = (await base.query(
    'carte',
    where: 'module_id = ?',
    whereArgs: [moduleId],
    orderBy: 'carte_id',
  )).first['carte_id'];
  Future<int> copier() async {
    await base.execute('INSERT INTO carte ($colonnes) SELECT $colonnes FROM carte WHERE carte_id = ?', [modele]);
    return (await base.rawQuery('SELECT last_insert_rowid() AS id')).single['id']! as int;
  }

  final nouvellesIds = [for (var i = 0; i < nouvelles; i++) await copier()];
  final revoirIds = <int>[];
  for (final e in echeances) {
    final id = await copier();
    await base.update(
      'carte',
      {
        'etat_memorisation': 'revision',
        'date_echeance': e.toUtc().toIso8601String(),
        'date_revision': e.subtract(const Duration(days: 3)).toUtc().toIso8601String(),
        'stabilite': 3.0,
        'difficulte': 5.0,
      },
      where: 'carte_id = ?',
      whereArgs: [id],
    );
    revoirIds.add(id);
  }
  // Les cartes d'origine disparaissent : le module n'a plus que les cartes demandées.
  final garder = [...nouvellesIds, ...revoirIds];
  await base.delete(
    'carte',
    where: 'module_id = ? AND carte_id NOT IN (${garder.isEmpty ? '0' : garder.join(', ')})',
    whereArgs: [moduleId],
  );
  return revoirIds;
}
