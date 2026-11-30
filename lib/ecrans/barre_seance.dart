import 'package:material_ui/material_ui.dart';

import '../theme/couleurs_strata.dart';
import 'carte_du_jour.dart' show vertBarre;

/// La barre d'une séance, comme sur les maquettes de la séance et de l'accueil : la répartition des réponses, un bloc
/// vert pour les cartes justes, puis un bloc ambre pour les fausses, puis, pendant la séance, le reste en blanc
/// translucide. Un trait marque la moitié de la barre : on voit d'un coup d'œil si la majorité des réponses est
/// juste (demande de l'utilisateur du 30/11/2026, qui remplace le segment par carte du 29/11). Le même composant dans
/// le bandeau de la séance (US-15 CA-1), sur la carte du jour terminée (US-15 CA-9) et dans le fil des séances (US-26).
class BarreSeance extends StatelessWidget {
  const BarreSeance({
    super.key,
    required this.resultats,
    required this.total,
    this.hauteur = 8,
    this.marqueur = CouleursStrata.blanc,
  });

  /// Le résultat de chaque carte notée : juste (true) ou fausse (false).
  final List<bool> resultats;

  /// Le nombre de cartes de la séance ; celles qui ne sont pas encore notées forment le reste.
  final int total;
  final double hauteur;

  /// La couleur du trait de la moitié : blanc sur fond sombre, marine sur fond clair.
  final Color marqueur;

  static const reste = Color(0x33FFFFFF);

  /// Le trait de la moitié dépasse de la barre de 3 dp en haut et en bas.
  static const _debord = 3.0;

  @override
  Widget build(BuildContext context) {
    final justes = resultats.where((r) => r).length;
    final fausses = resultats.length - justes;
    final aVenir = (total - resultats.length).clamp(0, total);
    final blocs = [
      if (justes > 0) (const ValueKey('barre-justes'), justes, vertBarre),
      if (fausses > 0) (const ValueKey('barre-fausses'), fausses, CouleursStrata.ambre),
      if (aVenir > 0) (const ValueKey('barre-reste'), aVenir, reste),
    ];
    return ExcludeSemantics(
      child: SizedBox(
        key: const ValueKey('barre-avancement'),
        height: hauteur + 2 * _debord,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(hauteur / 2),
              child: SizedBox(
                height: hauteur,
                child: Row(
                  // Étirés en hauteur : sans enfant, un ColoredBox prendrait une hauteur nulle (essai du 29/11).
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, (cle, nombre, couleur)) in blocs.indexed) ...[
                      if (i > 0) const SizedBox(width: 2),
                      Expanded(
                        flex: nombre,
                        child: ColoredBox(key: cle, color: couleur),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              key: const ValueKey('marqueur-moitie'),
              width: 2,
              height: hauteur + 2 * _debord,
              decoration: BoxDecoration(color: marqueur, borderRadius: BorderRadius.circular(1)),
            ),
          ],
        ),
      ),
    );
  }
}
