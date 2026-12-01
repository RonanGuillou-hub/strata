// Revenir à l'accueil d'un appui (US-33) : la flèche de retour, puis une maison, en tête de la barre des écrans
// d'un cours (liste des modules, fiche du cours, fiche d'un module, cartes, une carte, vérification).
import 'package:material_ui/material_ui.dart';

/// Largeur de la place de la flèche et de la maison, à donner à `AppBar.leadingWidth`.
const largeurRetourEtAccueil = 104.0;

class RetourEtAccueil extends StatelessWidget {
  const RetourEtAccueil({super.key, this.retour, this.avantAccueil});

  /// La flèche ; par défaut, le retour d'Android (qui respecte « Abandonner les modifications ? »).
  final VoidCallback? retour;

  /// Avant de quitter pour l'accueil : false pour rester (changement non enregistré gardé, CA-3).
  final Future<bool> Function()? avantAccueil;

  Future<void> _accueil(BuildContext context) async {
    final verifier = avantAccueil;
    if (verifier != null && !await verifier()) return;
    if (context.mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      BackButton(onPressed: retour),
      IconButton(
        key: const ValueKey('accueil'),
        tooltip: 'Accueil',
        icon: const Icon(Icons.home_outlined),
        onPressed: () => _accueil(context),
      ),
    ],
  );
}
