// Les modèles proposés pour la génération, par fournisseur (US-39) : un mot dit ce que chacun apporte.
import '../configuration.dart';
import 'cle_acces.dart';

/// Un modèle proposé : son identifiant pour le service, son nom court et le mot qui l'explique.
class ModeleIa {
  const ModeleIa(this.id, this.nom, this.role);
  final String id;
  final String nom;
  final String role;
}

/// Du plus cher au plus économique, pour chaque fournisseur.
const modelesProposes = <Fournisseur, List<ModeleIa>>{
  Fournisseur.claude: [
    ModeleIa('claude-opus-5-5', 'Opus 5.5', 'Meilleure qualité'),
    ModeleIa('claude-sonnet-5-5', 'Sonnet 5.5', 'Équilibré'),
    ModeleIa('claude-haiku-5-5', 'Haiku 5.5', 'Économique'),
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
