// Le feu d'artifice de Strata : à la fin de la vérification (US-07 CA-4) et, pendant la séance, quand un module
// est débloqué ou maîtrisé (US-20 CA-4).
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/couleurs_strata.dart';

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
  static const _gerbes = [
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
