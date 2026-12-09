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
              if (i > 0) const Divider(height: 1, color: CouleursStrata.filet),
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
