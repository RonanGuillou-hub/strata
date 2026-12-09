// Le bandeau de l'onglet Révisions (US-18 CA-5, CA-6 ; maquette de l'accueil, cas A3 et A3 bis) : dans le
// prolongement de la barre du haut, trois tuiles qui résument la journée ; réductible à une ligne de 48 dp.
import 'dart:math' show pi;

import 'package:material_ui/material_ui.dart';

import '../regles/prochain_cap.dart';
import '../theme/couleurs_strata.dart';
import 'carte_du_jour.dart' show vertBarre;

/// Une tuile du bandeau : son icône (à la taille demandée : 34 dp déplié, 26 dp réduit), son chiffre, son libellé
/// sous le chiffre, et la phrase du lecteur d'écran. Le même bandeau sert à l'accueil (US-18) et en tête de la liste
/// des modules (US-29).
class TuileBandeau {
  const TuileBandeau({required this.icone, required this.chiffre, required this.libelle, required this.phrase});
  final Widget Function(double taille) icone;
  final String chiffre;
  final String libelle;
  final String phrase;
}

/// Pastille ronde d'une tuile, de couleur, avec son icône marine.
Widget Function(double) pastille(Color couleur, IconData icone, {Color? couleurIcone}) =>
    (taille) => _Pastille(couleur: couleur, icone: icone, taille: taille, couleurIcone: couleurIcone);

/// Les trois chiffres du bandeau : les cartes à réviser aujourd'hui (tous cours), les séances des 7 derniers
/// jours, et le prochain cap (null s'il n'y en a pas).
class DonneesBandeau {
  const DonneesBandeau({required this.cartes, required this.seances, this.cap});
  final int cartes;
  final int seances;
  final Cap? cap;

  String get libelleCartes => cartes > 1 ? 'cartes à réviser aujourd’hui' : 'carte à réviser aujourd’hui';
  String get libelleSeances => seances > 1 ? 'séances ces 7 derniers jours' : 'séance ces 7 derniers jours';

  /// « Linear regressions, maîtrisé à 80 % », « Preprocessing, débloque le suivant à 50 % » (au seuil du cours,
  /// US-61 CA-4).
  String get libelleCap => cap == null
      ? 'Aucun cap pour l’instant'
      : '${cap!.module.nom}, ${cap!.deblocage ? 'débloque le suivant à ${cap!.seuil} %' : 'maîtrisé à 80 %'}';

  /// L'icône de l'état visé, celle de son étiquette (US-20 CA-6) : la coupe pour un cap à 80 % (« maîtrisé »), le
  /// cadenas ouvert pour un cap à 50 % (« débloque le suivant ») ; le drapeau sans cap.
  IconData get iconeCap => cap == null
      ? Icons.flag
      : cap!.deblocage
      ? Icons.lock_open
      : Icons.emoji_events;

  String get chiffreCap => cap == null ? '–' : '${cap!.pourcentage} %';

  /// Pour le lecteur d'écran : « Prochain cap : Linear regressions, 72 %, encore 8 points pour le maîtriser »
  /// (US-18 CA-2).
  String get phraseCap =>
      cap == null ? 'Aucun prochain cap' : 'Prochain cap : ${cap!.module.nom}, ${cap!.pourcentage} %, ${cap!.reste}';

  /// Les tuiles de l'accueil : cartes du jour, séances des 7 jours, prochain cap.
  List<TuileBandeau> get tuiles => [
    TuileBandeau(
      icone: pastille(CouleursStrata.ambre, Icons.style),
      chiffre: '$cartes',
      libelle: libelleCartes,
      phrase: '$cartes $libelleCartes',
    ),
    TuileBandeau(
      icone: pastille(vertBarre, Icons.event_available),
      chiffre: '$seances',
      libelle: libelleSeances,
      phrase: '$seances $libelleSeances',
    ),
    TuileBandeau(
      icone: (taille) => _Anneau(valeur: (cap?.pourcentage ?? 0) / 100, taille: taille, icone: iconeCap),
      chiffre: chiffreCap,
      libelle: libelleCap,
      phrase: phraseCap,
    ),
  ];
}

/// Le bandeau, déplié en trois tuiles ou réduit à une ligne ; un appui le bascule (CA-6). Pour le lecteur d'écran,
/// c'est un bouton (« Réduire le résumé », « Déplier le résumé ») ; réduit, chaque chiffre garde son libellé.
class Bandeau extends StatelessWidget {
  const Bandeau({super.key, required this.tuiles, required this.reduit, required this.basculer});
  final List<TuileBandeau> tuiles;
  final bool reduit;
  final VoidCallback basculer;

  static const _libelle = Color(0xFFC9D3EE);

  @override
  Widget build(BuildContext context) {
    final pastilles = [for (final t in tuiles) t.icone(reduit ? 26 : 34)];
    final chiffres = [for (final t in tuiles) t.chiffre];
    final phrases = [for (final t in tuiles) t.phrase];
    final libelles = [for (final t in tuiles) t.libelle];
    final n = tuiles.length;
    final titre = Theme.of(context).textTheme.headlineSmall;
    final contenu = reduit
        ? SizedBox(
            key: const ValueKey('bandeau-reduit'),
            height: 48,
            child: Padding(
              padding: const EdgeInsets.only(left: 18, right: 16),
              child: Row(
                children: [
                  for (var i = 0; i < n; i++) ...[
                    if (i > 0) const SizedBox(width: 16),
                    Semantics(
                      container: true,
                      label: phrases[i],
                      child: ExcludeSemantics(
                        child: Row(
                          children: [
                            pastilles[i],
                            const SizedBox(width: 7),
                            Text(
                              chiffres[i],
                              style: titre?.copyWith(
                                fontSize: 18,
                                color: CouleursStrata.blanc,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  const Icon(Icons.expand_more, color: _libelle),
                ],
              ),
            ),
          )
        : Padding(
            key: const ValueKey('bandeau-deplie'),
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: Column(
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < n; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: TuileIndicateur(
                            key: ValueKey('tuile-$i'),
                            pastille: pastilles[i],
                            chiffre: chiffres[i],
                            libelle: libelles[i],
                            phrase: phrases[i],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(
                  height: 20,
                  child: Center(child: Icon(Icons.expand_less, size: 22, color: _libelle)),
                ),
              ],
            ),
          );
    return Semantics(
      button: true,
      label: reduit ? 'Déplier le résumé' : 'Réduire le résumé',
      onTap: basculer,
      child: GestureDetector(
        key: const ValueKey('bandeau'),
        behavior: HitTestBehavior.opaque,
        onTap: basculer,
        child: AnimatedSize(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: CouleursStrata.marine,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(reduit ? 20 : 24)),
              boxShadow: const [BoxShadow(color: Color(0x2E001749), blurRadius: 14, offset: Offset(0, 6))],
            ),
            child: SizedBox(width: double.infinity, child: contenu),
          ),
        ),
      ),
    );
  }
}

/// Une tuile du bandeau déplié : la pastille, le chiffre en grand, le libellé dessous ; lue en une phrase. Reprise
/// telle quelle par la carte d'un cours de l'onglet Progression (US-19 CA-3), en plus petit.
class TuileIndicateur extends StatelessWidget {
  const TuileIndicateur({
    super.key,
    required this.pastille,
    required this.chiffre,
    required this.libelle,
    required this.phrase,
    this.compacte = false,
  });
  final Widget pastille;
  final String chiffre;
  final String libelle;
  final String phrase;

  /// Dans une carte de cours : marges, chiffre et pastille un peu plus petits, libellé plus clair.
  final bool compacte;

  static const _libelle = Color(0xFFC9D3EE);
  static const _libelleCompact = Color(0xFFD5DDF2);

  @override
  Widget build(BuildContext context) {
    final taille = compacte ? 23.0 : 26.0;
    return Semantics(
      container: true,
      label: phrase,
      child: ExcludeSemantics(
        child: Container(
          padding: compacte ? const EdgeInsets.fromLTRB(9, 9, 9, 10) : const EdgeInsets.fromLTRB(10, 10, 10, 11),
          decoration: BoxDecoration(color: const Color(0x17FFFFFF), borderRadius: BorderRadius.circular(16)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              pastille,
              SizedBox(height: compacte ? 4 : 5),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  chiffre,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontSize: taille,
                    height: (taille + 2) / taille,
                    color: CouleursStrata.blanc,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              SizedBox(height: compacte ? 4 : 5),
              Text(
                libelle,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, height: 15 / 12, color: compacte ? _libelleCompact : _libelle),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// L'anneau seul, sans icône : la rétention, en vert, sur une piste blanche translucide (icône de la tuile « rétention »
/// d'une carte de cours, US-19 CA-3).
Widget Function(double) anneauSeul(double valeur) =>
    (taille) => SizedBox(
      key: const ValueKey('anneau-retention'),
      width: taille,
      height: taille,
      child: CustomPaint(painter: _PeintreAnneau(valeur.clamp(0, 1))),
    );

/// Pastille ronde de couleur et son icône (marine par défaut).
class _Pastille extends StatelessWidget {
  const _Pastille({required this.couleur, required this.icone, required this.taille, this.couleurIcone});
  final Color couleur;
  final IconData icone;
  final double taille;
  final Color? couleurIcone;

  @override
  Widget build(BuildContext context) => Container(
    width: taille,
    height: taille,
    decoration: BoxDecoration(color: couleur, shape: BoxShape.circle),
    child: Icon(icone, size: taille * .56, color: couleurIcone ?? CouleursStrata.marine),
  );
}

/// L'anneau du prochain cap : le chemin fait (la rétention), en vert, autour de l'icône de l'état visé.
class _Anneau extends StatelessWidget {
  const _Anneau({required this.valeur, required this.taille, required this.icone});
  final double valeur;
  final double taille;
  final IconData icone;

  @override
  Widget build(BuildContext context) => SizedBox(
    key: const ValueKey('anneau'),
    width: taille,
    height: taille,
    child: CustomPaint(
      painter: _PeintreAnneau(valeur.clamp(0, 1)),
      child: Icon(icone, key: const ValueKey('icone-cap'), size: taille * .5, color: CouleursStrata.blanc),
    ),
  );
}

class _PeintreAnneau extends CustomPainter {
  _PeintreAnneau(this.valeur);
  final double valeur;

  @override
  void paint(Canvas canvas, Size size) {
    final epaisseur = size.width * .1;
    final rect = Offset.zero & size;
    final cercle = rect.deflate(epaisseur / 2 + 1);
    canvas.drawArc(
      cercle,
      0,
      2 * pi,
      false,
      Paint()
        ..color = const Color(0x38FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = epaisseur,
    );
    if (valeur > 0) {
      canvas.drawArc(
        cercle,
        -pi / 2,
        2 * pi * valeur,
        false,
        Paint()
          ..color = vertBarre
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = epaisseur,
      );
    }
  }

  @override
  bool shouldRepaint(_PeintreAnneau ancien) => ancien.valeur != valeur;
}
