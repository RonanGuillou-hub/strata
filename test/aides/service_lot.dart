// Doublure du service par lot (US-84) : le test décide de l'état de chaque lot.
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/service_ia.dart';
import 'package:strata/donnees/service_lot.dart';
import 'package:strata/regles/generation_differee.dart';

class ServiceLotFactice implements ServiceLot {
  final envois = <({Fournisseur fournisseur, String modele, List<DemandeLot> demandes})>[];
  final annulations = <String>[];

  /// L'état rendu pour chaque lot ; en cours par défaut.
  final etats = <String, EtatLot>{};

  /// Une erreur à lever au prochain appel.
  ErreurServiceIa? erreur;

  /// Le lot [lotId] fini, avec ces réponses et ces échecs, par identifiant de demande (US-87).
  void recevoir(String lotId, Map<String, ReponseIa> reponses, {Map<String, String> echecs = const {}}) =>
      etats[lotId] = LotRecu(reponses, echecs: echecs);

  /// Le lot [lotId] fini, la même [reponse] pour chacune de ses demandes (un module à ressources, US-84).
  void repondre(String lotId, ReponseIa reponse) =>
      recevoir(lotId, {for (final d in envois[int.parse(lotId.split('-').last) - 1].demandes) d.id: reponse});

  @override
  Future<String> envoyer({
    required String cle,
    required Fournisseur fournisseur,
    required String modele,
    required List<DemandeLot> demandes,
  }) async {
    if (erreur case final e?) throw e;
    envois.add((fournisseur: fournisseur, modele: modele, demandes: demandes));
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
