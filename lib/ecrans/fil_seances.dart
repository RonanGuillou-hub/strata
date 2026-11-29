// Le fil des séances de l'onglet Révisions (US-26, maquette de l'accueil, cas A3) : les séances passées, cartes sur
// toute la largeur reliées par un axe central coché, jusqu'à la carte du jour.
import 'package:material_ui/material_ui.dart';

import '../donnees/depot_seances.dart' show SeanceDuFil;
import '../theme/couleurs_strata.dart';
import 'barre_seance.dart';
import 'carte_du_jour.dart' show dateCourte, dateLongue;

/// Une séance passée : sa date, son cours, son score (cartes justes sur révisées) et la barre de la séance, un
/// segment par carte dans l'ordre, la même que sur la carte du jour (US-26 CA-3, composants identiques). Le lecteur
/// d'écran la dit en une phrase (CA-6).
class CarteSeancePassee extends StatelessWidget {
  const CarteSeancePassee({super.key, required this.seance});
  final SeanceDuFil seance;

  @override
  Widget build(BuildContext context) {
    final s = seance;
    return Semantics(
      container: true,
      label: '${dateLongue(s.jour)}, ${s.cours}, ${s.justes} ${s.justes > 1 ? 'justes' : 'juste'} sur ${s.revisees}',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(
            color: CouleursStrata.blanc,
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 3, offset: Offset(0, 1))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dateCourte(s.jour).toUpperCase(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: .7,
                            color: CouleursStrata.texteSecondaire,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          s.cours,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: CouleursStrata.texte,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text.rich(
                    key: const ValueKey('score'),
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${s.justes}',
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontSize: 26,
                            height: 28 / 26,
                            color: CouleursStrata.marine,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        TextSpan(
                          text: '/${s.revisees}',
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontSize: 16, color: CouleursStrata.texteSecondaire),
                        ),
                        const TextSpan(
                          text: '  justes',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: CouleursStrata.texteSecondaire,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              BarreSeance(resultats: s.resultats, total: s.revisees, hauteur: 6),
            ],
          ),
        ),
      ),
    );
  }
}

/// Le lien entre deux éléments du fil : l'axe central, coché entre deux séances passées ; sans coche vers la carte
/// du jour (CA-1). Décoratif.
class LienDuFil extends StatelessWidget {
  const LienDuFil({super.key, this.coche = true});
  final bool coche;

  static const rail = Color(0xFFC5CBDA);

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 26,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          const Positioned(top: 0, bottom: 0, width: 2, child: ColoredBox(color: rail)),
          if (coche)
            Positioned(
              top: 4,
              child: Container(
                key: const ValueKey('coche'),
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: CouleursStrata.vertFonce,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: CouleursStrata.grisClair,
                    width: 3,
                    strokeAlign: BorderSide.strokeAlignOutside,
                  ),
                ),
                child: const Icon(Icons.check, size: 13, color: CouleursStrata.blanc),
              ),
            ),
        ],
      ),
    ),
  );
}
