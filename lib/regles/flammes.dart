// Flammes (US-92) : règle pure, sans base ni écran. Chaque séance, terminée ou non (essai du 16/12), rapporte la somme des paliers de ses
// cartes révisées (simple 1, intermédiaire 2, expert 3), multipliée selon les jours de suite : ×1 jusqu'au 6e jour,
// ×2 du 7e au 29e, ×3 dès le 30e. Un jour sans séance terminée interrompt la suite et la flamme repart de 0 ; un seul
// jour manqué sur 7 jours glissants (le jour de grâce) est pardonné, sans compter comme un jour de suite. Seule une
// séance terminée fait compter un jour de suite ; une séance interrompue rapporte au multiplicateur du jour.

/// Les points d'une carte révisée selon son palier (RG-47).
int pointsDuPalier(String palier) => switch (palier) {
  'expert' => 3,
  'intermediaire' => 2,
  _ => 1,
};

/// Le multiplicateur des flammes pour une suite de [jours] jours, ce jour compris.
int multiplicateur(int jours) => jours >= 30
    ? 3
    : jours >= 7
    ? 2
    : 1;

/// Une séance avec au moins une carte révisée : son jour (date locale, minuit), son cours, la somme des paliers de
/// ses cartes révisées, et si elle est terminée (seule une séance terminée fait compter le jour dans la suite).
class SeanceComptee {
  const SeanceComptee({
    required this.id,
    required this.coursId,
    required this.jour,
    required this.points,
    this.terminee = true,
  });
  final int id;
  final int coursId;
  final DateTime jour;
  final int points;
  final bool terminee;
}

/// Ce que la flamme dit à l'ouverture, en bulle sous la flamme (US-92 CA-7).
/// Ce que dit la bulle sous la flamme : à l'ouverture, le jour de grâce ou le retour à 0 (US-92 CA-7) ; après le gain
/// d'une séance, le multiplicateur qui change ce jour-là (US-93 CA-3).
enum Annonce { jourDeGrace, remiseAZero, doublement, triplement }

/// L'état des flammes aujourd'hui.
class Flammes {
  const Flammes({
    required this.aujourdhui,
    this.total = 0,
    this.suite = 0,
    this.record = 0,
    this.revisAujourdhui = false,
    this.graceEnCours = false,
    this.graceHier = false,
    this.flammePerdue = false,
    this.joursSansSeance = 0,
    this.gains = const {},
    this.gainsParJour = const {},
  });

  final DateTime aujourdhui;

  /// Les flammes gagnées depuis le début de la suite en cours.
  final int total;

  /// Les jours de suite, aujourd'hui compris s'il a une séance terminée.
  final int suite;

  /// La plus grande flamme atteinte.
  final int record;
  final bool revisAujourdhui;

  /// Un jour de grâce a été pris ces 7 derniers jours : un nouvel oubli ferait repartir la flamme de 0 (le « ! »).
  final bool graceEnCours;

  /// Hier était un jour de grâce.
  final bool graceHier;

  /// La flamme est repartie de 0 depuis la dernière séance (fond rouge clair, bulle).
  final bool flammePerdue;

  /// Les jours sans séance terminée entre la dernière séance et aujourd'hui.
  final int joursSansSeance;

  /// Les flammes rapportées par chaque séance, par identifiant.
  final Map<int, int> gains;

  /// Les flammes rapportées par jour et par cours.
  final Map<(DateTime, int), int> gainsParJour;

  /// L'annonce du jour, tant qu'aucune séance n'est terminée aujourd'hui.
  Annonce? get annonce => revisAujourdhui
      ? null
      : graceHier
      ? Annonce.jourDeGrace
      : flammePerdue
      ? Annonce.remiseAZero
      : null;

  /// Le multiplicateur atteint aujourd'hui par la séance terminée : ×2 au 7e jour de suite, ×3 au 30e (US-93 CA-3).
  Annonce? get palierAtteint => !revisAujourdhui
      ? null
      : suite == 7
      ? Annonce.doublement
      : suite == 30
      ? Annonce.triplement
      : null;

  /// Les jours de suite que compterait aujourd'hui une séance terminée.
  int get suiteDuJour => revisAujourdhui ? suite : suite + 1;

  /// Le multiplicateur d'une séance terminée aujourd'hui.
  int get multiplicateurDuJour => multiplicateur(suiteDuJour);

  /// Les jours qui restent avant le multiplicateur suivant ; null à ×3.
  int? get joursAvantSuivant => suiteDuJour >= 30 ? null : (suiteDuJour >= 7 ? 30 : 7) - suiteDuJour;

  /// Ce que rapporterait aujourd'hui une séance de [points] (US-92 CA-5).
  int gainPossible(int points) => points * multiplicateurDuJour;

  /// Ce qu'a rapporté la séance [id] ; 0 si elle n'a rien rapporté.
  int gainDe(int id) => gains[id] ?? 0;

  /// Ce qu'ont rapporté les séances du [jour] (aujourd'hui par défaut) sur le cours [coursId].
  int gainDuJour(int coursId, {DateTime? jour}) => gainsParJour[(_jour(jour ?? aujourdhui), coursId)] ?? 0;
}

DateTime _jour(DateTime d) => DateTime(d.year, d.month, d.day);

/// Les flammes à partir de toutes les séances terminées (US-92 CA-9 : tout l'historique compte).
Flammes calculerFlammes(List<SeanceComptee> seances, {required DateTime aujourdhui}) {
  final auj = _jour(aujourdhui);
  if (seances.isEmpty) return Flammes(aujourdhui: auj);
  final parJour = <DateTime, List<SeanceComptee>>{};
  for (final s in seances) {
    (parJour[_jour(s.jour)] ??= []).add(s);
  }
  final jours = parJour.keys.toList()..sort();
  var total = 0, suite = 0, record = 0;
  DateTime? grace;
  var perdue = false;
  final gains = <int, int>{};
  final gainsParJour = <(DateTime, int), int>{};
  for (var d = jours.first; !d.isAfter(auj); d = DateTime(d.year, d.month, d.day + 1)) {
    final duJour = parJour[d] ?? const [];
    final compte = duJour.any((s) => s.terminee);
    if (compte) {
      suite++;
      perdue = false;
    }
    if (duJour.isNotEmpty) {
      // Le multiplicateur du jour : celui de la suite, ce jour compris s'il compte.
      final m = multiplicateur(compte ? suite : suite + 1);
      for (final s in [...duJour]..sort((a, b) => a.id.compareTo(b.id))) {
        final g = s.points * m;
        gains[s.id] = g;
        gainsParJour.update((d, s.coursId), (v) => v + g, ifAbsent: () => g);
        total += g;
      }
      if (total > record) record = total;
    }
    if (!compte && d.isBefore(auj) && suite > 0) {
      if (grace != null && d.difference(grace).inDays < 7) {
        total = 0;
        suite = 0;
        grace = null;
        perdue = true;
      } else {
        grace = d;
      }
    }
  }
  final hier = DateTime(auj.year, auj.month, auj.day - 1);
  final comptes = [
    for (final j in jours)
      if (parJour[j]!.any((s) => s.terminee)) j,
  ];
  final derniere = comptes.isEmpty ? auj : comptes.last;
  return Flammes(
    aujourdhui: auj,
    total: total,
    suite: suite,
    record: record,
    revisAujourdhui: parJour[auj]?.any((s) => s.terminee) ?? false,
    graceEnCours: grace != null && auj.difference(grace).inDays < 7,
    graceHier: grace == hier,
    flammePerdue: perdue,
    joursSansSeance: derniere == auj ? 0 : auj.difference(derniere).inDays - 1,
    gains: gains,
    gainsParJour: gainsParJour,
  );
}
