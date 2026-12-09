// US-44 : ce que l'écran montre d'une version plus récente : la notification de l'accueil (CA-2, CA-5) et la ligne de
// « À propos » (CA-6), chacune avec « Installer », qui ouvre App Tester (CA-3).
import 'package:material_ui/material_ui.dart';

import '../donnees/mise_a_jour.dart';
import '../theme/couleurs_strata.dart';
import 'notification.dart';

/// Rend la vérification des mises à jour accessible à tous les écrans ; absente hors de la version signée (CA-7).
class PorteMiseAJour extends InheritedWidget {
  const PorteMiseAJour({super.key, required this.miseAJour, required super.child});
  final MiseAJour miseAJour;

  static MiseAJour? de(BuildContext context) => context.getInheritedWidgetOfExactType<PorteMiseAJour>()?.miseAJour;

  @override
  bool updateShouldNotify(PorteMiseAJour ancien) => ancien.miseAJour != miseAJour;
}

/// À l'ouverture de l'accueil : une version plus récente connue s'annonce en ambre, une fois par ouverture (CA-2,
/// CA-5). Elle reste 6 s, le temps de lire et de décider ; « À propos » la rappelle ensuite.
void annoncerMiseAJour(BuildContext context) {
  final miseAJour = PorteMiseAJour.de(context);
  if (miseAJour?.annoncer() == null) return;
  signaler(
    context,
    'Une nouvelle version de Strata est disponible.',
    nature: NatureNotification.avertissement,
    icone: Icons.system_update,
    duree: const Duration(seconds: 6),
    action: ActionNotification(
      libelle: 'Installer',
      icone: Icons.download,
      faire: () {
        if (context.mounted) installerMiseAJour(context, miseAJour!);
      },
    ),
  );
}

/// « Installer » : App Tester s'ouvre ; s'il n'est pas sur le téléphone, la notification renvoie à l'e-mail de
/// Firebase (CA-3).
Future<void> installerMiseAJour(BuildContext context, MiseAJour miseAJour) async {
  if (await miseAJour.ouvrirAppTester() || !context.mounted) return;
  signaler(context, 'Ouvrez l’e-mail de Firebase pour l’installer.', nature: NatureNotification.avertissement);
}

/// Dans « À propos », sous la version : « Version 1.0.0 (6) disponible », en ambre plein et texte marine (ce qui est
/// à faire), avec « Installer » (CA-6). Rien si aucune version plus récente n'est connue.
class LigneVersionDisponible extends StatelessWidget {
  const LigneVersionDisponible({super.key});

  @override
  Widget build(BuildContext context) {
    final miseAJour = PorteMiseAJour.de(context);
    final disponible = miseAJour?.disponible;
    if (disponible == null) return const SizedBox.shrink();
    return Padding(
      key: const ValueKey('version-disponible'),
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        decoration: BoxDecoration(color: CouleursStrata.ambre, borderRadius: BorderRadius.circular(10)),
        child: Row(
          children: [
            const Icon(Icons.system_update, color: CouleursStrata.marine),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Version $disponible disponible',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: CouleursStrata.marine),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: CouleursStrata.marine,
                side: const BorderSide(color: CouleursStrata.marine),
                minimumSize: const Size(0, 40),
              ),
              onPressed: () => installerMiseAJour(context, miseAJour!),
              icon: const Icon(Icons.download),
              label: const Text('Installer'),
            ),
          ],
        ),
      ),
    );
  }
}
