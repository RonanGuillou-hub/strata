// Archiver et réactiver un module (US-32) ou un cours (US-36), sans maquette (décision de l'utilisateur du 2/12/2026,
// modification graphique mineure) : la fenêtre de confirmation, le volet d'un module, et les filtres « Tous »,
// « Actifs », « Archivés » en tête des listes (essai du 2/12). Mêmes composants que le volet du cours (US-25) et que
// les filtres des cartes du module (écran 9).
import 'package:material_ui/material_ui.dart';

import '../donnees/depot_modules.dart' show Module;
import '../theme/couleurs_strata.dart';
import 'cartes_du_module.dart' show BoutonFiltre, RangeeFiltres;
import 'volet.dart';

/// Opacité d'une ligne archivée, la même que celle d'un module bloqué (US-29 CA-5).
const opaciteArchive = .6;

/// « Archiver « Preprocessing » ? » (US-32 CA-2, US-36 CA-1) : ce que cela change, puis « Annuler » ou « Archiver ».
Future<bool> demanderArchivage(BuildContext context, {required String nom, required String explication}) async =>
    await showDialog<bool>(
      context: context,
      builder: (contexte) => AlertDialog(
        title: Text('Archiver « $nom » ?'),
        content: Text(explication),
        actions: [
          OutlinedButton.icon(
            onPressed: () => Navigator.of(contexte).pop(false),
            icon: const Icon(Icons.close),
            label: const Text('Annuler'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(contexte).pop(true),
            icon: const Icon(Icons.inventory_2_outlined),
            label: const Text('Archiver'),
          ),
        ],
      ),
    ) ??
    false;

/// Ce que l'on choisit dans le volet d'un module ou d'un cours.
enum ActionVolet { partager, ajouterMots, modifier, debloquer, bloquer, archiver, reactiver }

/// Le choix « Réactiver » du volet d'un module ou d'un cours archivé (US-32 CA-6, US-36 CA-3).
Widget choixReactiver(BuildContext contexte, String explication) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: 8),
  child: ChoixVolet(
    icone: Icons.unarchive_outlined,
    libelle: 'Réactiver',
    explication: explication,
    choisir: () => Navigator.of(contexte).pop(ActionVolet.reactiver),
  ),
);

/// Le choix « Archiver » du volet d'un module ou d'un cours (US-32 CA-1, US-36 CA-1).
Widget choixArchiver(BuildContext contexte, String explication) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: 8),
  child: ChoixVolet(
    icone: Icons.inventory_2_outlined,
    libelle: 'Archiver',
    explication: explication,
    choisir: () => Navigator.of(contexte).pop(ActionVolet.archiver),
  ),
);

/// Le volet d'un module (US-32 CA-1, CA-6), ouvert par « ⋮ » sur sa ligne : « Modifier » (sa fiche), « Débloquer »
/// ou « Bloquer » selon son état (US-47 CA-1, CA-2), et « Archiver » ; « Réactiver » pour un module archivé. Un module
/// d'un cours de langue qui reçoit des mots commence par « Ajouter des mots » ([ajouterMots]), comme le volet du cours
/// (US-50 CA-1, essai d'US-51).
Future<ActionVolet?> ouvrirVoletModule(
  BuildContext context,
  Module module, {
  bool archive = false,
  bool ajouterMots = false,
}) => showModalBottomSheet<ActionVolet>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  backgroundColor: CouleursStrata.fond,
  builder: (contexte) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TeteVolet(module.nom),
          if (archive)
            choixReactiver(contexte, 'Le remettre à sa place dans le cours, avec ses cartes.')
          else ...[
            if (ajouterMots)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ChoixVolet(
                  icone: Icons.translate,
                  libelle: 'Ajouter des mots',
                  explication: 'Dans ce module ; « Générer » prépare ensuite leurs cartes.',
                  choisir: () => Navigator.of(contexte).pop(ActionVolet.ajouterMots),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: ChoixVolet(
                icone: Icons.edit_outlined,
                libelle: 'Modifier',
                explication: 'La fiche du module : son nom, ses ressources, ses informations.',
                choisir: () => Navigator.of(contexte).pop(ActionVolet.modifier),
              ),
            ),
            if (module.deblocable)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ChoixVolet(
                  icone: Icons.lock_open,
                  libelle: 'Débloquer',
                  explication:
                      'Ses cartes nouvelles entrent dans la série du jour, à tour de rôle avec celles des autres '
                      'modules.',
                  choisir: () => Navigator.of(contexte).pop(ActionVolet.debloquer),
                ),
              )
            else if (module.blocable)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ChoixVolet(
                  icone: Icons.lock_outline,
                  libelle: 'Bloquer',
                  explication:
                      'Ses cartes nouvelles ne sont plus proposées ; les cartes déjà vues continuent de revenir.',
                  choisir: () => Navigator.of(contexte).pop(ActionVolet.bloquer),
                ),
              ),
            choixArchiver(contexte, 'Le ranger, sans perdre ses cartes ni leur mémoire.'),
          ],
        ],
      ),
    ),
  ),
);

/// Les filtres en tête de la liste des modules et de l'onglet Cours (US-32 CA-6, US-36 CA-3 ; essai du 2/12/2026,
/// à la place d'une ligne repliée) : tous, actifs, archivés ; « Actifs » à l'ouverture.
enum FiltreArchive {
  tous(Icons.all_inclusive, 'Tous'),
  actifs(Icons.check_circle_outline, 'Actifs'),
  archives(Icons.inventory_2_outlined, 'Archivés');

  const FiltreArchive(this.icone, this.nom);
  final IconData icone;
  final String nom;

  bool get montreActifs => this != archives;
  bool get montreArchives => this != actifs;
}

/// La rangée de filtres, la même que celle des cartes du module (écran 9) : boutons à icône et nombre, puis un trait
/// sous lequel la liste défile.
class FiltresArchive extends StatelessWidget {
  const FiltresArchive({
    super.key,
    required this.filtre,
    required this.actifs,
    required this.archives,
    required this.choisir,
  });
  final FiltreArchive filtre;
  final int actifs;
  final int archives;
  final ValueChanged<FiltreArchive> choisir;

  @override
  Widget build(BuildContext context) => RangeeFiltres(
    filtres: [
      for (final f in FiltreArchive.values)
        BoutonFiltre(
          cle: 'filtre-${f.name}',
          icone: f.icone,
          nom: f.nom,
          nombre: switch (f) {
            FiltreArchive.tous => actifs + archives,
            FiltreArchive.actifs => actifs,
            FiltreArchive.archives => archives,
          },
          actif: f == filtre,
          choisir: () => choisir(f),
        ),
    ],
  );
}

/// Une liste filtrée sans rien à montrer : « Aucun module archivé ».
class VideFiltre extends StatelessWidget {
  const VideFiltre(this.texte, {super.key});
  final String texte;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 32),
    child: Text(
      texte,
      textAlign: TextAlign.center,
      style: TextStyle(color: CouleursStrata.texteSecondaire),
    ),
  );
}
