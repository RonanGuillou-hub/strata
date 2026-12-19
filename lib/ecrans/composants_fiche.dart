// Composants communs aux fiches (module, US-03 ; cours, US-25) : même forme partout (règle des composants identiques).
import 'package:material_ui/material_ui.dart';

import '../theme/couleurs_strata.dart';

/// Titre de section en capitales espacées, couleur du texte (le gris n'atteint que 3,95:1 à cette taille).
class TitreSection extends StatelessWidget {
  const TitreSection(this.titre, {super.key, this.fin});
  final String titre;

  /// À droite du titre : la pastille de ce qui est à faire (US-63 CA-5).
  final Widget? fin;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 2, bottom: 8),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        Text(
          titre.toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: CouleursStrata.texte),
        ),
        ?fin,
      ],
    ),
  );
}

/// La pastille ambre de ce qui est à faire, une seule par écran (US-63 CA-5).
class PastilleAFaire extends StatelessWidget {
  const PastilleAFaire(this.texte, {super.key});
  final String texte;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(color: CouleursStrata.ambre, borderRadius: BorderRadius.circular(999)),
    child: Text(
      texte,
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: CouleursStrata.surAmbre),
    ),
  );
}

/// Un bloc repliable d'une fiche ou des Paramètres (US-63 CA-1) : une icône, un titre et, replié, un [resume] (un bloc
/// de réglages dit ce qu'on y règle, jamais les valeurs ; un bloc de suivi donne son chiffre) ; un appui le déplie ou
/// le replie. [ouvert] l'ouvre d'office, et le rouvre quand il devient vrai (une erreur à montrer).
class BlocRepliable extends StatefulWidget {
  const BlocRepliable({
    super.key,
    required this.icone,
    required this.titre,
    required this.resume,
    required this.children,
    this.ouvert = false,
    this.aFaire,
    this.fin,
  });
  final IconData icone;

  /// Une pastille à côté du titre, ou dessous faute de place, visible même replié (la sauvegarde, CA-4).
  final ({Widget pastille, String lue})? fin;

  /// La pastille ambre de ce qui est à faire, à droite du titre, visible même replié (US-63 CA-5).
  final String? aFaire;
  final String titre;
  final String resume;
  final List<Widget> children;
  final bool ouvert;

  @override
  State<BlocRepliable> createState() => _EtatBlocRepliable();
}

class _EtatBlocRepliable extends State<BlocRepliable> with AutomaticKeepAliveClientMixin {
  late var _ouvert = widget.ouvert;

  /// Un bloc ouvert le reste quand il sort de l'écran : une liste oublie sinon ce qu'elle ne montre plus.
  @override
  bool get wantKeepAlive => true;

  @override
  void didUpdateWidget(BlocRepliable ancien) {
    super.didUpdateWidget(ancien);
    // Une fiche qui gagne ou perd un bloc décale les suivants : chacun reprend son état de départ.
    if (widget.titre != ancien.titre) {
      _ouvert = widget.ouvert;
    } else if (widget.ouvert && !ancien.ouvert) {
      _ouvert = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return CadreFiche(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _ouvert,
            label: [widget.titre, ?widget.aFaire, ?widget.fin?.lue, if (!_ouvert) widget.resume].join(', '),
            excludeSemantics: true,
            onTap: () => setState(() => _ouvert = !_ouvert),
            child: InkWell(
              key: ValueKey('bloc-${widget.titre}'),
              canRequestFocus: false,
              onTap: () => setState(() => _ouvert = !_ouvert),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                  child: Row(
                    children: [
                      Icon(widget.icone, size: 24, color: CouleursStrata.marine),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: double.infinity,
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    widget.titre,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: CouleursStrata.texte,
                                    ),
                                  ),
                                  ?widget.fin?.pastille,
                                  // Dans le Wrap : en grande police, la pastille passe sous le titre (US-91 CA-6).
                                  if (widget.aFaire case final t?) PastilleAFaire(t),
                                ],
                              ),
                            ),
                            // Ouvert, le résumé répéterait ce qu'on voit dessous (demande de l'utilisateur, 10/12).
                            if (!_ouvert)
                              Text(
                                widget.resume,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13, color: CouleursStrata.texteSecondaire),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(_ouvert ? Icons.expand_less : Icons.expand_more, color: CouleursStrata.marine),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_ouvert)
            for (final c in widget.children) ...[Divider(height: 1, color: CouleursStrata.filetLeger), c],
        ],
      ),
    );
  }
}

/// Cadre clair, filet gris, coins arrondis (comme les cadres des Paramètres).
class CadreFiche extends StatelessWidget {
  const CadreFiche({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: CouleursStrata.fond,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(color: CouleursStrata.filet),
    ),
    child: child,
  );
}

/// Un bloc de champs à remplir : blanc sur le fond gris clair des formulaires, comme les autres blocs (demande de
/// l'utilisateur, 10/12/2026).
class BlocChamps extends StatelessWidget {
  const BlocChamps({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => CadreFiche(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ),
  );
}

/// Un cadre de lignes « libellé : valeur », séparées par un filet (blocs « Informations » et « Fiabilité »).
class CadreInfos extends StatelessWidget {
  const CadreInfos({super.key, required this.lignes});
  final List<(String, Widget)> lignes;

  @override
  Widget build(BuildContext context) => CadreFiche(child: LignesInfos(lignes: lignes));
}

/// Les mêmes lignes sans cadre, dans un [BlocRepliable].
class LignesInfos extends StatelessWidget {
  const LignesInfos({super.key, required this.lignes});
  final List<(String, Widget)> lignes;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      children: [
        for (final (i, (cle, valeur)) in lignes.indexed) ...[
          if (i > 0) Divider(height: 1, color: CouleursStrata.filetLeger),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              children: [
                Expanded(
                  child: Text(cle, style: TextStyle(fontSize: 15, color: CouleursStrata.texte)),
                ),
                valeur,
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

Widget valeurInfo(String texte) => Text(
  texte,
  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
);

/// Barre fixée en bas avec une seule action, pleine largeur (design system : barre d'action fixée en bas).
class BarreUneAction extends StatelessWidget {
  const BarreUneAction({super.key, required this.bouton});
  final Widget bouton;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    key: const ValueKey('barre-actions'),
    decoration: BoxDecoration(
      color: CouleursStrata.fond,
      border: Border(top: BorderSide(color: CouleursStrata.filet)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: bouton),
    ),
  );
}

/// Barre du bas d'une fiche dont un champ a changé (US-03 CA-14, US-25 CA-3) : « Annuler » à contour, « Enregistrer »
/// plein, grisés pendant l'enregistrement.
class BarreAnnulerEnregistrer extends StatelessWidget {
  const BarreAnnulerEnregistrer({super.key, required this.annuler, required this.enregistrer, this.occupe = false});
  final VoidCallback annuler;

  /// Null : « Enregistrer » grisé (nom d'un nouveau cours encore vide, US-38 CA-1).
  final VoidCallback? enregistrer;
  final bool occupe;

  @override
  Widget build(BuildContext context) => BarreUneAction(
    bouton: Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: occupe ? null : annuler,
            icon: const Icon(Icons.close),
            label: const Text('Annuler'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: occupe ? null : enregistrer,
            icon: const Icon(Icons.check),
            label: const Text('Enregistrer'),
          ),
        ),
      ],
    ),
  );
}

/// Quitter une fiche avec un changement non enregistré (US-03 CA-17, US-25 CA-3) : true pour abandonner. [titre] :
/// « Abandonner la carte ? » pour une carte commencée (US-46 CA-6).
Future<bool> demanderAbandon(
  BuildContext context,
  String explication, {
  String titre = 'Abandonner les modifications ?',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (contexte) => AlertDialog(
        title: Text(titre),
        content: Text(explication),
        actions: [
          OutlinedButton.icon(
            onPressed: () => Navigator.of(contexte).pop(false),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Continuer'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(contexte).pop(true),
            icon: const Icon(Icons.delete_sweep_outlined),
            label: const Text('Abandonner'),
          ),
        ],
      ),
    ) ??
    false;

/// Une ligne de réglage à choisir (règle des champs, US-49 CA-1) : le libellé, la valeur en gras et ▾ ; un appui
/// ouvre le volet de choix. Sans [appui], la valeur seule, sans ▾ (un réglage fixé, CA-2), et l'[aide] dessous.
/// Lue « libellé, valeur » (CA-8).
class LigneReglage extends StatelessWidget {
  const LigneReglage({super.key, required this.libelle, required this.valeur, required this.appui, this.aide});
  final String libelle;
  final String valeur;
  final VoidCallback? appui;
  final String? aide;

  @override
  Widget build(BuildContext context) => Semantics(
    key: ValueKey('reglage-$libelle'),
    button: appui != null,
    label: [libelle, valeur, ?aide].join(', '),
    excludeSemantics: true,
    child: InkWell(
      onTap: appui,
      // La touche « suivant » du clavier passe d'un champ à taper au suivant, sans s'arrêter ici (US-38 CA-1).
      canRequestFocus: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: EdgeInsets.only(left: 16, right: appui == null ? 16 : 8, top: 6, bottom: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(libelle, style: TextStyle(fontSize: 15, color: CouleursStrata.texte)),
                  ),
                  const SizedBox(width: 8),
                  // La valeur collée à ▾, à droite (remarque de l'utilisateur, 9/12) : un Flexible la laissait au
                  // milieu de la moitié droite ; une largeur bornée, coupée par des points de suspension.
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 200),
                    child: Text(
                      valeur,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
                    ),
                  ),
                  if (appui != null) ...[
                    const SizedBox(width: 4),
                    Icon(Icons.expand_more, color: CouleursStrata.marine),
                  ],
                ],
              ),
              if (aide case final a?)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(a, style: TextStyle(fontSize: 13, color: CouleursStrata.texteSecondaire)),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Un choix posé à droite d'une autre information, sans place pour son libellé (le palier d'une carte à vérifier) : la
/// valeur en gras et ▾, comme [LigneReglage] ; lu « libellé, valeur ». Sans [appui], il ne réagit pas.
class ChoixEnLigne extends StatelessWidget {
  const ChoixEnLigne({super.key, required this.libelle, required this.valeur, required this.appui});
  final String libelle;
  final String valeur;
  final VoidCallback? appui;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: appui != null,
    label: '$libelle, $valeur',
    onTap: appui,
    excludeSemantics: true,
    child: InkWell(
      onTap: appui,
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                valeur,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.expand_more, color: CouleursStrata.marine),
          ],
        ),
      ),
    ),
  );
}

/// Une ligne de réglage d'un nombre (règle des champs) : le libellé à gauche, « − N + » à droite, enregistré à chaque
/// appui par [auChangement] ; un bouton est grisé à la borne. Le lecteur d'écran lit le libellé et la valeur, puis
/// les boutons (US-61 CA-7).
class LigneNombre extends StatelessWidget {
  const LigneNombre({
    super.key,
    required this.libelle,
    required this.valeur,
    required this.min,
    required this.max,
    required this.auChangement,
    this.pas = 1,
    this.aide,
  });
  final String libelle;
  final int valeur;
  final int min;
  final int max;
  final int pas;
  final ValueChanged<int> auChangement;
  final String? aide;

  String _quantite(String sens) => pas == 1 ? 'Un de $sens' : '$pas de $sens';

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    key: ValueKey('nombre-$libelle'),
    constraints: const BoxConstraints(minHeight: 52),
    child: Padding(
      padding: const EdgeInsets.only(left: 16, right: 4, top: 2, bottom: 2),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              label: [libelle, '$valeur', ?aide].join(', '),
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(libelle, style: TextStyle(fontSize: 15, color: CouleursStrata.texte)),
                    if (aide case final a?)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(a, style: TextStyle(fontSize: 13, color: CouleursStrata.texteSecondaire)),
                      ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: _quantite('moins'),
            onPressed: valeur - pas >= min ? () => auChangement(valeur - pas) : null,
            icon: const Icon(Icons.remove),
            color: CouleursStrata.marine,
          ),
          ExcludeSemantics(
            child: SizedBox(
              width: 36,
              child: Text(
                '$valeur',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
              ),
            ),
          ),
          IconButton(
            tooltip: _quantite('plus'),
            onPressed: valeur + pas <= max ? () => auChangement(valeur + pas) : null,
            icon: const Icon(Icons.add),
            color: CouleursStrata.marine,
          ),
        ],
      ),
    ),
  );
}

/// Un cadre de lignes de réglage, séparées par un filet.
class CadreReglages extends StatelessWidget {
  const CadreReglages({super.key, required this.lignes});
  final List<Widget> lignes;

  @override
  Widget build(BuildContext context) => CadreFiche(child: LignesReglages(lignes: lignes));
}

/// Les mêmes lignes sans cadre, dans un [BlocRepliable].
class LignesReglages extends StatelessWidget {
  const LignesReglages({super.key, required this.lignes});
  final List<Widget> lignes;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (i, l) in lignes.indexed) ...[
        if (i > 0) Divider(height: 1, indent: 16, color: CouleursStrata.filetLeger),
        l,
      ],
    ],
  );
}

/// « Mot » ou « Grammaire » : ce qu'on ajoute à un module de langue (US-56 CA-1, US-55 CA-6).
class ChoixMotGrammaire extends StatelessWidget {
  const ChoixMotGrammaire({
    super.key,
    required this.sujet,
    required this.choisir,
    this.theme = false,
    this.choisirTheme,
  });
  final bool sujet;
  final ValueChanged<bool> choisir;

  /// « Thème » choisi (US-75 CA-1) ; le troisième choix n'est là qu'avec [choisirTheme].
  final bool theme;
  final VoidCallback? choisirTheme;

  @override
  Widget build(BuildContext context) => SegmentedButton<int>(
    key: const ValueKey('choix-ajout'),
    segments: [
      ButtonSegment(
        value: 0,
        icon: Icon(Icons.translate),
        label: FittedBox(fit: BoxFit.scaleDown, child: Text('Mot')),
      ),
      ButtonSegment(
        value: 1,
        icon: Icon(Icons.rule),
        label: FittedBox(fit: BoxFit.scaleDown, child: Text('Grammaire')),
      ),
      if (choisirTheme != null)
        ButtonSegment(
          value: 2,
          icon: Icon(Icons.list_alt),
          label: FittedBox(fit: BoxFit.scaleDown, child: Text('Thème')),
        ),
    ],
    selected: {theme ? 2 : (sujet ? 1 : 0)},
    showSelectedIcon: false,
    // Toute la largeur, marges réduites, libellé réduit plutôt que coupé : « Grammaire » passait à la ligne avec trois
    // choix (essai d'US-75, 13/12).
    expandedInsets: EdgeInsets.zero,
    style: const ButtonStyle(padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6))),
    onSelectionChanged: (choix) => choix.single == 2 ? choisirTheme!() : choisir(choix.single == 1),
  );
}
