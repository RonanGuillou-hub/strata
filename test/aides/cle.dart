// Doublures pour les tests de la clé d'accès (US-21) : coffre en mémoire, vérificateur aux réponses choisies.
import 'package:strata/donnees/cle_acces.dart';

/// Coffre en mémoire, à la place du coffre sécurisé d'Android.
class CoffreMemoire implements Coffre {
  final contenu = <String, String>{};

  @override
  Future<String?> lire(String nom) async => contenu[nom];

  @override
  Future<void> ecrire(String nom, String valeur) async => contenu[nom] = valeur;

  @override
  Future<void> effacer(String nom) async => contenu.remove(nom);
}

/// Vérificateur qui répond [reponse] et note chaque appel.
class VerificateurFactice implements VerificateurCle {
  VerificateurFactice([this.reponse = ReponseService.acceptee]);

  ReponseService reponse;
  final appels = <(String, Fournisseur)>[];

  @override
  Future<ReponseService> verifier(String cle, Fournisseur fournisseur) async {
    appels.add((cle, fournisseur));
    return reponse;
  }
}
