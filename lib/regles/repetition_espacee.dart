// Répétition espacée (T-08) : seul point d'accès au paquet fsrs 2.0.1 (DT-09). Le reste de l'application ne
// parle que de notes et de la mémoire d'une carte ; les colonnes de la table `carte` s'y lisent et s'y écrivent.
import 'package:fsrs/fsrs.dart' as fsrs;

/// Une carte juste revient au plus tôt deux jours plus tard, même notée « Hésitant », pour laquelle FSRS prévoit
/// parfois le lendemain : une carte juste ne revient pas aussi vite qu'une fausse (décision de l'utilisateur du
/// 1/12/2026, T-08 CA-6).
const plancherCarteJuste = Duration(days: 2);

/// Seuil au-delà duquel une carte est retenue durablement (RG-34).
const seuilRetenueDurable = Duration(days: 21);

/// Résultat d'une révision, comme il s'écrit dans `revision.resultat` (RG-28).
enum Note {
  aRevoir('a_revoir', fsrs.Rating.again),
  difficile('difficile', fsrs.Rating.hard),
  bien('bien', fsrs.Rating.good),
  facile('facile', fsrs.Rating.easy);

  const Note(this.code, this.versFsrs);

  /// Valeur enregistrée en base.
  final String code;

  /// Note transmise à FSRS (DT-09).
  final fsrs.Rating versFsrs;

  /// Note donnée par l'apprenant à une question ouverte : ★ à ★★★★ (T-08 CA-1, RG-28).
  static Note deEtoiles(int etoiles) {
    if (etoiles < 1 || etoiles > 4) throw ArgumentError.value(etoiles, 'etoiles', 'de 1 à 4');
    return values[etoiles - 1];
  }

  /// Note d'un QCM, jugée par l'application : juste → « bien », faux → « à revoir » (T-08 CA-2, PO-01).
  static Note deQcm({required bool juste}) => juste ? bien : aRevoir;

  static Note deCode(String code) => values.firstWhere((note) => note.code == code);
}

/// Étape d'une carte dans la répétition espacée (`carte.etat_memorisation`).
enum EtatMemorisation {
  nouvelle('nouvelle', null),
  apprentissage('apprentissage', fsrs.State.learning),
  revision('revision', fsrs.State.review),
  reapprentissage('reapprentissage', fsrs.State.relearning);

  const EtatMemorisation(this.code, this._fsrs);

  final String code;
  final fsrs.State? _fsrs;

  static EtatMemorisation deCode(String code) => values.firstWhere((etat) => etat.code == code);

  static EtatMemorisation _deFsrs(fsrs.State etat) => values.firstWhere((e) => e._fsrs == etat);
}

/// Mémoire d'une carte : ce que FSRS sait d'elle, tel que l'enregistrent les colonnes de la table `carte`.
/// Toutes les dates sont en temps universel (DT-10).
class MemoireCarte {
  const MemoireCarte({
    required this.etat,
    this.dateEcheance,
    this.dateRevision,
    this.stabilite,
    this.difficulte,
    this.etape,
  });

  /// Une carte jamais révisée.
  static const nouvelle = MemoireCarte(etat: EtatMemorisation.nouvelle);

  final EtatMemorisation etat;

  /// Prochaine révision prévue.
  final DateTime? dateEcheance;

  /// Dernière révision.
  final DateTime? dateRevision;
  final double? stabilite;
  final double? difficulte;
  final int? etape;

  /// Intervalle jusqu'à la prochaine révision : `date_echeance − date_revision` (T-08 CA-4), absent si la carte
  /// n'a jamais été révisée.
  Duration? get intervalle =>
      dateEcheance == null || dateRevision == null ? null : dateEcheance!.difference(dateRevision!);

  /// La carte est retenue durablement : prochaine révision dans 21 jours ou plus (RG-34).
  bool get retenueDurablement => intervalle != null && intervalle! >= seuilRetenueDurable;

  /// La même mémoire, l'échéance repoussée à [date] si elle tombait plus tôt (plancher d'une carte juste, T-08 CA-6).
  MemoireCarte auPlusTot(DateTime date) => dateEcheance == null || !dateEcheance!.isBefore(date)
      ? this
      : MemoireCarte(
          etat: etat,
          dateEcheance: date.toUtc(),
          dateRevision: dateRevision,
          stabilite: stabilite,
          difficulte: difficulte,
          etape: etape,
        );

  /// Lit les colonnes de mémoire d'une ligne de la table `carte`.
  factory MemoireCarte.deLigne(Map<String, Object?> ligne) {
    DateTime? date(String colonne) => ligne[colonne] == null ? null : DateTime.parse(ligne[colonne]! as String);
    return MemoireCarte(
      etat: EtatMemorisation.deCode(ligne['etat_memorisation']! as String),
      dateEcheance: date('date_echeance'),
      dateRevision: date('date_revision'),
      stabilite: (ligne['stabilite'] as num?)?.toDouble(),
      difficulte: (ligne['difficulte'] as num?)?.toDouble(),
      etape: ligne['etape'] as int?,
    );
  }

  /// Colonnes de mémoire à écrire dans la table `carte`, dates en temps universel (T-08 CA-4).
  Map<String, Object?> versLigne() => {
    'etat_memorisation': etat.code,
    'date_echeance': dateEcheance?.toUtc().toIso8601String(),
    'date_revision': dateRevision?.toUtc().toIso8601String(),
    'stabilite': stabilite,
    'difficulte': difficulte,
    'etape': etape,
  };

  fsrs.Card _versFsrs() => etat == EtatMemorisation.nouvelle
      ? fsrs.Card(cardId: 0)
      : fsrs.Card(
          cardId: 0,
          state: etat._fsrs!,
          step: etape,
          stability: stabilite,
          difficulty: difficulte,
          due: dateEcheance,
          lastReview: dateRevision,
        );

  factory MemoireCarte._deFsrs(fsrs.Card carte) => MemoireCarte(
    etat: EtatMemorisation._deFsrs(carte.state),
    dateEcheance: carte.due,
    dateRevision: carte.lastReview,
    stabilite: carte.stability,
    difficulte: carte.difficulty,
    etape: carte.step,
  );

  @override
  bool operator ==(Object other) =>
      other is MemoireCarte &&
      other.etat == etat &&
      other.dateEcheance == dateEcheance &&
      other.dateRevision == dateRevision &&
      other.stabilite == stabilite &&
      other.difficulte == difficulte &&
      other.etape == etape;

  @override
  int get hashCode => Object.hash(etat, dateEcheance, dateRevision, stabilite, difficulte, etape);

  @override
  String toString() => 'MemoireCarte(${etat.code}, échéance $dateEcheance, révision $dateRevision)';
}

/// Planificateur de la répétition espacée : FSRS-6 avec ses réglages par défaut, sans optimisation (DT-09).
class RepetitionEspacee {
  /// [flou] : léger hasard ajouté aux intervalles par FSRS, pour que des cartes apprises ensemble ne reviennent pas
  /// toutes le même jour. Il reste activé dans l'application ; les tests peuvent l'enlever.
  ///
  /// Sans étapes dans la journée (correction du 30/11/2026) : par défaut, FSRS refait voir une carte nouvelle ou
  /// ratée après quelques minutes, ce qui n'a pas de sens avec une séance par jour ; ramenées au lendemain, ces
  /// étapes faisaient revenir demain une carte juste comme une carte fausse. Désormais une carte nouvelle reçoit tout
  /// de suite un intervalle en jours (juste : dans 3 jours ; fausse : demain), et une carte ratée revient le
  /// lendemain, en réapprentissage, avant de reprendre un intervalle long.
  RepetitionEspacee({bool flou = true})
    : _planificateur = fsrs.Scheduler(
        enableFuzzing: flou,
        learningSteps: const [],
        relearningSteps: const [Duration(days: 1)],
      );

  final fsrs.Scheduler _planificateur;

  /// Nouvelle mémoire d'une carte révisée [le] avec la [note] donnée (RG-29). L'heure locale est convertie en
  /// temps universel (DT-10).
  MemoireCarte reviser(MemoireCarte memoire, Note note, {required DateTime le}) {
    final resultat = _planificateur.reviewCard(memoire._versFsrs(), note.versFsrs, reviewDateTime: le.toUtc());
    return MemoireCarte._deFsrs(resultat.card);
  }
}
