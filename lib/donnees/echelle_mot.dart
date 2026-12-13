// Lit les échelles des mots dans la base (US-59) : les cartes d'une même ressource « mot », rangées par l'échelon de
// leur type de carte. Aucune donnée de plus : l'échelon et « acquise » se déduisent de la mémorisation des cartes.
import 'package:sqflite/sqflite.dart';

import '../configuration.dart' show essaiExercices;
import '../regles/echelle_mot.dart';
import '../regles/repetition_espacee.dart';
import 'exercices_mot.dart' show sansExerciceImpossible;
import 'valeurs_depart.dart' show typesDuMot;

export '../regles/echelle_mot.dart' show Echelon, RythmeMots;

/// Le rythme des mots du cours [coursId] (US-59 CA-2) : le sien, sinon celui des Paramètres, sinon « Normal ». Lu sur
/// les lignes entières : une base d'avant la version 21 (mise à jour, tests) n'a pas encore les colonnes.
Future<RythmeMots> rythmeDuCours(DatabaseExecutor base, int coursId) async {
  final cours = (await base.query('cours', where: 'cours_id = ?', whereArgs: [coursId])).firstOrNull;
  final parametres = (await base.query('parametres')).firstOrNull;
  return RythmeMots.deCode(cours?['rythme_mots']) ?? RythmeMots.deCode(parametres?['rythme_mots']) ?? RythmeMots.normal;
}

/// L'échelon de chaque carte de mot du cours [coursId] ou du module [moduleId], par identifiant de carte ; une carte
/// qui ne vient pas d'un mot, ou rejetée, n'y figure pas (CA-4, CA-5).
Future<Map<int, Echelon>> echelonsDesMots(DatabaseExecutor base, {int? coursId, int? moduleId}) async {
  assert((coursId == null) != (moduleId == null));
  final lignes = await base.rawQuery(
    '''
    SELECT m.cours_id, c.carte_id, c.ressource_id, c.decision, t.code AS type, c.etat_memorisation, c.date_echeance, c.date_revision,
      c.stabilite, c.difficulte, c.etape
    FROM carte c JOIN type_carte t USING (type_carte_id) JOIN module m USING (module_id)
      JOIN ressource r ON r.ressource_id = c.ressource_id
      JOIN type_ressource tr ON tr.type_ressource_id = r.type_ressource_id
    WHERE tr.code = 'mot' AND c.decision <> 'rejetee' $sansExerciceImpossible
      AND ${coursId != null ? 'm.cours_id' : 'm.module_id'} = ?''',
    [coursId ?? moduleId],
  );
  if (lignes.isEmpty) return const {};
  final rythme = essaiExercices ? RythmeMots.rapide : await rythmeDuCours(base, lignes.first['cours_id']! as int);
  final ordres = {for (final t in typesDuMot) t.code: t.echelon};
  return echelonsDe([
    for (final l in lignes)
      if (ordres[l['type']] case final ordre?)
        CarteDeMot(
          id: l['carte_id']! as int,
          motId: l['ressource_id']! as int,
          ordre: essaiExercices ? _ordreEssai(ordre) : ordre,
          acceptee: l['decision'] == 'acceptee',
          memoire: MemoireCarte.deLigne(l),
        ),
  ], rythme: rythme);
}

/// Construction d'essai (voir [essaiExercices]) : les exercices passent avant les autres cartes.
int _ordreEssai(int ordre) => switch (ordre) {
  6 => -3,
  5 => -2,
  7 => -1,
  _ => ordre,
};
