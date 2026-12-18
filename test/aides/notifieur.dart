// Doublure des notifications d'Android (US-35, US-95) : les autorisations, et les rappels programmés.
import 'dart:typed_data';

import 'package:strata/donnees/rappel.dart';

class NotifieurFactice implements Notifieur {
  var autorisation = false;
  var accorder = true;
  var demandes = 0;
  var reglagesOuverts = 0;

  /// L'autorisation « Alarmes et rappels » d'Android, pour l'heure pile (US-35 CA-8).
  var heurePileAutorisee = false;
  var accorderHeurePile = true;
  var demandesHeurePile = 0;

  /// Les rappels du matin programmés ; null : jamais programmés.
  List<RappelPrevu>? programmes;

  /// Les rappels du soir programmés (US-95).
  List<RappelPrevu>? programmesSoir;

  /// Une erreur d'Android à la programmation (essai du 2/12 : icône introuvable).
  Object? erreur;

  @override
  Future<void> initialiser(void Function() ouvrir) async {}

  @override
  Future<bool> autorise() async => autorisation;

  @override
  Future<bool> demanderAutorisation() async {
    demandes++;
    autorisation = accorder;
    return accorder;
  }

  @override
  Future<void> ouvrirReglages() async => reglagesOuverts++;

  @override
  Future<bool> heurePile() async => heurePileAutorisee;

  @override
  Future<bool> autoriserHeurePile() async {
    demandesHeurePile++;
    return heurePileAutorisee = accorderHeurePile;
  }

  @override
  Future<void> remplacer(List<(RappelPrevu, Uint8List)> rappels, {List<RappelPrevu> soirs = const []}) async {
    if (erreur case final e?) throw e;
    programmes = [for (final (r, _) in rappels) r];
    programmesSoir = soirs;
  }
}
