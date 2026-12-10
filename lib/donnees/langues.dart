// Les réglages d'un cours de langue (US-49) : langue apprise, votre langue, niveau du CECRL, gamme du modèle.
// Ce n'est pas un type de cours : seuls ces réglages changent (T-16, docs/module-vivant.md section 7).

/// Une langue proposée : son code ISO 639-1 et son nom en français, avec une majuscule comme dans la maquette.
class Langue {
  const Langue(this.code, this.nom);
  final String code;
  final String nom;
}

/// Les langues qu'un cours peut apprendre (US-49 CA-1).
const languesApprises = [
  Langue('en', 'Anglais'),
  Langue('es', 'Espagnol'),
  Langue('de', 'Allemand'),
  Langue('it', 'Italien'),
];

/// Votre langue au départ (US-49 CA-2).
const langueApprenantDefaut = 'fr';

/// Les langues depuis lesquelles on apprend : le français et les autres, sauf la langue [apprise] (US-49 CA-2).
List<Langue> languesApprenant({String? apprise}) => [
  const Langue('fr', 'Français'),
  ...languesApprises.where((l) => l.code != apprise),
];

/// Le nom d'une langue d'après son code, ou le code s'il est inconnu.
String nomLangue(String code) =>
    languesApprenant().firstWhere((l) => l.code == code, orElse: () => Langue(code, code)).nom;

/// Un niveau du Cadre européen commun de référence pour les langues, dit en quelques mots (US-49 CA-3).
class Niveau {
  const Niveau(this.code, this.description);
  final String code;
  final String description;
}

const niveaux = [
  Niveau('A1', 'Comprendre et dire des phrases très simples'),
  Niveau('A2', 'Échanger sur des sujets familiers'),
  Niveau('B1', 'Se débrouiller dans la vie courante'),
  Niveau('B2', 'Discuter avec aisance d’un sujet connu'),
  Niveau('C1', 'S’exprimer avec souplesse, sans chercher ses mots'),
  Niveau('C2', 'Tout comprendre, nuances comprises'),
];

/// Le niveau au départ (US-49 CA-2).
const niveauDefaut = 'B1';

/// La gamme du modèle d'un cours (US-49 CA-4), dans l'ordre de `modelesProposes` : elle vaut pour le fournisseur
/// de la clé, quel qu'il soit, et survit à un changement de clé.
enum GammeModele {
  qualite('Meilleure qualité'),
  equilibre('Équilibré'),
  economique('Économique');

  const GammeModele(this.libelle);
  final String libelle;
}
