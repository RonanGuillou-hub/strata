// Les changements d'état des modules : leur icône, la même que sur les étiquettes d'état, et leur ligne sur la carte
// du jour terminée (US-16 CA-2, maquette des changements d'état, validée le 30/11/2026, cas JA1 et JA2).
import 'package:material_ui/material_ui.dart';

import '../donnees/depot_modules.dart' show EtatProgression;
import '../donnees/depot_seances.dart' show ChangementEtat;
import '../theme/couleurs_strata.dart';

/// L'icône d'un état, celle de son étiquette : cadenas ouvert pour débloqué, coupe pour maîtrisé et à consolider.
IconData iconeEtat(EtatProgression etat) => switch (etat) {
  EtatProgression.bloque => Icons.lock_outline,
  EtatProgression.debloque => Icons.lock_open,
  EtatProgression.maitrise || EtatProgression.aConsolider => Icons.emoji_events,
};

/// Une ligne de changement sur la carte du jour terminée : un rond avec l'icône de l'état, le nom du module en gras
/// et l'état en mots. Pour « à consolider », le rond est ambre plein et l'icône marine : c'est à faire.
class LigneChangement extends StatelessWidget {
  const LigneChangement({super.key, required this.changement});
  final ChangementEtat changement;

  @override
  Widget build(BuildContext context) {
    final aFaire = changement.etat == EtatProgression.aConsolider;
    final etat = changement.phrase.substring(changement.module.length);
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: aFaire ? CouleursStrata.ambre : const Color(0x2EFFFFFF),
            shape: BoxShape.circle,
          ),
          child: Icon(
            iconeEtat(changement.etat),
            size: 18,
            color: aFaire ? CouleursStrata.surAmbre : CouleursStrata.blanc,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: changement.module,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: etat),
              ],
            ),
            style: const TextStyle(fontSize: 15, height: 20 / 15, color: CouleursStrata.blanc),
          ),
        ),
      ],
    );
  }
}
