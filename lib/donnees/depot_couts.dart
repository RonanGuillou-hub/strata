// US-78 : ce que coûte le service d'IA. Chaque réponse reçue, génération ou appel court, est notée avec le modèle qui
// a répondu et ses jetons ; le coût du mois en est tiré d'après le prix de chaque modèle. Aucun appel en plus.
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

import 'cle_acces.dart';
import 'modeles_ia.dart';
import 'service_ia.dart';

/// Le coût d'un mois (CA-1) : [dollars] des appels chiffrés ; [nonChiffres] : appels au prix ou aux jetons inconnus
/// (CA-4) ; [appels] : tous les appels du mois.
typedef CoutDuMois = ({double dollars, int nonChiffres, int appels});

/// Les appels au service d'IA et leur coût.
class DepotCouts {
  DepotCouts(this._base);
  final Database _base;

  /// Note une réponse reçue (CA-2, CA-3) ; [parLot] : reçue d'un lot, facturée à moitié prix (US-84 CA-5).
  Future<void> noter(ReponseIa reponse, {bool parLot = false}) => _base.insert('appel_ia', {
    'modele': reponse.modele,
    'jetons_entree': reponse.jetonsEntree,
    'jetons_sortie': reponse.jetonsSortie,
    'par_lot': parLot ? 1 : 0,
  });

  /// Le coût du mois de [jour], en heure du téléphone (CA-1).
  Future<CoutDuMois> duMois(DateTime jour) async {
    final mois = '${jour.year.toString().padLeft(4, '0')}-${jour.month.toString().padLeft(2, '0')}';
    final lignes = await _base.rawQuery(
      'SELECT modele, jetons_entree, jetons_sortie, par_lot FROM appel_ia '
      "WHERE strftime('%Y-%m', date_creation, 'localtime') = ?",
      [mois],
    );
    var dollars = 0.0;
    var nonChiffres = 0;
    for (final l in lignes) {
      final cout = coutAppel(l['modele']! as String, l['jetons_entree'] as int?, l['jetons_sortie'] as int?);
      if (cout == null) {
        nonChiffres++;
      } else {
        dollars += l['par_lot'] == 1 ? cout / 2 : cout;
      }
    }
    return (dollars: dollars, nonChiffres: nonChiffres, appels: lignes.length);
  }
}

/// Le service d'IA qui note chaque réponse reçue : un seul point, pour qu'aucun appel ne soit oublié (CA-3). Une
/// réponse rendue puis jugée inutilisable compte aussi : elle est facturée.
class ServiceIaCompte implements ServiceIa {
  ServiceIaCompte(this._service, this._depot);
  final ServiceIa _service;
  final DepotCouts _depot;

  @override
  Future<ReponseIa> generer({
    required String cle,
    required Fournisseur fournisseur,
    required String consigne,
    required String message,
    required Map<String, Object>? schema,
    void Function(String recu)? progression,
    Annulation? annulation,
    Uint8List? image,
    String? modele,
    String? effort,
    int? maxJetons,
  }) async {
    final reponse = await _service.generer(
      cle: cle,
      fournisseur: fournisseur,
      consigne: consigne,
      message: message,
      schema: schema,
      progression: progression,
      annulation: annulation,
      image: image,
      modele: modele,
      effort: effort,
      maxJetons: maxJetons,
    );
    try {
      await _depot.noter(reponse);
    } on DatabaseException {
      // Le coût n'est qu'une indication : il ne fait pas échouer l'appel.
    }
    return reponse;
  }
}
