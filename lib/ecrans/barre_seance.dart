import 'package:material_ui/material_ui.dart';

import '../theme/couleurs_strata.dart';
import 'carte_du_jour.dart' show vertBarre;

/// La barre d'une séance : un segment par carte, dans l'ordre de la série (demande de l'utilisateur, 29/11/2026) :
/// vert pour une carte juste, ambre pour une fausse, blanc plus marqué pour la carte en cours, blanc translucide
/// pour celles à venir. Le même composant dans le bandeau de la séance, sur la carte du jour en fin de séance
/// (US-15 CA-1 et CA-9) et, plus tard, dans le fil des séances (US-26).
class BarreSeance extends StatelessWidget {
  const BarreSeance({super.key, required this.resultats, required this.total, this.enCours, this.hauteur = 8});

  /// Le résultat de chaque carte notée, dans l'ordre : juste (true) ou fausse (false).
  final List<bool> resultats;
  final int total;

  /// La position de la carte affichée, s'il y en a une.
  final int? enCours;
  final double hauteur;

  static const aVenir = Color(0x33FFFFFF);
  static const carteEnCours = Color(0xB3FFFFFF);

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(hauteur / 2),
      child: SizedBox(
        key: const ValueKey('barre-avancement'),
        height: hauteur,
        child: Row(
          // Étirés en hauteur : sans enfant, un ColoredBox prendrait une hauteur nulle (essai du 29/11).
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < total; i++) ...[
              if (i > 0) const SizedBox(width: 2),
              Expanded(
                child: ColoredBox(
                  key: ValueKey('segment-$i'),
                  color: i < resultats.length
                      ? (resultats[i] ? vertBarre : CouleursStrata.ambre)
                      : i == enCours
                      ? carteEnCours
                      : aVenir,
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
