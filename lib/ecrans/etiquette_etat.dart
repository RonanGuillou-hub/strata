import 'package:material_ui/material_ui.dart';

import '../donnees/depot_modules.dart';
import '../theme/couleurs_strata.dart';

/// Étiquette d'état d'un module (design system version 13, maquette de l'écran Module validée le 25/11/2026) :
/// coins presque carrés et fond pâle, pour ne jamais ressembler à un bouton ; texte et icône marine. La préparation
/// porte une pastille de la couleur de la bande de la liste des modules, la progression l'icône de la liste.
class EtiquetteEtat extends StatelessWidget {
  const EtiquetteEtat._({required this.libelle, required this.fond, this.pastille, this.icone});

  factory EtiquetteEtat.preparation(EtatPreparation etat) => switch (etat) {
    EtatPreparation.enPreparation => const EtiquetteEtat._(
      libelle: 'En préparation',
      fond: CouleursStrata.etatGris,
      pastille: CouleursStrata.filet,
    ),
    EtatPreparation.genere => const EtiquetteEtat._(
      libelle: 'Généré',
      fond: CouleursStrata.etatAmbre,
      pastille: CouleursStrata.ambre,
    ),
    EtatPreparation.valide => const EtiquetteEtat._(
      libelle: 'Validé',
      fond: CouleursStrata.etatVert,
      pastille: CouleursStrata.vertVif,
    ),
  };

  factory EtiquetteEtat.progression(EtatProgression etat) => switch (etat) {
    EtatProgression.bloque => const EtiquetteEtat._(
      libelle: 'Bloqué',
      fond: CouleursStrata.etatGris,
      icone: Icons.lock_outline,
    ),
    EtatProgression.debloque => const EtiquetteEtat._(
      libelle: 'Débloqué',
      fond: CouleursStrata.etatBleu,
      // Cadenas ouvert, en écho au cadenas de « Bloqué » (les flèches circulaires faisaient penser à « actualiser »).
      icone: Icons.lock_open,
    ),
    EtatProgression.maitrise => const EtiquetteEtat._(
      libelle: 'Maîtrisé',
      fond: CouleursStrata.etatVert,
      icone: Icons.emoji_events_outlined,
    ),
    EtatProgression.aConsolider => const EtiquetteEtat._(
      libelle: 'À consolider',
      fond: CouleursStrata.etatOrange,
      icone: Icons.emoji_events_outlined,
    ),
  };

  final String libelle;
  final Color fond;
  final Color? pastille;
  final IconData? icone;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(4)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (pastille != null)
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: pastille,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.black26),
            ),
          ),
        if (icone != null) Icon(icone, size: 17, color: CouleursStrata.marine),
        const SizedBox(width: 7),
        Text(
          libelle,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: CouleursStrata.marine),
        ),
      ],
    ),
  );
}
