// Les réglages de l'application (table parametres, une seule ligne). US-21 n'en lit que le plafond de cartes ;
// le régler viendra avec US-22.
import 'package:sqflite/sqflite.dart';

class DepotParametres {
  DepotParametres(this._base);

  final Database _base;

  /// Plafond de cartes par module (RG-12, 30 au départ).
  Future<int> plafondCartes() async =>
      (await _base.query('parametres', columns: ['plafond_cartes'])).single['plafond_cartes']! as int;
}
