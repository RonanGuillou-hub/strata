// Le fil des séances de l'onglet Révisions (US-26, maquette de l'accueil, cas A3) : les séances passées, cartes sur
// toute la largeur reliées par un axe central coché, jusqu'à la carte du jour.
import 'package:material_ui/material_ui.dart';

import '../donnees/depot_seances.dart' show SeanceDuFil;
import '../theme/couleurs_strata.dart';
import 'barre_seance.dart';
import 'carte_du_jour.dart' show dateCourte, dateLongue;

/// Les séances passées sont transparentes, en retrait de la carte du jour (demandes de l'utilisateur du 30/11/2026).
/// À 75 %, le gris habituel tomberait sous le contraste de 4,5 exigé (ENF-05) : ces cartes prennent un gris plus
/// foncé, qui garde 4,65 une fois la transparence appliquée sur le fond de l'onglet.
const opaciteEnRetrait = .75;
const _grisSeancePassee = Color(0xFF484848);

/// Une séance passée : sa date, son cours, son score (cartes justes sur révisées) et la barre de la séance (la
/// répartition des réponses), la même que sur la carte du jour (US-26 CA-3, composants identiques). Le lecteur
/// d'écran la dit en une phrase (CA-6). À droite du score, l'œil ouvre la séance revue ; un appui
/// sur la carte fait de même (US-31 CA-1, maquette « Revoir une séance », version 2).
class CarteSeancePassee extends StatelessWidget {
  const CarteSeancePassee({super.key, required this.seance, this.revoir});
  final SeanceDuFil seance;
  final VoidCallback? revoir;

  @override
  Widget build(BuildContext context) {
    final s = seance;
    final entete = ExcludeSemantics(
      child: Row(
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
                    color: _grisSeancePassee,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  s.cours,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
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
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 16, color: _grisSeancePassee),
                ),
                const TextSpan(
                  text: '  justes',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _grisSeancePassee),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Semantics(
      container: true,
      label: '${dateLongue(s.jour)}, ${s.cours}, ${s.justes} ${s.justes > 1 ? 'justes' : 'juste'} sur ${s.revisees}',
      child: Opacity(
        key: const ValueKey('seance-en-retrait'),
        opacity: opaciteEnRetrait,
        child: Material(
          color: CouleursStrata.blanc,
          borderRadius: BorderRadius.circular(14),
          elevation: 1,
          shadowColor: const Color(0x66000000),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: revoir,
            excludeFromSemantics: true,
            child: Padding(
              padding: EdgeInsets.fromLTRB(14, 10, revoir == null ? 14 : 4, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: entete),
                      // L'œil (US-31 CA-1) : icône seule, sans cercle (essai du 2/12 : trop chargé), 48 dp d'appui.
                      if (revoir != null) ...[
                        const SizedBox(width: 6),
                        IconButton(
                          key: const ValueKey('revoir-seance'),
                          tooltip: 'Revoir la séance du ${dateLongue(s.jour)}',
                          onPressed: revoir,
                          color: CouleursStrata.marine,
                          icon: const Icon(Icons.visibility_outlined, size: 24),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: EdgeInsets.only(right: revoir == null ? 0 : 10),
                    child: ExcludeSemantics(
                      child: BarreSeance(
                        resultats: s.resultats,
                        total: s.revisees,
                        hauteur: 6,
                        marqueur: CouleursStrata.marine,
                      ),
                    ),
                  ),
                ],
              ),
            ),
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
