// La phrase à reconstruire (US-54, maquette commune d'US-53 et US-54, variante A) : ses mots en étiquettes mélangées,
// qu'un appui monte dans la ligne de réponse, puis la correction.
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../donnees/depot_seances.dart' show CarteDeSeance;
import '../regles/exercices_mot.dart';
import '../theme/couleurs_strata.dart';
import 'composants_carte.dart';
import 'entrainement_lecture.dart' show ResultatEntrainement;
import 'reponse_tapee.dart' show EncadreReponse, HautParleur;

const _ecart = 8.0;

/// Ce qui suit la question d'une phrase à reconstruire : les étiquettes, puis la correction une fois la réponse jugée.
class ZonePhraseAReconstruire extends StatelessWidget {
  const ZonePhraseAReconstruire({
    super.key,
    required this.carte,
    required this.saisie,
    required this.juste,
    this.placees = const [],
    this.toucher,
    this.ecouter,
    this.compterJuste,
  });
  final CarteDeSeance carte;

  /// La phrase reconstruite, une fois jugée, et son jugement ; null avant.
  final String? saisie;
  final bool juste;

  /// Les étiquettes montées dans la réponse, dans l'ordre : leurs rangs dans [CarteDeSeance.propositions].
  final List<int> placees;

  /// Une étiquette touchée : elle monte, ou redescend (CA-2).
  final ValueChanged<int>? toucher;
  final ValueChanged<String>? ecouter;

  /// « Compter juste » (CA-4) ; null si la réponse ne se rattrape pas, ou plus.
  final VoidCallback? compterJuste;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [const RubriqueCarte('Votre phrase'), if (saisie case final s?) ..._correction(s) else ..._aPlacer()],
  );

  List<Widget> _aPlacer() {
    final mots = carte.propositions;
    return [
      // La réponse se relit en entier à chaque étiquette placée (CA-6).
      Semantics(
        container: true,
        explicitChildNodes: true,
        liveRegion: true,
        label: placees.isEmpty ? 'Votre phrase, vide' : 'Votre phrase : ${placees.map((i) => mots[i]).join(' ')}',
        child: _Lignes(
          child: Stack(
            children: [
              // La place de toute la phrase, dès le départ : les mots du dessous ne bougent pas.
              Visibility(
                visible: false,
                maintainSize: true,
                maintainState: true,
                maintainAnimation: true,
                child: Wrap(spacing: _ecart, runSpacing: _ecart, children: [for (final m in mots) _Etiquette(m)]),
              ),
              Wrap(
                spacing: _ecart,
                runSpacing: _ecart,
                children: [
                  for (final (rang, i) in placees.indexed)
                    _Etiquette(
                      mots[i],
                      key: ValueKey('placee-$i'),
                      lecture: '${mots[i]}, placé en ${rang + 1}',
                      toucher: toucher == null ? null : () => toucher!(i),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      const RubriqueCarte('Mots à placer'),
      Wrap(
        spacing: _ecart,
        runSpacing: _ecart,
        children: [
          for (final (i, m) in mots.indexed)
            _Etiquette(
              m,
              key: ValueKey('etiquette-$i'),
              etat: placees.contains(i) ? _Etat.partie : _Etat.libre,
              lecture: '$m, à placer',
              toucher: toucher == null ? null : () => toucher!(i),
            ),
        ],
      ),
    ];
  }

  List<Widget> _correction(String s) {
    final ecoute = ecouter == null ? null : () => ecouter!(carte.reponse);
    final police = TextStyle(fontSize: 18, height: 1.5, color: CouleursStrata.texte);
    if (juste) {
      return [
        Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: police,
                  children: [
                    TextSpan(text: carte.reponse),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Padding(
                        padding: EdgeInsets.only(left: 6),
                        child: Icon(Icons.check_circle, size: 20, color: CouleursStrata.vertFonce),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (ecoute != null) HautParleur(ecouter: ecoute, texte: carte.reponse),
          ],
        ),
        ResultatEntrainement(texte: carte.reponse),
      ];
    }
    return [
      Wrap(
        spacing: _ecart,
        runSpacing: _ecart,
        children: [
          for (final m in differences(s, carte.reponse).saisie)
            _Etiquette(
              m.mot,
              etat: m.differe ? _Etat.mal : _Etat.bien,
              lecture: '${m.mot}, ${m.differe ? 'mal placé' : 'bien placé'}',
            ),
        ],
      ),
      const SizedBox(height: 12),
      EncadreReponse(
        titre: 'Bonne réponse',
        icone: Icons.check_circle,
        fond: CouleursStrata.vertClair,
        bord: CouleursStrata.vertFonce,
        encre: CouleursStrata.vertTexte,
        contenu: Text(carte.reponse, style: police),
        droite: ecoute == null ? null : HautParleur(ecouter: ecoute, texte: carte.reponse),
        dessous: ResultatEntrainement(texte: carte.reponse),
      ),
      if (compterJuste case final compter?) ...[
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: compter,
            icon: const Icon(Icons.thumb_up_outlined),
            label: const Text('Compter juste'),
          ),
        ),
      ],
    ];
  }
}

/// La hauteur d'une étiquette : 48 dp d'appui, plus si l'apprenant a agrandi le texte.
double _hauteur(BuildContext context) => max(48, MediaQuery.textScalerOf(context).scale(17) * 1.3 + 20);

/// Les lignes d'écriture de la réponse, deux au moins.
class _Lignes extends StatelessWidget {
  const _Lignes({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final h = _hauteur(context);
    return CustomPaint(
      painter: _Traits(h),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: 2 * h + _ecart + 4),
        child: Padding(padding: const EdgeInsets.only(bottom: 4), child: child),
      ),
    );
  }
}

class _Traits extends CustomPainter {
  const _Traits(this.hauteur);
  final double hauteur;

  @override
  void paint(Canvas canvas, Size size) {
    final trait = Paint()
      ..color = CouleursStrata.filet
      ..strokeWidth = 1.5;
    for (var y = hauteur + 3; y <= size.height; y += hauteur + _ecart) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), trait);
    }
  }

  @override
  bool shouldRepaint(_Traits avant) => avant.hauteur != hauteur;
}

/// [partie] : montée dans la réponse, sa place reste grise. [mal] : mal placée, pointillés et flèches, pas
/// seulement l'ambre (CA-4).
enum _Etat { libre, partie, bien, mal }

class _Etiquette extends StatelessWidget {
  const _Etiquette(this.mot, {super.key, this.etat = _Etat.libre, this.lecture, this.toucher});
  final String mot;
  final _Etat etat;
  final String? lecture;
  final VoidCallback? toucher;

  @override
  Widget build(BuildContext context) {
    final partie = etat == _Etat.partie;
    final mal = etat == _Etat.mal;
    final rayon = BorderRadius.circular(10);
    final contenu = ConstrainedBox(
      constraints: BoxConstraints(minHeight: _hauteur(context), minWidth: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (mal) ...[Icon(Icons.swap_horiz, size: 18, color: CouleursStrata.marine), const SizedBox(width: 4)],
            Flexible(
              child: Opacity(
                opacity: partie ? 0 : 1,
                child: Text(
                  mot,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.3,
                    fontWeight: mal ? FontWeight.w700 : null,
                    color: mal ? CouleursStrata.marine : CouleursStrata.texte,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (partie) {
      return ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(color: CouleursStrata.filetLeger, borderRadius: rayon),
          child: contenu,
        ),
      );
    }
    return Semantics(
      button: toucher != null,
      label: lecture ?? mot,
      excludeSemantics: true,
      onTap: toucher,
      child: CustomPaint(
        foregroundPainter: mal ? const _Pointilles() : null,
        child: Material(
          color: switch (etat) {
            _Etat.bien => CouleursStrata.vertClair,
            _Etat.mal => CouleursStrata.etatAmbre,
            _ => CouleursStrata.fond,
          },
          shape: RoundedRectangleBorder(
            borderRadius: rayon,
            side: mal
                ? BorderSide.none
                : BorderSide(
                    color: etat == _Etat.bien ? CouleursStrata.vertFonce : CouleursStrata.grisMoyen,
                    width: 1.5,
                  ),
          ),
          child: InkWell(borderRadius: rayon, onTap: toucher, child: contenu),
        ),
      ),
    );
  }
}

class _Pointilles extends CustomPainter {
  const _Pointilles();

  @override
  void paint(Canvas canvas, Size size) {
    final trait = Paint()
      ..color = CouleursStrata.ambreFonce
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final contour = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)).deflate(1));
    for (final m in contour.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), trait);
      }
    }
  }

  @override
  bool shouldRepaint(_Pointilles avant) => false;
}
