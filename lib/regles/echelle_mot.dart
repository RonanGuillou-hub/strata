// L'échelle d'un mot (US-59) : règle pure, sans base ni écran. Les cartes d'un mot se suivent, de la plus facile à la
// plus difficile, une seule active à la fois ; les dépôts lisent les cartes, cette règle les situe.
import 'repetition_espacee.dart';

/// Le rythme des mots (US-59 CA-2) : à partir de quel écart avant sa prochaine révision une carte laisse la place à la
/// suivante. Réglé dans Paramètres, et par cours de langue.
enum RythmeMots {
  rapide('Rapide', 2, 'Une bonne réponse suffit.'),
  normal('Normal', 7, 'Deux bonnes réponses, en général.'),
  approfondi('Approfondi', 21, 'Trois bonnes réponses, en général.');

  const RythmeMots(this.libelle, this.jours, this.explication);
  final String libelle;

  /// L'écart, en jours. Une carte juste revient au plus tôt dans 2 jours : « Rapide » en demande donc une seule.
  final int jours;
  final String explication;

  /// Le rythme écrit en base ; null s'il n'y en a pas.
  static RythmeMots? deCode(Object? code) => values.where((r) => r.name == code).firstOrNull;
}

/// Une carte d'un mot, telle que l'échelle la regarde : son [ordre] est l'échelon de son type de carte.
class CarteDeMot {
  const CarteDeMot({
    required this.id,
    required this.motId,
    required this.ordre,
    required this.acceptee,
    required this.memoire,
  });
  final int id;
  final int motId;
  final int ordre;

  /// Acceptée à la vérification ; sinon encore à vérifier. Une carte rejetée n'entre pas dans l'échelle (CA-4).
  final bool acceptee;
  final MemoireCarte memoire;
}

/// La place d'une carte dans l'échelle de son mot (CA-3) : « 2 sur 5 ».
class Echelon {
  const Echelon({required this.rang, required this.total, this.active = false, this.acquise = false});
  final int rang;
  final int total;

  /// La carte du mot qu'on révise en ce moment (CA-1) ; les autres attendent, ou sont acquises.
  final bool active;

  /// Remplacée par celle de l'échelon suivant : elle n'est plus proposée (CA-2).
  final bool acquise;
}

/// L'échelon de chaque carte, par identifiant. La carte active d'un mot est la première, dans l'ordre, qui ne
/// reviendra pas encore dans l'écart du [rythme] ; toutes passées, c'est la dernière, qui continue de revenir.
Map<int, Echelon> echelonsDe(Iterable<CarteDeMot> cartes, {RythmeMots rythme = RythmeMots.normal}) {
  final ecart = Duration(days: rythme.jours);
  bool passee(CarteDeMot c) => (c.memoire.intervalle ?? Duration.zero) >= ecart;
  final parMot = <int, List<CarteDeMot>>{};
  for (final c in cartes) {
    (parMot[c.motId] ??= []).add(c);
  }
  final echelons = <int, Echelon>{};
  for (final echelle in parMot.values) {
    echelle.sort((a, b) => a.ordre != b.ordre ? a.ordre.compareTo(b.ordre) : a.id.compareTo(b.id));
    final acceptees = [...echelle.where((c) => c.acceptee)];
    final active = acceptees.where((c) => !passee(c)).firstOrNull ?? acceptees.lastOrNull;
    final rangActive = active == null ? -1 : echelle.indexOf(active);
    for (final (i, c) in echelle.indexed) {
      echelons[c.id] = Echelon(
        rang: i + 1,
        total: echelle.length,
        active: i == rangActive,
        acquise: c.acceptee && i < rangActive,
      );
    }
  }
  return echelons;
}
