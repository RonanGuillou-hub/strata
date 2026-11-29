// Accès aux séances : la série du jour d'un cours et ce que la carte du jour de l'accueil en dit (US-11, EF-14).
// La séance elle-même (enregistrement, avancement, pause) viendra avec US-12, US-13 et US-15.
import 'package:sqflite/sqflite.dart';

import '../regles/serie_du_jour.dart';

export '../regles/serie_du_jour.dart' show CarteCandidate, SerieDuJour;

/// La prochaine révision prévue d'un cours à jour : son jour (date locale) et son nombre de cartes (US-11 CA-6).
class ProchaineRevision {
  const ProchaineRevision({required this.jour, required this.nbCartes});
  final DateTime jour;
  final int nbCartes;
}

/// Une carte telle que la séance l'affiche.
class CarteDeSeance {
  const CarteDeSeance({required this.id, required this.question, required this.qcm});
  final int id;
  final String question;
  final bool qcm;
}

/// Les cartes actives des modules validés et débloqués du cours (RG-25), avec le rang de leur module.
const _cartesActives = '''
  SELECT c.carte_id, c.module_id, c.etat_memorisation, c.date_echeance, m.rang
  FROM carte c JOIN module m ON m.module_id = c.module_id
  WHERE m.cours_id = ? AND m.archive = 0 AND m.etat_preparation = 'valide' AND m.etat_progression <> 'bloque'
    AND c.decision = 'acceptee' ''';

/// Compose la série du jour du cours [coursId] à l'instant [maintenant] (RG-25) : les cartes à revoir, de la plus
/// en retard à la plus récente, puis les cartes nouvelles dans l'ordre des modules et de la génération.
Future<SerieDuJour> serieDuJourDe(DatabaseExecutor base, int coursId, DateTime maintenant) async {
  final lignes = await base.rawQuery(_cartesActives, [coursId]);
  final aRevoir = <(CarteCandidate, int)>[];
  final nouvelles = <(CarteCandidate, int)>[];
  for (final l in lignes) {
    final id = l['carte_id']! as int;
    final moduleId = l['module_id']! as int;
    if (l['etat_memorisation'] == 'nouvelle' || l['date_echeance'] == null) {
      nouvelles.add((CarteCandidate(id: id, moduleId: moduleId), l['rang']! as int));
      continue;
    }
    final echeance = DateTime.parse(l['date_echeance']! as String);
    if (aRevoirAujourdhui(echeance, maintenant)) {
      aRevoir.add((CarteCandidate(id: id, moduleId: moduleId, echeance: echeance), 0));
    }
  }
  aRevoir.sort((a, b) {
    final parDate = a.$1.echeance!.compareTo(b.$1.echeance!);
    return parDate != 0 ? parDate : a.$1.id.compareTo(b.$1.id);
  });
  nouvelles.sort((a, b) => a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$1.id.compareTo(b.$1.id));
  return composerSerie(aRevoir: [for (final c in aRevoir) c.$1], nouvelles: [for (final c in nouvelles) c.$1]);
}

class DepotSeances {
  /// [horloge] donne l'instant présent : l'heure du téléphone, ou une heure fixe dans les tests.
  DepotSeances(this._base, {DateTime Function()? horloge}) : _horloge = horloge ?? DateTime.now;

  final Database _base;
  final DateTime Function() _horloge;

  /// La série du jour du cours, composée maintenant (US-11, RG-25).
  Future<SerieDuJour> serieDuJour(int coursId) => serieDuJourDe(_base, coursId, _horloge());

  /// Le cours a-t-il des cartes actives dans un module débloqué (même si aucune n'est à réviser aujourd'hui) ?
  Future<bool> revisable(int coursId) async => (await _base.rawQuery('$_cartesActives LIMIT 1', [coursId])).isNotEmpty;

  /// La prochaine révision prévue après aujourd'hui, ou null s'il n'y en a pas (US-11 CA-6).
  Future<ProchaineRevision?> prochaineRevision(int coursId) async {
    final demain = finDuJour(_horloge());
    final dates = [
      for (final l in await _base.rawQuery(_cartesActives, [coursId]))
        if (l['date_echeance'] != null && l['etat_memorisation'] != 'nouvelle')
          DateTime.parse(l['date_echeance']! as String).toLocal(),
    ].where((d) => !d.isBefore(demain)).toList();
    if (dates.isEmpty) return null;
    dates.sort();
    final jour = DateTime(dates.first.year, dates.first.month, dates.first.day);
    final lendemain = DateTime(jour.year, jour.month, jour.day + 1);
    return ProchaineRevision(jour: jour, nbCartes: dates.where((d) => d.isBefore(lendemain)).length);
  }

  /// Les cartes de la série, dans son ordre, telles que la séance les affiche.
  Future<List<CarteDeSeance>> cartes(SerieDuJour serie) async {
    final ids = [for (final c in serie.cartes) c.id];
    if (ids.isEmpty) return const [];
    final lignes = await _base.rawQuery('''
      SELECT c.carte_id, c.question, t.code FROM carte c JOIN type_carte t ON t.type_carte_id = c.type_carte_id
      WHERE c.carte_id IN (${ids.join(', ')})''');
    final parId = {
      for (final l in lignes)
        l['carte_id']! as int: CarteDeSeance(
          id: l['carte_id']! as int,
          question: l['question']! as String,
          qcm: l['code'] == 'qcm',
        ),
    };
    return [for (final id in ids) parId[id]!];
  }
}
