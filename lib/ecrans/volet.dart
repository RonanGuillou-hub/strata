// Volet du bas à choix (paliers et motifs de la vérification, US-07 ; volet du cours, US-25) : même forme partout.
import 'package:material_ui/material_ui.dart';

import '../theme/couleurs_strata.dart';

/// Titre d'un volet et sa croix « Fermer ».
class TeteVolet extends StatelessWidget {
  const TeteVolet(this.titre, {super.key});
  final String titre;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 8, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            titre,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(color: CouleursStrata.marine),
          ),
        ),
        IconButton(
          tooltip: 'Fermer',
          icon: const Icon(Icons.close, color: CouleursStrata.marine),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    ),
  );
}

/// Une ligne de choix d'un volet : icône, libellé et explication ; un seul appui suffit. Sans [choisir], la ligne
/// est grisée et annoncée « désactivée » (« Archiver », bientôt, US-25 CA-1).
class ChoixVolet extends StatelessWidget {
  const ChoixVolet({
    super.key,
    required this.icone,
    required this.libelle,
    required this.explication,
    required this.choisir,
    this.fin,
    this.actuel = false,
  });
  final IconData icone;
  final String libelle;
  final String explication;
  final VoidCallback? choisir;
  final Widget? fin;
  final bool actuel;

  @override
  Widget build(BuildContext context) {
    final actif = choisir != null;
    final encre = actif ? CouleursStrata.marine : CouleursStrata.texteSecondaire;
    return Semantics(
      button: true,
      enabled: actif,
      child: Material(
        color: actuel ? CouleursStrata.etatBleu : CouleursStrata.blanc,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: choisir,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Icon(icone, color: encre),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          libelle,
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: encre),
                        ),
                        Text(
                          explication,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: actif ? null : CouleursStrata.texteSecondaire),
                        ),
                      ],
                    ),
                  ),
                  ?fin,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Mention « Bientôt » d'une action qui viendra avec sa story.
class MentionBientot extends StatelessWidget {
  const MentionBientot({super.key});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(left: 8),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    decoration: BoxDecoration(
      border: Border.all(color: CouleursStrata.grisMoyen),
      borderRadius: BorderRadius.circular(4),
    ),
    child: const Text(
      'Bientôt',
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: CouleursStrata.texteSecondaire),
    ),
  );
}

/// Un choix d'un volet de choix : sa valeur, son libellé et, au besoin, une explication.
class Choix<T> {
  const Choix(this.valeur, this.libelle, {this.explication});
  final T valeur;
  final String libelle;
  final String? explication;
}

/// Volet de choix de la règle des champs (US-49 CA-3, maquette d'US-50 version 4, écran E3) : sans bouton d'option,
/// la valeur [actuel] sur fond bleu pâle avec une coche à droite, annoncée « sélectionnée » (CA-8). Rend le choix
/// fait (même s'il vaut null), ou null si le volet est fermé sans choisir.
Future<Choix<T>?> ouvrirVoletChoix<T>(
  BuildContext context, {
  required String titre,
  required List<Choix<T>> choix,
  required T actuel,
}) => showModalBottomSheet<Choix<T>>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  backgroundColor: Colors.white,
  builder: (contexte) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TeteVolet(titre),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                children: [
                  for (final c in choix)
                    _LigneChoix(choix: c, actuel: c.valeur == actuel, choisir: () => Navigator.pop(contexte, c)),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  ),
);

class _LigneChoix<T> extends StatelessWidget {
  const _LigneChoix({required this.choix, required this.actuel, required this.choisir});
  final Choix<T> choix;
  final bool actuel;
  final VoidCallback choisir;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    key: ValueKey('choix-${choix.valeur ?? 'aucun'}'),
    child: Semantics(
      button: true,
      selected: actuel,
      child: Material(
        color: actuel ? CouleursStrata.etatBleu : CouleursStrata.blanc,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: choisir,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          choix.libelle,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: actuel ? FontWeight.w700 : FontWeight.w400,
                            color: CouleursStrata.marine,
                          ),
                        ),
                        if (choix.explication case final e?)
                          Text(e, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: CouleursStrata.texte)),
                      ],
                    ),
                  ),
                  if (actuel) const Icon(Icons.check, color: CouleursStrata.marine),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
