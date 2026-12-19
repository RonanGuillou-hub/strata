// Série du jour (US-11, RG-25) : règle pure, sans base ni écran. Les cartes candidates sont lues par
// DepotSeances ; cette règle les choisit et les ordonne.
import 'dart:math' show Random, max, min;

import '../configuration.dart' show cartesParSerie, cartesParSerieLangue, nouvellesParJour;

/// Une carte active d'un module débloqué, candidate à la série du jour.
class CarteCandidate {
  const CarteCandidate({required this.id, required this.moduleId, this.echeance});

  final int id;
  final int moduleId;

  /// Prochaine révision prévue par FSRS ; null pour une carte nouvelle (jamais révisée).
  final DateTime? echeance;

  bool get nouvelle => echeance == null;
}

/// Les cartes d'une séance, composée au lancement et jamais recomposée ensuite (RG-26).
class SerieDuJour {
  const SerieDuJour({this.aRevoir = const [], this.nouvelles = const [], this.deGrammaire, this.deDocuments = 0});

  final List<CarteCandidate> aRevoir;
  final List<CarteCandidate> nouvelles;

  /// Dans un cours de langue composé par [composerSerieLangue], les cartes nouvelles d'un sujet de grammaire ; null
  /// ailleurs, ou pour une série relue (US-81 CA-5).
  final int? deGrammaire;

  /// Dans un cours de langue, les cartes nouvelles des modules de documents (US-97).
  final int deDocuments;

  /// La série d'un cours de langue dit sa composition (US-81 CA-5).
  bool get detaillee => deGrammaire != null;

  /// Les cartes nouvelles des mots, celles d'un mot déjà commencé comprises (US-81 CA-5).
  int get motsNouveaux => nouvelles.length - (deGrammaire ?? 0) - deDocuments;

  static const vide = SerieDuJour();

  /// Dans l'ordre de la séance : les cartes à revoir d'abord, puis les nouvelles (RG-25).
  List<CarteCandidate> get cartes => [...aRevoir, ...nouvelles];

  /// Les identifiants des cartes, dans l'ordre de la séance.
  List<int> get ids => [for (final c in cartes) c.id];

  int get taille => aRevoir.length + nouvelles.length;
  bool get estVide => taille == 0;

  /// Nombre de cartes de la série dans chaque module (ligne de module, « N à réviser aujourd'hui »).
  Map<int, int> get parModule {
    final compte = <int, int>{};
    for (final c in cartes) {
      compte[c.moduleId] = (compte[c.moduleId] ?? 0) + 1;
    }
    return compte;
  }
}

/// Début du jour local de [maintenant] : minuit, en heure locale (DT-10).
DateTime debutDuJour(DateTime maintenant) {
  final local = maintenant.toLocal();
  return DateTime(local.year, local.month, local.day);
}

/// Une carte révisée aujourd'hui ne revient pas avant demain, même si FSRS la prévoit plus tôt (décision du
/// 29/11/2026) : une seule séance par jour (RG-33), et rien d'autre à réviser une fois la série faite.
bool revueAujourdhui(DateTime? derniereRevision, DateTime maintenant) =>
    derniereRevision != null && !derniereRevision.isBefore(debutDuJour(maintenant));

/// Fin du jour local de [maintenant] : minuit suivant, en heure locale (DT-10).
DateTime finDuJour(DateTime maintenant) {
  final local = maintenant.toLocal();
  return DateTime(local.year, local.month, local.day + 1);
}

/// Une carte est à revoir aujourd'hui quand sa date de révision tombe aujourd'hui ou avant, en date locale : on
/// compte au jour près, pas à l'heure (décision du 29 novembre 2026), pour que la série ne change pas dans la journée.
bool aRevoirAujourdhui(DateTime echeance, DateTime maintenant) => echeance.isBefore(finDuJour(maintenant));

/// Compose la série du jour (RG-25) : d'abord les cartes à revoir, puis des cartes nouvelles, [nouvellesParJour]
/// au plus, et [cartesParSerie] cartes au plus en tout. Les deux listes arrivent déjà dans l'ordre voulu. Une
/// séance de plus ([enPlus], US-43) remplit les 20 places de cartes nouvelles, sans le plafond de 10.
SerieDuJour composerSerie({
  required List<CarteCandidate> aRevoir,
  required List<CarteCandidate> nouvelles,
  bool enPlus = false,
}) {
  final revoir = aRevoir.take(cartesParSerie).toList();
  final place = min(enPlus ? cartesParSerie : nouvellesParJour, cartesParSerie - revoir.length);
  return SerieDuJour(aRevoir: revoir, nouvelles: nouvelles.take(place).toList());
}

/// Compose la série du jour d'un cours de langue (US-81 CA-2, CA-3) : toutes les cartes à revoir, 100 au plus, puis
/// les cartes [suivantes] (nouvelles, d'un mot déjà commencé), puis celles d'un sujet de [grammaire] (US-56), puis des
/// cartes [nouvelles], une par mot : autant qu'il reste de place jusqu'aux [cartesParJour], et au moins [motsParJour],
/// pour que l'apprentissage ne s'arrête jamais. Une séance de plus ([enPlus], US-43) complète à 20 cartes, sans
/// compter les mots. [deDocuments] : les modules de documents, dont les cartes nouvelles se comptent à part (US-97).
SerieDuJour composerSerieLangue({
  required List<CarteCandidate> aRevoir,
  required List<CarteCandidate> suivantes,
  List<CarteCandidate> grammaire = const [],
  required List<CarteCandidate> nouvelles,
  required int cartesParJour,
  required int motsParJour,
  Set<int> deDocuments = const {},
  bool enPlus = false,
}) {
  final revoir = aRevoir.take(cartesParSerieLangue).toList();
  if (enPlus) {
    final place = max(0, cartesParSerie - revoir.length);
    final prises = [...suivantes, ...grammaire, ...nouvelles].take(place).toList();
    return SerieDuJour(aRevoir: revoir, nouvelles: prises);
  }
  final mots = max(motsParJour, cartesParJour - revoir.length - suivantes.length - grammaire.length);
  final prises = [...suivantes, ...grammaire, ...nouvelles.take(mots)];
  return SerieDuJour(
    aRevoir: revoir,
    nouvelles: prises,
    deGrammaire: grammaire.length,
    deDocuments: prises.where((c) => deDocuments.contains(c.moduleId)).length,
  );
}

/// Les cartes nouvelles à tour de rôle entre leurs modules (US-47 CA-6) : une du premier module, une du deuxième, et
/// ainsi de suite, puis un nouveau tour. [nouvelles] arrive rangée par module (dans l'ordre des modules), puis par
/// carte ; chaque module garde l'ordre de ses cartes.
List<CarteCandidate> aTourDeRole(List<CarteCandidate> nouvelles) {
  final parModule = <int, List<CarteCandidate>>{};
  for (final c in nouvelles) {
    (parModule[c.moduleId] ??= []).add(c);
  }
  final files = parModule.values.toList();
  return [
    for (var tour = 0; files.any((f) => tour < f.length); tour++)
      for (final f in files)
        if (tour < f.length) f[tour],
  ];
}

/// L'ordre de passage des cartes d'une séance (US-73) : les cartes déjà notées de la [serie] devant, dans leur ordre,
/// puis les [restantes] dans un ordre tiré au [hasard], à chaque ouverture de la séance. La série enregistrée, elle,
/// garde l'ordre de sa composition (RG-25, RG-26).
List<int> ordreDePassage(List<int> serie, Iterable<int> restantes, Random hasard) {
  final aPasser = restantes.toSet();
  return [
    for (final c in serie)
      if (!aPasser.contains(c)) c,
    ...[...aPasser]..shuffle(hasard),
  ];
}
