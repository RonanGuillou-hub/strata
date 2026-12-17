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
    this.couleurFausses = CouleursStrata.ambre,
    this.moitie = true,
  });

  /// Le résultat de chaque carte notée : juste (true) ou fausse (false).
  final List<bool> resultats;

  /// Le nombre de cartes de la séance ; celles qui ne sont pas encore notées forment le reste.
  final int total;
  final double hauteur;

  /// La couleur du trait de la moitié : blanc sur fond sombre, marine sur fond clair.
  final Color marqueur;

  /// Les cartes « fausses » : ambre en séance ; rouge clair pour les cartes rejetées de la vérification (US-27 CA-2).
  final Color couleurFausses;

  /// Le trait de la moitié : en séance, pas à la vérification, où il ne veut rien dire (US-27 CA-2).
  final bool moitie;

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
      if (fausses > 0) (const ValueKey('barre-fausses'), fausses, couleurFausses),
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
            if (moitie)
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

/// Le bandeau marine de la séance (US-15 CA-1), arrondi en bas : une tête facultative (le cours, en séance), puis
/// l'avancement en grand (« Carte 5 sur 20 »), le décompte à droite et la barre. Le même composant sous la barre du
/// haut de la vérification (US-27 CA-1).
class BandeauAvancement extends StatelessWidget {
  const BandeauAvancement({
    super.key,
    required this.grand,
    required this.lecture,
    required this.barre,
    this.petit,
    this.decompte,
    this.tete,
    this.haut = 14,
  });

  /// « Carte 5 », ou « 21 cartes vérifiées » une fois tout fait.
  final String grand;

  /// « sur 20 », en petit après [grand].
  final String? petit;

  /// « 4 justes · 1 fausse », « 4 acceptées · 1 rejetée » : à droite.
  final String? decompte;

  /// Ce qu'annonce le lecteur d'écran à chaque changement.
  final String lecture;
  final Widget barre;
  final Widget? tete;

  /// Marge du haut : moindre sous une barre du haut.
  final double haut;

  @override
  Widget build(BuildContext context) => Material(
    color: CouleursStrata.barre,
    elevation: 4,
    shadowColor: CouleursStrata.ombre.withValues(alpha: .4),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(bottom: Radius.circular(20))),
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, haut, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (tete case final t?) ...[t, const SizedBox(height: 10)],
            // Wrap : en grande police, le décompte passe sous l'avancement au lieu de déborder (US-91 CA-6).
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 12,
              children: [
                Semantics(
                  key: const ValueKey('avancement'),
                  liveRegion: true,
                  label: lecture,
                  excludeSemantics: true,
                  child: Text.rich(
                    TextSpan(
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontSize: 20, color: CouleursStrata.blanc),
                      children: [
                        TextSpan(text: grand),
                        if (petit case final p?)
                          TextSpan(
                            text: ' $p',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFFC9D3EE)),
                          ),
                      ],
                    ),
                  ),
                ),
                ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      decompte ?? '',
                      key: const ValueKey('decompte'),
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontSize: 13, color: Color(0xFFC9D3EE)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            barre,
          ],
        ),
      ),
    ),
  );
}
