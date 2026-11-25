import 'package:material_ui/material_ui.dart';

import '../theme/couleurs_strata.dart';

/// Nature d'une notification : la couleur et l'icône du bandeau en dépendent.
enum NatureNotification {
  /// Une action a réussi : vert, coche.
  confirmation(CouleursStrata.vertVif, Icons.check_circle),

  /// L'action est faite, mais pas tout à fait comme prévu (sans connexion, par exemple) : ambre, point d'exclamation.
  avertissement(CouleursStrata.ambre, Icons.error_outline);

  const NatureNotification(this.fond, this.icone);
  final Color fond;
  final IconData icone;
}

/// Montre un bandeau en bas de l'écran, flottant, qui disparaît seul (remarque de l'utilisateur, 25/11).
/// Texte marine : plus lisible sur le vert et l'ambre de la charte que le blanc. Les erreurs à corriger restent
/// affichées à côté du champ concerné, pas ici.
void signaler(
  BuildContext context,
  String message, {
  NatureNotification nature = NatureNotification.confirmation,
  IconData? icone,
}) {
  final messager = ScaffoldMessenger.of(context);
  messager.hideCurrentSnackBar();
  messager.showSnackBar(
    SnackBar(
      key: ValueKey('notification-${nature.name}'),
      behavior: SnackBarBehavior.floating,
      backgroundColor: nature.fond,
      duration: const Duration(seconds: 4),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      content: Row(
        children: [
          Icon(icone ?? nature.icone, color: CouleursStrata.marine),
          const SizedBox(width: 12),
          Expanded(
            child: Text(message, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: CouleursStrata.marine)),
          ),
        ],
      ),
    ),
  );
}
