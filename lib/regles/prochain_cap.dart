// Prochain cap (US-18, EF-22) : règle pure, sans base ni écran. Parmi les modules révisables de tous les cours, le
// plus proche de son étape suivante : 50 % de rétention tant que le module suivant est bloqué (son déblocage,
// RG-39), puis 80 % (la maîtrise, RG-37).
import '../configuration.dart' show seuilDeblocage, seuilMaitrise;
import '../donnees/depot_modules.dart' show EtatPreparation, EtatProgression, Module;

/// Le prochain cap d'un module : le seuil visé, ce qu'il débloque ou donne, et l'écart restant.
class Cap {
  const Cap({required this.module, required this.seuil});

  final Module module;

  /// 50 (déblocage du suivant) ou 80 (maîtrise), en pour cent.
  final int seuil;

  bool get deblocage => seuil == seuilDeblocage;

  /// La rétention du module, en pour cent entiers, arrondie vers le bas : un module à 49,5 % n'a pas atteint 50.
  int get pourcentage => module.retention.pourcentage;

  /// Les points qui restent jusqu'au seuil (« encore 8 points »).
  int get ecart => seuil - pourcentage;

  /// « encore 8 points pour le maîtriser », « encore 1 point pour débloquer le suivant ».
  String get reste =>
      'encore $ecart ${ecart > 1 ? 'points' : 'point'} pour '
      '${deblocage ? 'débloquer le suivant' : 'le maîtriser'}';
}

/// Le cap le plus proche parmi les modules des [cours], chacun dans l'ordre du cours (US-18 CA-2, CA-3) ; null si
/// aucun module n'a de cap (rien de révisable, ou tout est maîtrisé et débloqué). Seuls comptent les modules
/// validés, avec des cartes, et débloqués ; un module « sans carte » est sauté (RG-23). À écart égal, le premier.
Cap? prochainCap(Iterable<List<Module>> cours) {
  Cap? meilleur;
  for (final modules in cours) {
    final suivis = [
      for (final m in modules)
        if (m.etatPreparation != EtatPreparation.valide || !m.sansCarte) m,
    ];
    for (final (i, m) in suivis.indexed) {
      if (m.etatPreparation != EtatPreparation.valide || m.etatProgression == EtatProgression.bloque) continue;
      if (!m.retention.mesurable) continue;
      final suivantBloque = i + 1 < suivis.length && suivis[i + 1].etatProgression == EtatProgression.bloque;
      // Un module déjà à 50 % dont le suivant serait encore bloqué vise la maîtrise : le déblocage est acquis.
      final seuil = suivantBloque && !m.retention.debloqueLeSuivant
          ? seuilDeblocage
          : m.etatProgression == EtatProgression.maitrise
          ? null
          : seuilMaitrise;
      if (seuil == null) continue;
      final cap = Cap(module: m, seuil: seuil);
      if (meilleur == null || cap.ecart < meilleur.ecart) meilleur = cap;
    }
  }
  return meilleur;
}
