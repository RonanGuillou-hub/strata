// Accès aux séances : la série du jour d'un cours et ce que la carte du jour de l'accueil en dit (US-11, EF-14) ;
// la séance elle-même et l'enregistrement des réponses : QCM (US-12, EF-15) et question ouverte (US-13, EF-16).
// L'avancement, la pause et la fin de séance viendront avec US-15.
import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../regles/repetition_espacee.dart';
import '../regles/serie_du_jour.dart';
import 'depot_verification.dart' show SectionOrigine;

export '../regles/serie_du_jour.dart' show CarteCandidate, SerieDuJour;
export 'depot_verification.dart' show SectionOrigine;

/// La prochaine révision prévue d'un cours à jour : son jour (date locale) et son nombre de cartes (US-11 CA-6).
class ProchaineRevision {
  const ProchaineRevision({required this.jour, required this.nbCartes});
  final DateTime jour;
  final int nbCartes;
}

/// Une carte telle que la séance l'affiche : la carte de la vérification, sans les décisions (US-12 CA-6).
class CarteDeSeance {
  const CarteDeSeance({
    required this.id,
    required this.question,
    required this.qcm,
    this.module = '',
    this.reponse = '',
    this.propositions = const [],
    this.palier = 'simple',
    this.eclaircissement = '',
    this.section,
  });

  final int id;
  final String question;
  final bool qcm;

  /// Le nom du module de la carte, pour la ligne de contexte (US-12 CA-9).
  final String module;
  final String reponse;

  /// Les quatre propositions d'un QCM, dont la réponse ; vide pour une question ouverte.
  final List<String> propositions;

  /// Le palier affiché : le palier corrigé s'il existe, sinon le palier proposé (RG-47).
  final String palier;
  final String eclaircissement;
  final SectionOrigine? section;
}

/// Ce qu'une réponse a donné : juste ou fausse, et la prochaine révision prévue par FSRS (RG-29).
class Verdict {
  const Verdict({required this.juste, required this.echeance});
  final bool juste;
  final DateTime echeance;
}

/// Les cartes actives des modules validés et débloqués du cours (RG-25), avec le rang de leur module.
const _cartesActives = '''
  SELECT c.carte_id, c.module_id, c.etat_memorisation, c.date_echeance, c.date_revision, m.rang
  FROM carte c JOIN module m ON m.module_id = c.module_id
  WHERE m.cours_id = ? AND m.archive = 0 AND m.etat_preparation = 'valide' AND m.etat_progression <> 'bloque'
    AND c.decision = 'acceptee' ''';

DateTime? _date(Object? texte) => texte == null ? null : DateTime.parse(texte as String);

/// Compose la série du jour du cours [coursId] à l'instant [maintenant] (RG-25) : les cartes à revoir, de la plus
/// en retard à la plus récente, puis les cartes nouvelles dans l'ordre des modules et de la génération. Une carte
/// déjà révisée aujourd'hui n'y revient pas avant demain (décision du 29/11/2026).
Future<SerieDuJour> serieDuJourDe(DatabaseExecutor base, int coursId, DateTime maintenant) async {
  final lignes = await base.rawQuery(_cartesActives, [coursId]);
  final aRevoir = <CarteCandidate>[];
  final nouvelles = <(CarteCandidate, int)>[];
  for (final l in lignes) {
    if (revueAujourdhui(_date(l['date_revision']), maintenant)) continue;
    final id = l['carte_id']! as int;
    final moduleId = l['module_id']! as int;
    final echeance = _date(l['date_echeance']);
    if (l['etat_memorisation'] == 'nouvelle' || echeance == null) {
      nouvelles.add((CarteCandidate(id: id, moduleId: moduleId), l['rang']! as int));
    } else if (aRevoirAujourdhui(echeance, maintenant)) {
      aRevoir.add(CarteCandidate(id: id, moduleId: moduleId, echeance: echeance));
    }
  }
  aRevoir.sort((a, b) {
    final parDate = a.echeance!.compareTo(b.echeance!);
    return parDate != 0 ? parDate : a.id.compareTo(b.id);
  });
  nouvelles.sort((a, b) => a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$1.id.compareTo(b.$1.id));
  return composerSerie(aRevoir: aRevoir, nouvelles: [for (final c in nouvelles) c.$1]);
}

String _jourLocal(DateTime d) {
  final l = d.toLocal();
  String deux(int n) => n.toString().padLeft(2, '0');
  return '${l.year}-${deux(l.month)}-${deux(l.day)}';
}

class DepotSeances {
  /// [horloge] donne l'instant présent : l'heure du téléphone, ou une heure fixe dans les tests. [fsrs] calcule
  /// la prochaine révision (T-08) ; les tests peuvent lui enlever son léger hasard.
  DepotSeances(this._base, {DateTime Function()? horloge, RepetitionEspacee? fsrs})
    : _horloge = horloge ?? DateTime.now,
      _fsrs = fsrs ?? RepetitionEspacee();

  final Database _base;
  final DateTime Function() _horloge;
  final RepetitionEspacee _fsrs;

  /// L'instant présent, tel que le voit le dépôt.
  DateTime get maintenant => _horloge();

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
          (_date(l['date_echeance'])!.toLocal()).isBefore(demain) ? demain : _date(l['date_echeance'])!.toLocal(),
    ];
    if (dates.isEmpty) return null;
    dates.sort();
    final jour = DateTime(dates.first.year, dates.first.month, dates.first.day);
    final lendemain = DateTime(jour.year, jour.month, jour.day + 1);
    return ProchaineRevision(jour: jour, nbCartes: dates.where((d) => d.isBefore(lendemain)).length);
  }

  /// Commence une séance sur le cours, à l'appui sur « Réviser » (US-12, choix du 29/11/2026) : la série vient d'être
  /// composée et ne changera plus (RG-26). Renvoie l'identifiant de la séance.
  Future<int> commencer(int coursId, SerieDuJour serie) => _base.insert('seance', {
    'cours_id': coursId,
    'date_jour': _jourLocal(_horloge()),
    'nb_cartes_prevues': serie.taille,
  });

  /// Les cartes de la série, dans son ordre, telles que la séance les affiche.
  Future<List<CarteDeSeance>> cartes(SerieDuJour serie) async {
    final ids = [for (final c in serie.cartes) c.id];
    if (ids.isEmpty) return const [];
    final lignes = await _base.rawQuery('''
      SELECT c.carte_id, m.nom AS module, t.code AS type, c.question, c.reponse, c.propositions, c.palier, c.palier_corrige,
             c.eclaircissement, s.titre AS section_titre, s.contenu AS section_contenu,
             COALESCE(r.nom_fichier, r.titre) AS fichier, tr.code AS type_ressource
      FROM carte c
        JOIN module m ON m.module_id = c.module_id
        JOIN type_carte t ON t.type_carte_id = c.type_carte_id
        JOIN ressource r ON r.ressource_id = c.ressource_id
        JOIN type_ressource tr ON tr.type_ressource_id = r.type_ressource_id
        LEFT JOIN section s ON s.section_id = c.section_id
      WHERE c.carte_id IN (${ids.join(', ')})''');
    final parId = {
      for (final l in lignes)
        l['carte_id']! as int: CarteDeSeance(
          id: l['carte_id']! as int,
          question: l['question']! as String,
          qcm: l['type'] == 'qcm',
          module: l['module']! as String,
          reponse: l['reponse']! as String,
          propositions: l['propositions'] == null
              ? const []
              : List<String>.from(jsonDecode(l['propositions']! as String) as List),
          palier: (l['palier_corrige'] ?? l['palier'])! as String,
          eclaircissement: l['eclaircissement']! as String,
          section: SectionOrigine(
            titre: l['section_titre'] as String?,
            contenu: l['section_contenu'] as String? ?? '',
            fichier: l['fichier']! as String,
            typeRessource: l['type_ressource']! as String,
          ),
        ),
    };
    return [for (final id in ids) parId[id]!];
  }

  /// Enregistre la réponse [choix] au QCM [carte] dans la séance [seanceId] (US-12 CA-2, CA-3, CA-5) : la note est
  /// jugée par l'application (juste → « bien », faux → « à revoir », T-08 CA-2).
  Future<Verdict> repondreQcm({
    required int seanceId,
    required CarteDeSeance carte,
    required String choix,
    required Duration duree,
  }) => _noter(seanceId, carte, Note.deQcm(juste: choix == carte.reponse), choix, duree);

  /// Enregistre le niveau [etoiles] (1 à 4) que l'apprenant donne à la question ouverte [carte] (US-13 CA-3) :
  /// ★ → « à revoir », ★★ → « difficile », ★★★ → « bien », ★★★★ → « facile » (RG-28). Pas de réponse choisie.
  Future<Verdict> repondreOuverte({
    required int seanceId,
    required CarteDeSeance carte,
    required int etoiles,
    required Duration duree,
  }) => _noter(seanceId, carte, Note.deEtoiles(etoiles), null, duree);

  /// FSRS calcule la prochaine révision (RG-29), et la révision garde sa date, son résultat, la réponse choisie et sa
  /// durée (RG-31) ; qui l'a jugée se lit sur le type de la carte. Tout ou rien. Une carte notée « à revoir » est
  /// fausse, les autres justes (US-13 CA-7).
  Future<Verdict> _noter(int seanceId, CarteDeSeance carte, Note note, String? choix, Duration duree) =>
      _base.transaction((txn) async {
        final ligne = (await txn.query('carte', where: 'carte_id = ?', whereArgs: [carte.id])).single;
        final memoire = _fsrs.reviser(MemoireCarte.deLigne(ligne), note, le: _horloge());
        await txn.update('carte', memoire.versLigne(), where: 'carte_id = ?', whereArgs: [carte.id]);
        await txn.insert('revision', {
          'carte_id': carte.id,
          'seance_id': seanceId,
          'resultat': note.code,
          'reponse_choisie': choix,
          'duree_secondes': duree.inSeconds,
        });
        await txn.rawUpdate('UPDATE seance SET nb_cartes_revisees = nb_cartes_revisees + 1 WHERE seance_id = ?', [
          seanceId,
        ]);
        return Verdict(juste: note != Note.aRevoir, echeance: memoire.dateEcheance!);
      });
}
