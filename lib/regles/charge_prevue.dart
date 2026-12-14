// La série du jour réglée d'un cours de langue (US-81 CA-6) : règle pure, sans base ni écran. Les révisions seules,
// sans la vérification des cartes.
import '../configuration.dart';

/// Ce que donnent [cartesParJour] cartes par jour, avec au moins [motsParJour] mots nouveaux par jour.
class ChargePrevue {
  const ChargePrevue({required this.cartesParJour, required this.motsParJour});
  final int cartesParJour;
  final int motsParJour;

  /// Les cartes à revoir par jour d'ici deux mois, au rythme du minimum de mots nouveaux.
  int get aRevoirPrevues => motsParJour * revisionsParMotNouveau;

  /// Les cartes à revoir dépasseront les cartes par jour : la série grandira.
  bool get deborde => aRevoirPrevues > cartesParJour;

  /// « Environ 4 min par jour. », à la minute près.
  String get duree {
    final minutes = (cartesParJour * secondesParRevision / 60).round();
    return 'Environ ${minutes < 1 ? 1 : minutes} min par jour.';
  }
}
