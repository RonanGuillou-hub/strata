import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// « Strata dev » seulement (T-20 CA-6) : une fine bande « Version de test », en haut de tous les écrans, volets et
/// fenêtres compris. Elle prend sa place au-dessus de l'écran, sans rien cacher.
class BandeTest extends StatelessWidget {
  const BandeTest({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light, // l'heure et la batterie en blanc, sur le violet
    child: Column(
      children: [
        ColoredBox(
          color: const Color(0xFF7B1FA2),
          child: SizedBox(
            width: double.infinity,
            child: Padding(
              padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top, bottom: 3),
              child: const Text(
                'VERSION DE TEST',
                textAlign: TextAlign.center,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  color: Color(0xFFFFFFFF),
                  fontSize: 11,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(context: context, removeTop: true, child: child),
        ),
      ],
    ),
  );
}
