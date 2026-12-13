// « Ajouter aux mots » (US-76) : un texte de carte où un appui long sélectionne un mot ou une expression, et le menu
// de sélection d'Android qui propose de l'ajouter aux mots du cours, à côté de « Copier ».
import 'package:material_ui/material_ui.dart';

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
          ...etat.contextMenuButtonItems,
        ],
      ),
      child: widget.child,
    );
  }
}
