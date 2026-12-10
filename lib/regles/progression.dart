// Progression d'un module (US-17, RG-34 à RG-39) : règle pure, sans base ni écran. Les cartes sont lues par
// la couche données ; cette règle calcule la rétention et l'état qui en découle.
import '../configuration.dart' show seuilConsolidation, seuilDeblocage, seuilMaitrise;
import '../donnees/depot_modules.dart' show EtatProgression;
import 'repetition_espacee.dart' show EtatMemorisation, MemoireCarte;

/// Une carte active d'un module, pour la rétention : son poids (2 pour un QCM, 1 pour une question ouverte, RG-35,
/// lu dans `type_carte`) et sa mémoire.
class CarteSuivie {
  const CarteSuivie({required this.poids, required this.memoire, this.acquise = false});
  final int poids;
  final MemoireCarte memoire;

  /// Carte d'un mot remplacée par celle de l'échelon suivant : elle compte comme retenue (US-59 CA-2).
  final bool acquise;
}

/// Rétention d'un module (RG-35) : la part pondérée de ses cartes actives retenues durablement (RG-34), cartes
/// jamais vues comprises.
class Retention {
  const Retention({this.total = 0, this.retenu = 0, this.vu = 0, this.cartes = 0, this.vues = 0, this.retenues = 0});

  /// Calcule la rétention des [cartes] actives d'un module.
  factory Retention.de(Iterable<CarteSuivie> cartes) {
    var total = 0, retenu = 0, vu = 0, nombre = 0, vues = 0, retenues = 0;
    for (final c in cartes) {
      nombre++;
      total += c.poids;
      if (c.memoire.etat != EtatMemorisation.nouvelle) {
        vues++;
        vu += c.poids;
      }
      if (c.acquise || c.memoire.retenueDurablement) {
        retenues++;
        retenu += c.poids;
      }
    }
    return Retention(total: total, retenu: retenu, vu: vu, cartes: nombre, vues: vues, retenues: retenues);
  }

  /// La rétention d'un cours : celles de ses modules validés additionnées, pondérées comme pour un module (US-30
  /// CA-2, RG-35).
  factory Retention.somme(Iterable<Retention> modules) {
    var total = 0, retenu = 0, vu = 0, cartes = 0, vues = 0, retenues = 0;
    for (final r in modules) {
      total += r.total;
      retenu += r.retenu;
      vu += r.vu;
      cartes += r.cartes;
      vues += r.vues;
      retenues += r.retenues;
    }
    return Retention(total: total, retenu: retenu, vu: vu, cartes: cartes, vues: vues, retenues: retenues);
  }

  /// Poids de toutes les cartes, et poids des cartes retenues durablement.
  final int total;
  final int retenu;

  /// Poids des cartes vues au moins une fois, pondéré comme la rétention (US-28 CA-1, RG-35).
  final int vu;

  /// Nombre de cartes actives, de cartes vues au moins une fois, de cartes retenues durablement (fiche, CA-10).
  final int cartes;
  final int vues;
  final int retenues;

  /// Aucune carte : pas de rétention (module « sans carte », RG-23, ou pas encore validé).
  bool get mesurable => total > 0;

  /// Au moins une carte révisée : la fiche montre la rétention (US-17 CA-11).
  bool get revise => vues > 0;

  /// Valeur entre 0 et 1, pour la jauge ; 0 sans carte.
  double get valeur => total == 0 ? 0 : retenu / total;

  /// Pourcentage entier, arrondi vers le bas pour ne jamais afficher un seuil qui n'est pas atteint (49,5 % s'affiche
  /// 49 %, US-18). Les seuils se comparent sans arrondi ([atteint]).
  int get pourcentage => total == 0 ? 0 : retenu * 100 ~/ total;

  /// La part pondérée des cartes vues, entre 0 et 1, pour le vert pâle de la jauge (US-28 CA-1) ; elle ne compte
  /// pour aucun seuil (CA-3).
  double get valeurVues => total == 0 ? 0 : vu / total;

  /// La même, en pour cent entiers arrondis vers le bas (« cartes vues 40 % », CA-4).
  int get pourcentageVues => total == 0 ? 0 : vu * 100 ~/ total;

  /// La rétention atteint [seuil] pour cent, calcul exact en entiers (64 sur 100 n'atteint pas 65).
  bool atteint(int seuil) => total > 0 && retenu * 100 >= seuil * total;

  /// La rétention des seules cartes vues atteint [seuil] pour cent : une carte jamais vue n'est pas un oubli (T-17
  /// CA-4, module qui reçoit des cartes). Les cartes retenues sont toutes des cartes vues.
  bool atteintSurVues(int seuil) => vu > 0 && retenu * 100 >= seuil * vu;

  /// Le module suivant se débloque (RG-39).
  bool get debloqueLeSuivant => atteint(seuilDeblocage);

  /// Toutes les cartes ont été vues au moins une fois (condition de la maîtrise, RG-37).
  bool get toutesVues => cartes > 0 && vues == cartes;
}

/// L'état de progression d'un module révisable après le calcul de sa [retention] (RG-37, RG-38). Un module bloqué
/// le reste : seul le module précédent le débloque (RG-39). Un module débloqué ne revient jamais à « bloqué ». Un
/// module maîtrisé qui reçoit des cartes redevient débloqué ([rouvrirApresApport], T-17 CA-5).
EtatProgression etatApres(EtatProgression actuel, Retention retention) => switch (actuel) {
  EtatProgression.bloque => EtatProgression.bloque,
  // Sur les cartes vues seulement (T-17 CA-4) : des cartes arrivées depuis ne font pas croire à un oubli.
  EtatProgression.maitrise when !retention.atteintSurVues(seuilConsolidation) => EtatProgression.aConsolider,
  EtatProgression.maitrise => EtatProgression.maitrise,
  _ when retention.toutesVues && retention.atteint(seuilMaitrise) => EtatProgression.maitrise,
  _ => actuel,
};
