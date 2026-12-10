// Composants communs aux fiches (module, US-03 ; cours, US-25) : même forme partout (règle des composants identiques).
import 'package:material_ui/material_ui.dart';

import '../theme/couleurs_strata.dart';

/// Titre de section en capitales espacées, couleur du texte (le gris n'atteint que 3,95:1 à cette taille).
class TitreSection extends StatelessWidget {
  const TitreSection(this.titre, {super.key});
  final String titre;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 2, bottom: 8),
    child: Text(
      titre.toUpperCase(),
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: CouleursStrata.texte),
    ),
  );
}

/// Cadre clair, filet gris, coins arrondis (comme les cadres des Paramètres).
class CadreFiche extends StatelessWidget {
  const CadreFiche({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: CouleursStrata.blanc,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: const BorderSide(color: CouleursStrata.filet),
    ),
    child: child,
  );
}

/// Un bloc de champs à remplir : blanc sur le fond gris clair des formulaires, comme les autres blocs (demande de
/// l'utilisateur, 10/12/2026).
class BlocChamps extends StatelessWidget {
  const BlocChamps({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => CadreFiche(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ),
  );
}

/// Un cadre de lignes « libellé : valeur », séparées par un filet (blocs « Informations » et « Fiabilité »).
class CadreInfos extends StatelessWidget {
  const CadreInfos({super.key, required this.lignes});
  final List<(String, Widget)> lignes;

  @override
  Widget build(BuildContext context) {
    return CadreFiche(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            for (final (i, (cle, valeur)) in lignes.indexed) ...[
              if (i > 0) const Divider(height: 1, color: CouleursStrata.filetLeger),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(cle, style: const TextStyle(fontSize: 15, color: CouleursStrata.texte)),
                    ),
                    valeur,
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Widget valeurInfo(String texte) => Text(
  texte,
  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
);

/// Barre fixée en bas avec une seule action, pleine largeur (design system : barre d'action fixée en bas).
class BarreUneAction extends StatelessWidget {
  const BarreUneAction({super.key, required this.bouton});
  final Widget bouton;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    key: const ValueKey('barre-actions'),
    decoration: const BoxDecoration(
      color: CouleursStrata.blanc,
      border: Border(top: BorderSide(color: CouleursStrata.filet)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: bouton),
    ),
  );
}

/// Barre du bas d'une fiche dont un champ a changé (US-03 CA-14, US-25 CA-3) : « Annuler » à contour, « Enregistrer »
/// plein, grisés pendant l'enregistrement.
class BarreAnnulerEnregistrer extends StatelessWidget {
  const BarreAnnulerEnregistrer({super.key, required this.annuler, required this.enregistrer, this.occupe = false});
  final VoidCallback annuler;

  /// Null : « Enregistrer » grisé (nom d'un nouveau cours encore vide, US-38 CA-1).
  final VoidCallback? enregistrer;
  final bool occupe;

  @override
  Widget build(BuildContext context) => BarreUneAction(
    bouton: Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: occupe ? null : annuler,
            icon: const Icon(Icons.close),
            label: const Text('Annuler'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: occupe ? null : enregistrer,
            icon: const Icon(Icons.check),
            label: const Text('Enregistrer'),
          ),
        ),
      ],
    ),
  );
}

/// Quitter une fiche avec un changement non enregistré (US-03 CA-17, US-25 CA-3) : true pour abandonner. [titre] :
/// « Abandonner la carte ? » pour une carte commencée (US-46 CA-6).
Future<bool> demanderAbandon(
  BuildContext context,
  String explication, {
  String titre = 'Abandonner les modifications ?',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (contexte) => AlertDialog(
        title: Text(titre),
        content: Text(explication),
        actions: [
          OutlinedButton.icon(
            onPressed: () => Navigator.of(contexte).pop(false),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Continuer'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(contexte).pop(true),
            icon: const Icon(Icons.delete_sweep_outlined),
            label: const Text('Abandonner'),
          ),
        ],
      ),
    ) ??
    false;

/// Une ligne de réglage à choisir (règle des champs, US-49 CA-1) : le libellé, la valeur en gras et ▾ ; un appui
/// ouvre le volet de choix. Sans [appui], la valeur seule, sans ▾ (un réglage fixé, CA-2), et l'[aide] dessous.
/// Lue « libellé, valeur » (CA-8).
class LigneReglage extends StatelessWidget {
  const LigneReglage({super.key, required this.libelle, required this.valeur, required this.appui, this.aide});
  final String libelle;
  final String valeur;
  final VoidCallback? appui;
  final String? aide;

  @override
  Widget build(BuildContext context) => Semantics(
    key: ValueKey('reglage-$libelle'),
    button: appui != null,
    label: [libelle, valeur, ?aide].join(', '),
    excludeSemantics: true,
    child: InkWell(
      onTap: appui,
      // La touche « suivant » du clavier passe d'un champ à taper au suivant, sans s'arrêter ici (US-38 CA-1).
      canRequestFocus: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: EdgeInsets.only(left: 16, right: appui == null ? 16 : 8, top: 6, bottom: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(libelle, style: const TextStyle(fontSize: 15, color: CouleursStrata.texte)),
                  ),
                  const SizedBox(width: 8),
                  // La valeur collée à ▾, à droite (remarque de l'utilisateur, 9/12) : un Flexible la laissait au
                  // milieu de la moitié droite ; une largeur bornée, coupée par des points de suspension.
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 190),
                    child: Text(
                      valeur,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
                    ),
                  ),
                  if (appui != null) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.expand_more, color: CouleursStrata.marine),
                  ],
                ],
              ),
              if (aide case final a?)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(a, style: const TextStyle(fontSize: 13, color: CouleursStrata.texteSecondaire)),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Une ligne de réglage d'un nombre (règle des champs) : le libellé à gauche, « − N + » à droite, enregistré à chaque
/// appui par [auChangement] ; un bouton est grisé à la borne. Le lecteur d'écran lit le libellé et la valeur, puis
/// les boutons (US-61 CA-7).
class LigneNombre extends StatelessWidget {
  const LigneNombre({
    super.key,
    required this.libelle,
    required this.valeur,
    required this.min,
    required this.max,
    required this.auChangement,
    this.pas = 1,
    this.aide,
  });
  final String libelle;
  final int valeur;
  final int min;
  final int max;
  final int pas;
  final ValueChanged<int> auChangement;
  final String? aide;

  String _quantite(String sens) => pas == 1 ? 'Un de $sens' : '$pas de $sens';

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    key: ValueKey('nombre-$libelle'),
    constraints: const BoxConstraints(minHeight: 52),
    child: Padding(
      padding: const EdgeInsets.only(left: 16, right: 4, top: 2, bottom: 2),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              label: [libelle, '$valeur', ?aide].join(', '),
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(libelle, style: const TextStyle(fontSize: 15, color: CouleursStrata.texte)),
                  if (aide case final a?)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(a, style: const TextStyle(fontSize: 13, color: CouleursStrata.texteSecondaire)),
                    ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: _quantite('moins'),
            onPressed: valeur - pas >= min ? () => auChangement(valeur - pas) : null,
            icon: const Icon(Icons.remove),
            color: CouleursStrata.marine,
          ),
          ExcludeSemantics(
            child: SizedBox(
              width: 36,
              child: Text(
                '$valeur',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
              ),
            ),
          ),
          IconButton(
            tooltip: _quantite('plus'),
            onPressed: valeur + pas <= max ? () => auChangement(valeur + pas) : null,
            icon: const Icon(Icons.add),
            color: CouleursStrata.marine,
          ),
        ],
      ),
    ),
  );
}

/// Un cadre de lignes de réglage, séparées par un filet.
class CadreReglages extends StatelessWidget {
  const CadreReglages({super.key, required this.lignes});
  final List<Widget> lignes;

  @override
  Widget build(BuildContext context) => CadreFiche(
    child: Column(
      children: [
        for (final (i, l) in lignes.indexed) ...[
          if (i > 0) const Divider(height: 1, indent: 16, color: CouleursStrata.filetLeger),
          l,
        ],
      ],
    ),
  );
}
