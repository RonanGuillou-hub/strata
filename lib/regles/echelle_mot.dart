// L'échelle d'un mot (US-59, US-74) : règle pure, sans base ni écran. La première carte d'un mot (la reconnaissance)
// est seule active ; une fois passée, toutes les autres le deviennent ensemble, sans ordre entre elles. Les dépôts
// lisent les cartes, cette règle les situe.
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

/// La place d'une carte dans l'échelle de son mot : son [rang] range les cartes du mot dans la liste (US-63 CA-7).
class Echelon {
  const Echelon({
    required this.rang,
    required this.total,
    this.active = false,
    this.acquise = false,
    this.enAttente = false,
  });
  final int rang;
  final int total;

  /// Une carte du mot qu'on révise en ce moment : la première seule, puis toutes les autres (US-74 CA-1, CA-2).
  final bool active;

  /// Passée, et pas la dernière du mot : elle n'est plus proposée et compte comme retenue (US-59 CA-2, US-74 CA-4).
  final bool acquise;

  /// Attend que la première carte du mot soit passée (US-74 CA-1, CA-5).
  final bool enAttente;
}

/// L'échelon de chaque carte, par identifiant (US-74). La première carte acceptée d'un mot est seule active tant
/// qu'elle ne reviendra pas après l'écart du [rythme] ; ensuite elle est acquise, et les autres cartes acceptées sont
/// actives ensemble, chacune acquise à son tour une fois passée ; toutes passées, la dernière continue de revenir.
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
    final actives = <CarteDeMot>{};
    final acquises = <CarteDeMot>{};
    if (acceptees.isNotEmpty) {
      final premiere = acceptees.first;
      final suivantes = acceptees.skip(1).toList();
      if (!passee(premiere) || suivantes.isEmpty) {
        actives.add(premiere);
      } else {
        acquises.add(premiere);
        final enCours = suivantes.where((c) => !passee(c)).toList();
        actives.addAll(enCours.isEmpty ? [suivantes.last] : enCours);
        acquises.addAll(suivantes.where((c) => !actives.contains(c)));
      }
    }
    for (final (i, c) in echelle.indexed) {
      echelons[c.id] = Echelon(
        rang: i + 1,
        total: echelle.length,
        active: actives.contains(c),
        acquise: acquises.contains(c),
        enAttente: c.acceptee && !actives.contains(c) && !acquises.contains(c),
      );
    }
  }
  return echelons;
}
