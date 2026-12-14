// « Ajouter aux mots » (US-76) : un texte de carte où un appui long sélectionne un mot ou une expression, et le menu
// de sélection d'Android qui propose de l'ajouter aux mots du cours, à côté de « Copier ».
import 'package:material_ui/material_ui.dart';

import '../donnees/depot_cours.dart';
import '../donnees/depot_modules.dart';
import '../regles/partage.dart';
import 'notification.dart';
import 'partage.dart';

/// Les entrées du menu de sélection, moins celle qu'Android y met pour Strata elle-même (« Ajouter dans Strata »,
/// US-55) : dans Strata, « Ajouter aux mots » la remplace (US-79 CA-6).
List<ContextMenuButtonItem> sansEntreeDeStrata(List<ContextMenuButtonItem> entrees) => [
  for (final e in entrees)
    if (!(e.label?.startsWith('Ajouter dans Strata') ?? false)) e,
];

/// Ouvre « Ajouter aux mots » pour [mot], tiré de [phrase] ; rend la notification à montrer au retour, ou null.
typedef AjouterMot = Future<String?> Function(BuildContext context, String mot, String? phrase);

/// « Ajouter aux mots » d'un cours de langue (US-76, US-79) : la feuille d'US-55, remplie du mot, de sa phrase, du
/// cours et de son module courant. Null hors d'un cours de langue : rien ne se sélectionne (US-79 CA-4).
AjouterMot? ajouterMotDuCours(Cours? cours, DepotModules depotModules) {
  if (cours == null || !cours.deLangue) return null;
  return (context, mot, phrase) => Navigator.of(context).push(
    MaterialPageRoute<String>(
      builder: (_) => EcranPartage(
        texte: mot,
        phrase: phrase,
        coursId: cours.id,
        depotCours: DepotCours(depotModules.base),
        depotModules: depotModules,
        ouvrirCours: () {},
      ),
    ),
  );
}

/// La sélection d'une [ZoneSelectionnable] confiée à [ajouter] (US-79 CA-3) : le mot nettoyé, sa phrase, puis la
/// notification ; on revient à l'écran tel qu'on l'avait laissé. Null sans [ajouter].
void Function(String selection, String texte)? selectionVersMots(BuildContext context, AjouterMot? ajouter) {
  if (ajouter == null) return null;
  return (selection, texte) async {
    final mot = motSelectionne(selection);
    if (mot.isEmpty) return;
    final message = await ajouter(context, mot, phraseDeLaSelection(texte, selection));
    if (message != null && context.mounted) signaler(context, message);
  };
}

/// Rend [child] sélectionnable ; [ajouter] reçoit la sélection et [texte], tout le texte de la zone, d'où se tire la
/// phrase du mot. Sans [ajouter] (hors d'un cours de langue, ou en lecture), [child] tel quel.
class ZoneSelectionnable extends StatefulWidget {
  const ZoneSelectionnable({super.key, required this.texte, required this.ajouter, required this.child});
  final String texte;
  final void Function(String selection, String texte)? ajouter;
  final Widget child;

  @override
  State<ZoneSelectionnable> createState() => _EtatZoneSelectionnable();
}

class _EtatZoneSelectionnable extends State<ZoneSelectionnable> {
  String _selection = '';

  @override
  Widget build(BuildContext context) {
    final ajouter = widget.ajouter;
    if (ajouter == null) return widget.child;
    return SelectionArea(
      onSelectionChanged: (contenu) => _selection = contenu?.plainText ?? '',
      contextMenuBuilder: (context, etat) => AdaptiveTextSelectionToolbar.buttonItems(
        anchors: etat.contextMenuAnchors,
        // En premier : à la fin, le menu d'Android le rangeait sous « ⋮ », après « Copier », « Partager » et « Tout
        // sélectionner ».
        buttonItems: [
          // La sélection n'est connue qu'après la construction du menu : elle se lit à l'appui.
          ContextMenuButtonItem(
            label: 'Ajouter aux mots',
            onPressed: () {
              final selection = _selection;
              etat.hideToolbar();
              if (selection.trim().isNotEmpty) ajouter(selection, widget.texte);
            },
          ),
          ...sansEntreeDeStrata(etat.contextMenuButtonItems),
        ],
      ),
      child: widget.child,
    );
  }
}
