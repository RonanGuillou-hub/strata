// Les modèles proposés pour la génération, par fournisseur (US-39) : un mot dit ce que chacun apporte.
import '../configuration.dart';
import 'cle_acces.dart';

/// Un modèle proposé : son identifiant pour le service, son nom court et le mot qui l'explique.
class ModeleIa {
  const ModeleIa(this.id, this.nom, this.role, {this.prixEntree, this.prixSortie});
  final String id;
  final String nom;
  final String role;

  /// Prix en dollars par million de jetons lus et écrits (US-78) ; null : pas connu de Strata, le coût n'est pas
  /// inventé. À revoir quand un fournisseur change ses prix.
  final double? prixEntree;
  final double? prixSortie;
}

/// Du plus cher au plus économique, pour chaque fournisseur.
const modelesProposes = <Fournisseur, List<ModeleIa>>{
  Fournisseur.claude: [
    ModeleIa('claude-opus-5-5', 'Opus 5.5', 'Meilleure qualité', prixEntree: 4, prixSortie: 20),
    ModeleIa('claude-sonnet-5-5', 'Sonnet 5.5', 'Équilibré', prixEntree: 2, prixSortie: 10),
    ModeleIa('claude-haiku-5-5', 'Haiku 5.5', 'Économique', prixEntree: 0.10, prixSortie: 0.50),
  ],
  Fournisseur.mistral: [
    ModeleIa('mistral-large-latest', 'Large', 'Meilleure qualité'),
    ModeleIa('mistral-medium-latest', 'Medium', 'Équilibré'),
    ModeleIa('mistral-small-latest', 'Small', 'Économique'),
  ],
};

/// Le modèle fixé à la construction de l'application (US-39 CA-4).
String modeleParDefaut(Fournisseur fournisseur) => fournisseur == Fournisseur.claude ? modeleClaude : modeleMistral;

/// Le nom court d'un modèle, ou son identifiant s'il n'est pas dans la liste (réglé à la construction).
String nomModele(String id) =>
    [for (final liste in modelesProposes.values) ...liste]
        .firstWhere((m) => m.id == id, orElse: () => ModeleIa(id, id, ''))
        .nom;

/// Le service relance-t-il lui-même une demande refusée sur un autre modèle ? Pas pour Haiku 5.5.
bool avecRepliDuService(String id) => !id.startsWith('claude-haiku');

/// Le coût en dollars d'un appel au modèle [id] (US-78 CA-2) ; null si son prix ou ses jetons ne sont pas connus.
double? coutAppel(String id, int? jetonsEntree, int? jetonsSortie) {
  final m = [for (final liste in modelesProposes.values) ...liste].where((m) => m.id == id).firstOrNull;
  final (pe, ps) = (m?.prixEntree, m?.prixSortie);
  if (pe == null || ps == null || jetonsEntree == null || jetonsSortie == null) return null;
  return (jetonsEntree * pe + jetonsSortie * ps) / 1e6;
}
