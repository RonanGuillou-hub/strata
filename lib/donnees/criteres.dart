// Les critères de réussite de chaque cours (US-19, EF-23 ; cahier des charges, partie 1.6) : C1, progression réelle
// (au moins un module maîtrisé en 30 séances au plus) ; C2, fiabilité des cartes (au moins 80 % des cartes acceptées
// à la vérification, mesurée sur au moins 50 cartes). Lus dans la base, puis jugés.
import 'package:sqflite/sqflite.dart';

import '../configuration.dart' show cartesPourFiabilite, objectifSeances, seuilFiabilite;
import 'depot_cours.dart';

/// Ce qu'il faut savoir d'un cours pour juger ses deux critères.
class CriteresCours {
  const CriteresCours({
    required this.cours,
    required this.seances,
    required this.maitrises,
    required this.seancesALaMaitrise,
    required this.verifiees,
    required this.acceptees,
  });

  final Cours cours;

  /// Les séances comptées du cours : une par jour où une carte a été révisée (RG-33).
  final int seances;

  /// Les modules du cours déjà maîtrisés au moins une fois (date de première maîtrise).
  final int maitrises;

  /// Les séances comptées jusqu'au jour de la première maîtrise ; null si aucun module ne l'a été.
  final int? seancesALaMaitrise;

  /// Les cartes vérifiées (acceptées ou rejetées), et les acceptées.
  final int verifiees;
  final int acceptees;

  /// La part des cartes acceptées, arrondie vers le bas comme la rétention ; 0 sans carte vérifiée.
  int get pourcentage => verifiees == 0 ? 0 : acceptees * 100 ~/ verifiees;
}

/// Où en est un critère : atteint (vert), en cours (bleu), non atteint (orange pâle), en attente (gris).
enum EtatCritere { atteint, enCours, nonAtteint, attente }

typedef JugementCritere = ({EtatCritere etat, String texte});

String _n(int n, String mot) => n > 1 ? '$n ${mot}s' : '$n $mot';

/// C1, progression réelle (US-19 CA-2) : atteint si un module a été maîtrisé pour la première fois dans les 30
/// premières séances du cours (il le reste ensuite) ; non atteint après 30 séances sans cela.
JugementCritere etatC1(CriteresCours c) {
  final aLaMaitrise = c.seancesALaMaitrise;
  if (aLaMaitrise != null && aLaMaitrise <= objectifSeances) {
    return (
      etat: EtatCritere.atteint,
      texte:
          'Atteint : ${_n(c.maitrises, 'module')} ${c.maitrises > 1 ? 'maîtrisés' : 'maîtrisé'} '
          'en ${_n(aLaMaitrise, 'séance')}',
    );
  }
  if (c.seances == 0) return (etat: EtatCritere.attente, texte: 'Pas encore de séance');
  if (c.seances >= objectifSeances) {
    return (etat: EtatCritere.nonAtteint, texte: 'Non atteint : $objectifSeances séances sans module maîtrisé');
  }
  final reste = objectifSeances - c.seances;
  return (etat: EtatCritere.enCours, texte: 'En cours : il reste ${_n(reste, 'séance')}');
}

/// C2, fiabilité des cartes (US-19 CA-3) : mesurable à partir de 50 cartes vérifiées ; atteint à 80 % ou plus.
JugementCritere etatC2(CriteresCours c) {
  if (c.verifiees < cartesPourFiabilite) {
    final reste = cartesPourFiabilite - c.verifiees;
    return (etat: EtatCritere.attente, texte: 'Pas encore mesurable : ${_n(reste, 'carte')} à vérifier');
  }
  if (c.acceptees * 100 >= seuilFiabilite * c.verifiees) {
    return (etat: EtatCritere.atteint, texte: 'Atteint : au moins $seuilFiabilite %');
  }
  return (etat: EtatCritere.nonAtteint, texte: 'Sous l’objectif : ${c.pourcentage} % pour $seuilFiabilite %');
}

String _mot(EtatCritere e) => switch (e) {
  EtatCritere.atteint => 'atteint',
  EtatCritere.enCours => 'en cours',
  EtatCritere.nonAtteint => 'non atteint',
  EtatCritere.attente => 'pas encore mesurable',
};

/// « 1 module maîtrisé · 12 séances sur 30 ».
String valeurC1(CriteresCours c) =>
    '${_n(c.maitrises, 'module')} ${c.maitrises > 1 ? 'maîtrisés' : 'maîtrisé'} · ${c.seances} '
    '${c.seances > 1 ? 'séances' : 'séance'} sur $objectifSeances';

/// Ce que le lecteur d'écran dit de C1 (US-19 CA-5).
String phraseC1(CriteresCours c) {
  final e = etatC1(c).etat;
  return 'Progression réelle, ${valeurC1(c).replaceAll(' · ', ', ')}, '
      '${e == EtatCritere.attente ? 'pas encore de séance' : _mot(e)}';
}

/// Ce que le lecteur d'écran dit de C2 (US-19 CA-5).
String phraseC2(CriteresCours c) {
  final e = etatC2(c).etat;
  if (e == EtatCritere.attente) {
    return 'Fiabilité des cartes, ${_n(c.verifiees, 'carte')} '
        '${c.verifiees > 1 ? 'vérifiées' : 'vérifiée'} sur $cartesPourFiabilite, pas encore mesurable';
  }
  return 'Fiabilité des cartes, ${c.pourcentage} % des cartes acceptées, ${c.verifiees} vérifiées, ${_mot(e)}';
}

class DepotCriteres {
  DepotCriteres(this._base);

  final Database _base;

  /// Les critères de chaque cours non archivé, dans l'ordre de l'onglet Cours (US-19 CA-1).
  Future<List<CriteresCours>> lire() async => [for (final c in await DepotCours(_base).lister()) await _de(c)];

  Future<CriteresCours> _de(Cours cours) async {
    Future<int> n(String sql, List<Object?> args) async => ((await _base.rawQuery(sql, args)).single['n'] as int?) ?? 0;
    const seances = 'SELECT COUNT(DISTINCT date_jour) AS n FROM seance WHERE cours_id = ? AND nb_cartes_revisees > 0';
    final premiere =
        (await _base.rawQuery(
              'SELECT MIN(date_premiere_maitrise) AS d FROM module WHERE cours_id = ? AND date_premiere_maitrise IS NOT NULL',
              [cours.id],
            )).single['d']
            as String?;
    int? aLaMaitrise;
    if (premiere != null) {
      final d = DateTime.parse(premiere).toLocal();
      final jour = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      aLaMaitrise = await n('$seances AND date_jour <= ?', [cours.id, jour]);
    }
    const cartes = 'FROM carte c JOIN module m USING (module_id) WHERE m.cours_id = ?';
    // Les exercices, fabriqués par l'application, ne sont pas vérifiés : ils ne comptent pas dans la fiabilité (US-53).
    const verifiees = "$cartes AND c.origine <> 'exercice'";
    return CriteresCours(
      cours: cours,
      seances: await n(seances, [cours.id]),
      maitrises: await n('SELECT COUNT(*) AS n FROM module WHERE cours_id = ? AND date_premiere_maitrise IS NOT NULL', [
        cours.id,
      ]),
      seancesALaMaitrise: aLaMaitrise,
      verifiees: await n("SELECT COUNT(*) AS n $verifiees AND c.decision IN ('acceptee', 'rejetee')", [cours.id]),
      acceptees: await n("SELECT COUNT(*) AS n $verifiees AND c.decision = 'acceptee'", [cours.id]),
    );
  }
}
