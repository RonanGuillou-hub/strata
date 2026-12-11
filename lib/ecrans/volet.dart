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
/// fait (même s'il vaut null), ou null si le volet est fermé sans choisir. [fin] : un bouton à droite de chaque choix, qui
/// ne choisit pas (le haut-parleur d'une voix, US-69).
Future<Choix<T>?> ouvrirVoletChoix<T>(
  BuildContext context, {
  required String titre,
  required List<Choix<T>> choix,
  required T actuel,
  Widget Function(Choix<T>)? fin,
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
                    Row(
                      children: [
                        Expanded(
                          child: _LigneChoix(
                            choix: c,
                            actuel: c.valeur == actuel,
                            choisir: () => Navigator.pop(contexte, c),
                          ),
                        ),
                        ?fin?.call(c),
                      ],
                    ),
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

/// Une case d'un volet à cases : son code, son libellé et une explication.
class CaseVolet {
  const CaseVolet(this.code, this.libelle, {this.explication});
  final String code;
  final String libelle;
  final String? explication;
}

/// Volet à cases de la règle des champs (US-57 CA-1) : chaque case cochée ou décochée est enregistrée aussitôt par
/// [auChangement], avec les codes cochés dans l'ordre des [cases] ; [figee] dit, selon les codes cochés, quelle case
/// cochée est grisée, parce qu'il en faut au moins une (CA-2) ; [pied] dit, sous les cases, ce que le choix donne (CA-4) ;
/// [option], un oui / non de plus, enregistré aussitôt lui aussi (US-64). Se termine à la fermeture du volet.
Future<void> ouvrirVoletCases(
  BuildContext context, {
  required String titre,
  required List<CaseVolet> cases,
  required List<String> coches,
  required Future<void> Function(List<String> codes) auChangement,
  String Function(List<String> codes, bool option)? pied,
  String? Function(List<String> codes)? figee,
  ({String libelle, String explication, bool valeur, Future<void> Function(bool) auChangement})? option,
}) {
  var optionActive = option?.valeur ?? false;
  var choisis = {...coches};
  List<String> ordonnes() => [
    for (final c in cases)
      if (choisis.contains(c.code)) c.code,
  ];
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    // Toujours un bord au-dessus, où toucher pour fermer.
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .88),
    backgroundColor: Colors.white,
    builder: (contexte) => StatefulBuilder(
      builder: (contexte, rafraichir) => SafeArea(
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
                      for (final c in cases)
                        CheckboxListTile(
                          key: ValueKey('case-${c.code}'),
                          value: choisis.contains(c.code),
                          onChanged: figee?.call(ordonnes()) == c.code
                              ? null
                              : (oui) {
                                  rafraichir(
                                    () => choisis = oui! ? {...choisis, c.code} : ({...choisis}..remove(c.code)),
                                  );
                                  auChangement(ordonnes());
                                },
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                          title: Text(c.libelle, style: const TextStyle(fontSize: 16, color: CouleursStrata.marine)),
                          subtitle: c.explication == null
                              ? null
                              : Text(
                                  c.explication!,
                                  style: const TextStyle(fontSize: 14, color: CouleursStrata.texteSecondaire),
                                ),
                        ),
                      // Un oui / non de plus, sous les cases (US-64).
                      if (option != null) ...[
                        const Divider(height: 1, color: CouleursStrata.filetLeger),
                        SwitchListTile(
                          value: optionActive,
                          onChanged: (oui) {
                            rafraichir(() => optionActive = oui);
                            option.auChangement(oui);
                          },
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                          title: Text(
                            option.libelle,
                            style: const TextStyle(fontSize: 16, color: CouleursStrata.marine),
                          ),
                          subtitle: Text(
                            option.explication,
                            style: const TextStyle(fontSize: 14, color: CouleursStrata.texteSecondaire),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (pied != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Text(
                    pied(ordonnes(), optionActive),
                    style: const TextStyle(fontSize: 14, color: CouleursStrata.texte),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
