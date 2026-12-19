// Ce que contient un module d'un cours de langue (US-97) : des mots, ou des documents. Les deux cadres de la première
// étape de l'assistant (maquette du 19/12/2026, variante B) ; la fiche du module reprend leurs textes.
import 'package:material_ui/material_ui.dart';

import '../donnees/depot_modules.dart';
import '../theme/couleurs_strata.dart';

enum ContenuModule {
  mots(
    'Des mots, des règles',
    'Votre vocabulaire ou vos sujets de grammaire, pour générer les cartes.',
    Icons.translate,
  ),
  documents(
    'Des documents',
    'Le cours à réviser, en fichier ou en photos, pour générer les cartes.',
    Icons.description_outlined,
  );

  const ContenuModule(this.titre, this.explication, this.icone);
  final String titre;
  final String explication;
  final IconData icone;

  static ContenuModule de(Module module) => module.deMots ? mots : documents;
}

/// Les deux cadres, l'un sous l'autre ; le choisi sur bleu pâle, avec une coche. [choisir] null : le choix est fixé.
class CadresContenu extends StatelessWidget {
  const CadresContenu({super.key, required this.choisi, required this.choisir});
  final ContenuModule choisi;
  final ValueChanged<ContenuModule>? choisir;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final c in ContenuModule.values) ...[
        if (c != ContenuModule.values.first) const SizedBox(height: 8),
        _Cadre(contenu: c, choisi: c == choisi, choisir: choisir == null ? null : () => choisir!(c)),
      ],
    ],
  );
}

class _Cadre extends StatelessWidget {
  const _Cadre({required this.contenu, required this.choisi, required this.choisir});
  final ContenuModule contenu;
  final bool choisi;
  final VoidCallback? choisir;

  @override
  Widget build(BuildContext context) {
    final fixe = choisir == null;
    return Semantics(
      key: ValueKey('contenu-${contenu.name}'),
      button: true,
      enabled: !fixe,
      selected: choisi,
      inMutuallyExclusiveGroup: true,
      label: '${contenu.titre}. ${contenu.explication}',
      onTap: choisir,
      excludeSemantics: true,
      child: Opacity(
        opacity: fixe && !choisi ? 0.55 : 1,
        child: Material(
          color: choisi ? CouleursStrata.etatBleu : CouleursStrata.fond,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: choisi ? BorderSide(color: CouleursStrata.marine, width: 2) : BorderSide(color: CouleursStrata.filet),
          ),
          child: InkWell(
            onTap: choisir,
            canRequestFocus: false,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 68),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    Icon(contenu.icone, color: CouleursStrata.marine),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            contenu.titre,
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
                          ),
                          Text(contenu.explication, style: TextStyle(fontSize: 14, color: CouleursStrata.texte)),
                        ],
                      ),
                    ),
                    if (choisi) ...[const SizedBox(width: 14), Icon(Icons.check, color: CouleursStrata.marine)],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
