// Les réglages de l'application (table parametres, une seule ligne) : le plafond de cartes par module (US-22) et
// le bandeau de l'onglet Révisions, réduit ou déplié (US-18).
import 'package:sqflite/sqflite.dart';

import '../configuration.dart';
import 'schema.dart' show maintenant;

/// Refus : le plafond doit rester entre 5 et 100 (RG-44).
class PlafondHorsBornes implements Exception {
  const PlafondHorsBornes();
  @override
  String toString() => 'Choisissez un nombre de $plafondCartesMin à $plafondCartesMax.';
}

class DepotParametres {
  DepotParametres(this._base);

  final Database _base;

  /// Plafond de cartes par module (RG-12, 30 au départ).
  Future<int> plafondCartes() async =>
      (await _base.query('parametres', columns: ['plafond_cartes'])).single['plafond_cartes']! as int;

  /// Règle le plafond ; seules les valeurs de 5 à 100 sont acceptées (RG-44). Les modules déjà générés gardent
  /// leurs cartes (RG-45) : le plafond ne sert qu'aux générations suivantes (US-05).
  Future<void> reglerPlafond(int valeur) async {
    if (valeur < plafondCartesMin || valeur > plafondCartesMax) throw const PlafondHorsBornes();
    await _base.rawUpdate(
      'UPDATE parametres SET plafond_cartes = ?, date_modification = $maintenant WHERE parametres_id = 1',
      [valeur],
    );
  }

  /// Le bandeau de l'onglet Révisions est-il réduit, au choix de l'apprenant (US-18 CA-6) ?
  Future<bool> bandeauReduit() async =>
      (await _base.query('parametres', columns: ['bandeau_reduit'])).single['bandeau_reduit'] == 1;

  /// Garde le choix de l'apprenant pour les ouvertures suivantes (US-18 CA-6).
  Future<void> reglerBandeau({required bool reduit}) => _base.rawUpdate(
    'UPDATE parametres SET bandeau_reduit = ?, date_modification = $maintenant WHERE parametres_id = 1',
    [reduit ? 1 : 0],
  );
}
