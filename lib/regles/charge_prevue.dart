// La charge prévue d'un cours de langue (US-58 CA-4, CA-5) : règle pure, sans base ni écran. Les révisions seules, sans
// la vérification des cartes.
import '../configuration.dart';

/// Ce que [motsParJour] mots nouveaux par jour demanderont d'ici deux mois.
class ChargePrevue {
  const ChargePrevue(this.motsParJour);
  final int motsParJour;

  /// Les cartes à réviser par jour.
  int get cartes => motsParJour * revisionsParMotNouveau;

  /// Plus de cartes que la série du jour n'en prend (CA-5).
  bool get deborde => cartes > cartesParSerieLangue;

  /// « environ 15 min », à 5 minutes près.
  String get duree {
    final secondes = cartes * secondesParRevision;
    return secondes < 300 ? 'moins de 5 min' : 'environ ${(secondes / 300).round() * 5} min';
  }
}
