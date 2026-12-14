// Doublure du service par lot (US-84) : le test décide de l'état de chaque lot.
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/service_ia.dart';
import 'package:strata/donnees/service_lot.dart';
import 'package:strata/regles/generation_differee.dart';

class ServiceLotFactice implements ServiceLot {
  final envois = <({Fournisseur fournisseur, String consigne, String message, String modele})>[];
  final annulations = <String>[];

  /// L'état rendu pour chaque lot ; en cours par défaut.
  final etats = <String, EtatLot>{};

  /// Une erreur à lever au prochain appel.
  ErreurServiceIa? erreur;

  @override
  Future<String> envoyer({
    required String cle,
    required Fournisseur fournisseur,
    required String consigne,
    required String message,
    required Map<String, Object> schema,
    required String modele,
  }) async {
    if (erreur case final e?) throw e;
    envois.add((fournisseur: fournisseur, consigne: consigne, message: message, modele: modele));
    return 'lot-${envois.length}';
  }

  @override
  Future<EtatLot> etat({required String cle, required Fournisseur fournisseur, required String lotId}) async {
    if (erreur case final e?) throw e;
    return etats[lotId] ?? const LotEnCours();
  }

  @override
  Future<void> annuler({required String cle, required Fournisseur fournisseur, required String lotId}) async {
    if (erreur case final e?) throw e;
    annulations.add(lotId);
  }
}

/// La tâche de fond d’Android, vue par le test : suivie ou non, et les notifications envoyées.
class TacheDeFondFactice implements TacheDeFond {
  var actif = false;
  final annonces = <String>[];

  @override
  Future<void> suivre() async => actif = true;

  @override
  Future<void> arreter() async => actif = false;

  @override
  Future<void> annoncer(String nomModule) async => annonces.add(nomModule);
}
