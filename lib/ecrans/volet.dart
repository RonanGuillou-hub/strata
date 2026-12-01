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
