// Doublure du service d'IA (US-05) : le test décide de ce qu'il reçoit, quand, et de la réponse.
import 'dart:async';
import 'dart:typed_data';

import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/service_ia.dart';

class ServiceIaFactice implements ServiceIa {
  final appels = <({Fournisseur fournisseur, String cle, String consigne, String message})>[];

  /// Le modèle demandé à chaque appel (US-39) ; null : celui fixé à la construction.
  final modeles = <String?>[];

  /// L'effort et le plafond de jetons demandés à chaque appel (US-48) ; null : ceux d'une génération.
  final efforts = <String?>[];
  final maxJetons = <int?>[];

  /// La photo envoyée à chaque appel (US-82) ; null : le message seul.
  final images = <Uint8List?>[];
  Completer<ReponseIa>? _reponse;
  void Function(String)? _progression;

  /// Vrai tant qu'un appel attend sa réponse.
  bool get enAttente => _reponse != null && !_reponse!.isCompleted;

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
  }) {
    modeles.add(modele);
    images.add(image);
    efforts.add(effort);
    this.maxJetons.add(maxJetons);
    appels.add((fournisseur: fournisseur, cle: cle, consigne: consigne, message: message));
    _progression = progression;
    final reponse = _reponse = Completer<ReponseIa>();
    annulation?.ecouter(() {
      if (!reponse.isCompleted) reponse.completeError(const GenerationArretee());
    });
    return reponse.future;
  }

  /// Le service a envoyé [recu] jusque-là.
  void recevoir(String recu) => _progression?.call(recu);

  void repondre(String texte, {String modele = 'claude-opus-5-5', int? jetonsEntree, int? jetonsSortie}) => _reponse!
      .complete(ReponseIa(texte: texte, modele: modele, jetonsEntree: jetonsEntree, jetonsSortie: jetonsSortie));

  void echouer(Object erreur) => _reponse!.completeError(erreur);
}
