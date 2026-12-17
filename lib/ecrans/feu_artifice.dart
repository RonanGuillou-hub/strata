// Le feu d'artifice de Strata : à la fin de la vérification (US-07 CA-4) et, pendant la séance, quand un module
// est débloqué ou maîtrisé (US-20 CA-4).
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../donnees/depot_modules.dart' show EtatProgression;
import '../donnees/depot_seances.dart' show ChangementEtat;
import '../theme/couleurs_strata.dart';
import 'changements.dart' show iconeEtat;

/// Un feu d'artifice simple, joué une fois (1,6 s) : trois gerbes aux couleurs de Strata. À la fin de la
/// vérification (US-07 CA-4), l'icône de fête reste une fois le feu éteint, et elle est seule montrée si le téléphone
/// demande de réduire les animations (accessibilité). [ephemere] : le feu d'une séance, qui salue un module débloqué
/// ou maîtrisé (US-20 CA-4) ; il s'éteint tout à fait, et n'apparaît pas du tout si les animations sont réduites.
class FeuArtifice extends StatefulWidget {
  const FeuArtifice({super.key, this.ephemere = false});
  final bool ephemere;

  @override
  State<FeuArtifice> createState() => _EtatFeuArtifice();
}

class _EtatFeuArtifice extends State<FeuArtifice> with SingleTickerProviderStateMixin {
  late final _temps = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && !_temps.isAnimating && _temps.value == 0) _temps.forward();
  }

  @override
  void dispose() {
    _temps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      if (widget.ephemere) return const SizedBox.shrink(key: ValueKey('feu-absent'));
      return const Icon(Icons.celebration, key: ValueKey('feu-fixe'), size: 56, color: CouleursStrata.ambre);
    }
    return ExcludeSemantics(
      child: SizedBox(
        key: const ValueKey('feu-artifice'),
        width: 200,
        height: 130,
        child: AnimatedBuilder(
          animation: _temps,
          // Les gerbes, puis l'icône de fête qui reste une fois le feu éteint.
          builder: (_, _) => CustomPaint(
            painter: _Gerbes(_temps.value),
            child: widget.ephemere
                ? null
                : Center(
                    child: Opacity(
                      opacity: ((_temps.value - .55) / .45).clamp(0.0, 1.0),
                      child: const Icon(Icons.celebration, size: 56, color: CouleursStrata.ambre),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _Gerbes extends CustomPainter {
  _Gerbes(this.t);

  /// Avancement de l'animation, de 0 à 1.
  final double t;

  /// (centre relatif, départ, couleur) de chaque gerbe.
  static List<(Offset, double, Color)> get _gerbes => [
    (Offset(.5, .42), 0.0, CouleursStrata.ambre),
    (Offset(.24, .55), .18, CouleursStrata.vertVif),
    (Offset(.76, .5), .32, CouleursStrata.orange),
  ];
  static const _eclats = 16;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (centre, depart, couleur) in _gerbes) {
      // Chaque gerbe dure 60 % de l'animation, à partir de son départ.
      final u = ((t - depart) / .6).clamp(0.0, 1.0);
      if (u == 0 || u == 1) continue;
      final origine = Offset(centre.dx * size.width, centre.dy * size.height);
      final rayon = size.height * .42 * Curves.easeOut.transform(u);
      final peinture = Paint()
        ..color = couleur.withValues(alpha: 1 - u)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3;
      for (var i = 0; i < _eclats; i++) {
        final angle = 2 * math.pi * i / _eclats;
        final direction = Offset(math.cos(angle), math.sin(angle));
        // La gravité fait retomber les éclats en fin de course.
        final chute = Offset(0, 18 * u * u);
        final bout = origine + direction * rayon + chute;
        final queue = origine + direction * rayon * .7 + chute * .7;
        canvas.drawLine(queue, bout, peinture);
      }
    }
  }

  @override
  bool shouldRepaint(_Gerbes ancien) => ancien.t != t;
}

/// Durée du médaillon : le temps du feu (1,6 s), puis la descente vers la notification.
const dureeMedaillon = Duration(milliseconds: 2300);

/// Le médaillon d'un module débloqué ou maîtrisé, sous le feu d'artifice (US-20 CA-7, essai du 1/12/2026) : l'icône de
/// l'état en grand, le nom du module et l'état. Il apparaît avec le feu, dure le temps des gerbes, puis descend vers la
/// notification en s'effaçant : le regard, attiré par le feu, lit le message et apprend où le relire. Il se tient
/// juste sous le feu, pour ne pas en cacher les gerbes (essai du 1/12). À placer dans un Positioned.fill par-dessus
/// l'écran ; [haut] : son centre de départ. Rien si les animations sont réduites.
class MedaillonChangement extends StatefulWidget {
  const MedaillonChangement({super.key, required this.changements, this.haut = 421});
  final List<ChangementEtat> changements;
  final double haut;

  @override
  State<MedaillonChangement> createState() => _EtatMedaillon();
}

class _EtatMedaillon extends State<MedaillonChangement> with SingleTickerProviderStateMixin {
  late final _temps = AnimationController(vsync: this, duration: dureeMedaillon);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && !_temps.isAnimating && _temps.value == 0) _temps.forward();
  }

  @override
  void dispose() {
    _temps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context) || widget.changements.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, contraintes) => AnimatedBuilder(
            animation: _temps,
            builder: (_, enfant) {
              final t = _temps.value;
              if (t >= 1) return const SizedBox.shrink();
              // Apparition (0 à 0,1), tenue le temps du feu (jusqu'à 0,72), puis descente vers la notification.
              final entree = Curves.easeOutBack.transform((t / .1).clamp(0.0, 1.0));
              final sortie = Curves.easeIn.transform(((t - .72) / .28).clamp(0.0, 1.0));
              const demiHauteur = 64.0;
              final depart = widget.haut - demiHauteur;
              final arrivee = contraintes.maxHeight - 2 * demiHauteur;
              return Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: depart + (arrivee - depart) * sortie,
                    child: Center(
                      child: Opacity(
                        opacity: ((t / .08).clamp(0.0, 1.0) * (1 - sortie)).clamp(0.0, 1.0),
                        child: Transform.scale(scale: (.7 + .3 * entree) * (1 - .45 * sortie), child: enfant),
                      ),
                    ),
                  ),
                ],
              );
            },
            child: _Medaillon(changements: widget.changements),
          ),
        ),
      ),
    );
  }
}

class _Medaillon extends StatelessWidget {
  const _Medaillon({required this.changements});
  final List<ChangementEtat> changements;

  @override
  Widget build(BuildContext context) {
    final premier = changements.first;
    String etat(ChangementEtat c) => c.phrase.substring(c.module.length + 1);
    return Material(
      key: const ValueKey('medaillon'),
      color: CouleursStrata.fond,
      elevation: 8,
      shadowColor: CouleursStrata.ombre.withValues(alpha: .4),
      borderRadius: BorderRadius.circular(22),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(color: CouleursStrata.vertVif, shape: BoxShape.circle),
                child: Icon(
                  premier.etat == EtatProgression.maitrise ? iconeEtat(premier.etat) : Icons.lock_open,
                  size: 30,
                  color: CouleursStrata.surAmbre,
                ),
              ),
              const SizedBox(height: 10),
              for (final c in changements)
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: c.module,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: ' ${etat(c)}'),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 17, height: 1.3, color: CouleursStrata.marine),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
