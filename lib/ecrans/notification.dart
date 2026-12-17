import 'package:material_ui/material_ui.dart';

import '../donnees/signalement.dart';
import '../theme/couleurs_strata.dart';
import 'signalement.dart';

/// Nature d'une notification : la couleur et l'icône du bandeau en dépendent.
enum NatureNotification {
  /// Une action a réussi : vert, coche.
  confirmation(Icons.check_circle),

  /// Une décision neutre, ni réussite ni erreur (une carte rejetée, US-07) : marine, texte blanc (en sombre : bleu
  /// clair, texte marine).
  information(Icons.info_outline),

  /// L'action est faite, mais pas tout à fait comme prévu (sans connexion, par exemple) : ambre, point d'exclamation.
  avertissement(Icons.error_outline),

  /// Une action a échoué, rien n'a changé (une sauvegarde refusée, US-34 CA-5) : rouge, texte blanc.
  erreur(Icons.error);

  const NatureNotification(this.icone);
  final IconData icone;

  /// Couleur du bandeau, dans le thème en cours (US-91).
  Color get fond => switch (this) {
    confirmation => CouleursStrata.vertVif,
    information => CouleursStrata.marine,
    avertissement => CouleursStrata.ambre,
    erreur => CouleursStrata.dangerPlein,
  };

  /// Couleur du texte et de l'icône.
  Color get encre => switch (this) {
    confirmation || avertissement => CouleursStrata.surAmbre,
    information => CouleursStrata.surMarine,
    erreur => CouleursStrata.blanc,
  };
}

/// Montre un bandeau en bas de l'écran, flottant, qui disparaît seul (remarque de l'utilisateur, 25/11).
/// Texte marine : plus lisible sur le vert et l'ambre de la charte que le blanc. Les erreurs à corriger restent
/// affichées à côté du champ concerné, pas ici. [complements] : des lignes de plus, en gras sous un filet, chacune
/// avec son icône (les changements d'état d'un module annoncés avec le verdict d'une carte, US-20 CA-1).
void signaler(
  BuildContext context,
  String message, {
  NatureNotification nature = NatureNotification.confirmation,
  IconData? icone,
  ActionNotification? action,
  List<(IconData, String)> complements = const [],
  Duration? duree,
}) {
  // Une erreur peut se signaler d'ici (US-41 CA-2) : la capture est prise maintenant, sur l'écran de l'erreur (CA-3).
  final signalement = nature == NatureNotification.erreur ? PorteSignalement.de(context) : null;
  if (signalement != null && action == null) {
    signalement.prendre();
    action = ActionNotification(
      libelle: 'Signaler',
      icone: Icons.flag_outlined,
      faire: () {
        if (context.mounted) ouvrirSignalement(context);
      },
    );
  }
  final proposee = action;
  final messager = ScaffoldMessenger.of(context);
  messager.hideCurrentSnackBar();
  messager.showSnackBar(
    SnackBar(
      key: ValueKey('notification-${nature.name}'),
      behavior: SnackBarBehavior.floating,
      backgroundColor: nature.fond,
      // Un bandeau qui propose une action, ou qui en dit plus (US-20 CA-3), reste un peu plus longtemps.
      // Plus courte depuis l'essai du 2/12 (« un peu trop longue ») : 2,5 s ; 4 s avec une action ; les changements
      // d'état d'une séance gardent 6 s, le temps de les lire (US-20 CA-3).
      // [duree] : une alerte à lire avant de décider (une nouvelle version, US-44 CA-2) reste 6 s.
      duration:
          duree ??
          (complements.isNotEmpty
              ? const Duration(seconds: 6)
              : proposee != null
              ? const Duration(seconds: 4)
              : const Duration(milliseconds: 2500)),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icone ?? nature.icone, color: nature.encre),
              const SizedBox(width: 12),
              Expanded(
                child: Text(message, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: nature.encre)),
              ),
              if (proposee != null) ...[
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
                    proposee.faire();
                  },
                  icon: Icon(proposee.icone, size: 20),
                  label: Text(proposee.libelle),
                ),
              ],
            ],
          ),
          for (final (icone, texte) in complements) ...[
            const SizedBox(height: 10),
            Divider(height: 1, thickness: 1, color: nature.encre.withValues(alpha: .22)),
            const SizedBox(height: 10),
            Row(
              key: const ValueKey('complement-notification'),
              children: [
                Icon(icone, color: nature.encre),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    texte,
                    style: Theme.of(context).textTheme.bodyLarge
                        ?.copyWith(color: nature.encre, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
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
