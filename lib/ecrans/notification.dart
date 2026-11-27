import 'package:material_ui/material_ui.dart';

import '../theme/couleurs_strata.dart';

/// Nature d'une notification : la couleur et l'icône du bandeau en dépendent.
enum NatureNotification {
  /// Une action a réussi : vert, coche.
  confirmation(CouleursStrata.vertVif, Icons.check_circle),

  /// Une décision neutre, ni réussite ni erreur (une carte rejetée, US-07) : marine, texte blanc.
  information(CouleursStrata.marine, Icons.info_outline, encre: CouleursStrata.blanc),

  /// L'action est faite, mais pas tout à fait comme prévu (sans connexion, par exemple) : ambre, point d'exclamation.
  avertissement(CouleursStrata.ambre, Icons.error_outline);

  const NatureNotification(this.fond, this.icone, {this.encre = CouleursStrata.marine});
  final Color fond;
  final IconData icone;

  /// Couleur du texte et de l'icône.
  final Color encre;
}

/// Montre un bandeau en bas de l'écran, flottant, qui disparaît seul (remarque de l'utilisateur, 25/11).
/// Texte marine : plus lisible sur le vert et l'ambre de la charte que le blanc. Les erreurs à corriger restent
/// affichées à côté du champ concerné, pas ici.
void signaler(
  BuildContext context,
  String message, {
  NatureNotification nature = NatureNotification.confirmation,
  IconData? icone,
  ActionNotification? action,
}) {
  final messager = ScaffoldMessenger.of(context);
  messager.hideCurrentSnackBar();
  messager.showSnackBar(
    SnackBar(
      key: ValueKey('notification-${nature.name}'),
      behavior: SnackBarBehavior.floating,
      backgroundColor: nature.fond,
      // Un bandeau qui propose une action reste un peu plus longtemps, le temps de la trouver.
      duration: Duration(seconds: action == null ? 4 : 6),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      content: Row(
        children: [
          Icon(icone ?? nature.icone, color: nature.encre),
          const SizedBox(width: 12),
          Expanded(
            child: Text(message, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: nature.encre)),
          ),
          if (action != null) ...[
            const SizedBox(width: 8),
            // Bouton à contour, icône et libellé d'un mot, comme partout (charte des boutons).
            OutlinedButton.icon(
              key: const ValueKey('action-notification'),
              style: OutlinedButton.styleFrom(
                foregroundColor: nature.encre,
                side: BorderSide(color: nature.encre),
                minimumSize: const Size(0, 40),
                tapTargetSize: MaterialTapTargetSize.padded,
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: () {
                messager.hideCurrentSnackBar();
                action.faire();
              },
              icon: Icon(action.icone, size: 20),
              label: Text(action.libelle),
            ),
          ],
        ],
      ),
    ),
  );
}

/// Une action proposée dans un bandeau (« Annuler » après une décision, US-08 CA-1).
class ActionNotification {
  const ActionNotification({required this.libelle, required this.icone, required this.faire});
  final String libelle;
  final IconData icone;
  final VoidCallback faire;
}
