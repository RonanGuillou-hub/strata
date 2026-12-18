import 'package:material_ui/material_ui.dart';

import '../theme/couleurs_strata.dart';
import 'flamme.dart' show departGainFlammes;

/// Un onglet de l'accueil : son libellé et son icône (US-11 CA-8) ; « Progression » depuis US-19.
enum Onglet {
  revisions('Révisions', Icons.style_outlined, Icons.style),
  cours('Cours', Icons.school_outlined, Icons.school),
  progression('Progression', Icons.insights_outlined, Icons.insights);

  const Onglet(this.libelle, this.icone, this.iconeActive);
  final String libelle;
  final IconData icone;
  final IconData iconeActive;
}

/// Menu flottant en pilule, en bas de l'accueil (maquette de l'accueil, validée le 27/11/2026) : libellé sous
/// l'icône, onglet actif en marine plein ; chaque onglet fait 56 dp de haut et s'annonce « sélectionné ».
class MenuPilule extends StatelessWidget {
  const MenuPilule({super.key, required this.actif, required this.choisir});

  final Onglet actif;
  final ValueChanged<Onglet> choisir;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: CouleursStrata.fond,
      borderRadius: BorderRadius.circular(999),
      boxShadow: [
        BoxShadow(color: CouleursStrata.ombre.withValues(alpha: .20), blurRadius: 18, offset: const Offset(0, 6)),
        BoxShadow(color: CouleursStrata.ombre.withValues(alpha: .08), spreadRadius: 1),
      ],
    ),
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        // Grande police (US-91 CA-6) : chaque onglet se partage la largeur, son libellé se réduit au lieu de déborder.
        children: [
          for (final o in Onglet.values)
            Flexible(
              // Les flammes gagnées partent du bouton « Révisions » vers la flamme du haut (US-93).
              child: KeyedSubtree(
                key: o == Onglet.revisions ? departGainFlammes : null,
                child: _Onglet(onglet: o, actif: o == actif, choisir: () => choisir(o)),
              ),
            ),
        ],
      ),
    ),
  );
}

class _Onglet extends StatelessWidget {
  const _Onglet({required this.onglet, required this.actif, required this.choisir});

  final Onglet onglet;
  final bool actif;
  final VoidCallback choisir;

  @override
  Widget build(BuildContext context) {
    final encre = actif ? CouleursStrata.surMarine : CouleursStrata.marine;
    return Semantics(
      button: true,
      selected: actif,
      label: onglet.libelle,
      onTap: choisir,
      excludeSemantics: true,
      child: Material(
        key: ValueKey('onglet-${onglet.name}'),
        color: actif ? CouleursStrata.marine : Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: choisir,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 88, minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(actif ? onglet.iconeActive : onglet.icone, size: 22, color: encre),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      onglet.libelle,
                      maxLines: 1,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: encre),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
