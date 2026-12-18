// S'entraîner à lire à voix haute (US-96) : un micro discret à côté de chaque haut-parleur de la séance, et, sous la
// carte, les étoiles de la lecture et les mots non compris. Reprend les briques d'US-65 ; ne compte pas dans la
// révision.
import 'package:material_ui/material_ui.dart';

import '../donnees/ecoute.dart';
import '../regles/lecture.dart';
import '../theme/couleurs_strata.dart';
import 'lecture.dart' show EtoilesLecture, motsMarques;

/// Les lectures d'entraînement de la carte affichée : seule la dernière compte, effacée à la carte suivante.
class EntrainementLecture extends ChangeNotifier {
  EntrainementLecture({required this.langue, this.ecoute = const Ecoute()});
  final String langue;
  final Ecoute ecoute;

  /// La phrase écoutée en ce moment ; null : le micro est fermé.
  String? enEcoute;

  /// La dernière lecture, et la phrase lue ; null avant la première, ou à la carte suivante.
  LectureComprise? resultat;
  String? phraseLue;
  var _ferme = false;

  /// Le téléphone sait-il écouter cette langue ? Sinon, pas de micro (CA-4).
  bool get possible => !ecouteImpossible && !languesSansEcoute.contains(langue);

  void _changer(void Function() f) {
    if (_ferme) return;
    f();
    notifyListeners();
  }

  /// Écoute une lecture de [phrase] ; un silence ne donne rien (CA-4). L'enregistrement s'efface aussitôt (CA-3).
  Future<void> lire(String phrase) async {
    if (enEcoute != null) return;
    _changer(() => enEcoute = phrase);
    final r = await ecoute.ecouter(langue, debut: () {}, partiel: (_) {});
    await ecoute.effacer();
    _changer(() {
      enEcoute = null;
      if (r.echec == null) {
        resultat = comparerLecture(phrase, r.texte, langue: langue);
        phraseLue = phrase;
      }
    });
  }

  Future<void> finir() => ecoute.finir();

  /// La carte suivante : la lecture s'efface (CA-2).
  void vider() {
    if (enEcoute != null) ecoute.annuler();
    if (resultat == null && enEcoute == null) return;
    _changer(() => (resultat = null, phraseLue = null, enEcoute = null));
  }

  @override
  void dispose() {
    _ferme = true;
    if (enEcoute != null) ecoute.annuler();
    super.dispose();
  }
}

/// Donne l'entraînement de la carte aux micros et au résultat ; absent hors d'un cours de langue ou en séance revue.
class PorteeEntrainement extends InheritedNotifier<EntrainementLecture> {
  const PorteeEntrainement({super.key, required EntrainementLecture entrainement, required super.child})
    : super(notifier: entrainement);

  static EntrainementLecture? de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PorteeEntrainement>()?.notifier;
}

/// Le micro, à droite d'un haut-parleur (CA-1) : « Lire à voix haute », puis « Arrêter » pendant l'écoute (CA-2).
class MicroEntrainement extends StatelessWidget {
  const MicroEntrainement({super.key, required this.texte});
  final String texte;

  @override
  Widget build(BuildContext context) {
    final e = PorteeEntrainement.de(context);
    if (e == null || !e.possible) return const SizedBox.shrink();
    final ecoute = e.enEcoute == texte;
    return IconButton(
      tooltip: ecoute ? 'Arrêter' : 'Lire à voix haute',
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: ecoute ? e.finir : (e.enEcoute == null ? () => e.lire(texte) : null),
      icon: Icon(
        ecoute ? Icons.stop_circle_outlined : Icons.mic_none,
        color: ecoute ? CouleursStrata.ambre : CouleursStrata.marine,
      ),
    );
  }
}

/// Juste sous la ligne de [texte] : les étoiles de sa dernière lecture et, s'il manque des mots, la phrase aux mots non
/// compris marqués, en petit (CA-2) ; rien si c'est une autre phrase de la carte qui a été lue (essai du 18/12 : en
/// bas de la carte, on ne savait pas laquelle).
class ResultatEntrainement extends StatelessWidget {
  const ResultatEntrainement({super.key, required this.texte});
  final String? texte;

  @override
  Widget build(BuildContext context) {
    final e = PorteeEntrainement.de(context);
    final r = e?.resultat;
    if (r == null || texte == null || e!.phraseLue != texte) return const SizedBox.shrink();
    final manque = r.attendue.any((m) => m.differe);
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.mic_none, size: 16, color: CouleursStrata.texteSecondaire),
              const SizedBox(width: 6),
              // Moins de cinq mots : une étoile par mot compris (essai du 18/12 : « to borrow » plafonnait à 2 sur 5).
              if (r.total > 0 && r.total < 5) EtoilesLecture(r.compris, sur: r.total) else EtoilesLecture(r.etoiles),
            ],
          ),
          if (manque)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text.rich(
                motsMarques(r.attendue),
                key: const ValueKey('phrase-entrainement'),
                style: TextStyle(fontSize: 14, height: 1.4, color: CouleursStrata.texteSecondaire),
              ),
            ),
        ],
      ),
    );
  }
}
