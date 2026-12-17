// La carte d'un cours de l'onglet Cours (US-71, maquette « Cartes de cours », variante A).
import 'package:material_ui/material_ui.dart';

import '../donnees/depot_cours.dart';
import '../donnees/depot_modules.dart';
import '../donnees/langues.dart' show nomLangue;
import '../theme/couleurs_strata.dart';
import 'accueil.dart' show EtiquetteAFaire;
import 'carte_du_jour.dart' show FiligraneCarte, vertBarre;

/// « Anglais B1 » pour un cours de langue (US-90) ; null pour un cours de ressources.
String? langueDuCours(Cours cours) =>
    cours.langueApprise == null ? null : '${nomLangue(cours.langueApprise!)} ${cours.niveau}';

/// Le dégradé de la carte : un bleu pétrole, ni le marine de la carte du jour, ni l'ardoise de Progression ; un gris bleu
/// pour un cours archivé, où le blanc reste lisible (5:1 au moins).
const degradePetrole = [Color(0xFF12687A), Color(0xFF0B5363), Color(0xFF07414F)];
const _petroleArchive = [Color(0xFF5E7378), Color(0xFF53676C), Color(0xFF485B60)];

/// Un cours : la toque et son nom, la coupe s'il est maîtrisé, « ⋮ » ; ses modules et ses cartes, ce qu'il reste à
/// faire ; sa rétention, en barre et en pourcentage, devant les cartes déjà vues en plus pâle. Le lecteur d'écran la dit
/// en une phrase (CA-5).
class CarteCours extends StatelessWidget {
  const CarteCours({
    super.key,
    required this.nom,
    required this.modules,
    required this.cartesDuJour,
    required this.ouvrir,
    this.plusActions,
    this.archive = false,
    this.langue,
    this.misEnAvant = false,
  });
  final String nom;

  /// Un cours de langue : sa langue apprise et son niveau, « Anglais B1 » (US-90) ; null pour un cours de ressources.
  final String? langue;
  final List<Module> modules;
  final int cartesDuJour;
  final VoidCallback? ouvrir;

  /// « ⋮ » en haut à droite : le volet du cours (US-25 CA-1). Absent, pas de bouton.
  final VoidCallback? plusActions;

  /// Un cours archivé, en gris bleu (US-36 CA-3).
  final bool archive;

  /// Entourée de vert un instant : le cours vient d'être importé (US-86 CA-4).
  final bool misEnAvant;

  @override
  Widget build(BuildContext context) {
    String n(int nb, String mot) => nb > 1 ? '$nb ${mot}s' : '$nb $mot';
    const blanc = CouleursStrata.blanc;
    final valides = [
      for (final m in modules)
        if (m.etatPreparation == EtatPreparation.valide && !m.sansCarte) m,
    ];
    final retention = Retention.somme([for (final m in valides) m.retention]);
    final cartes = modules.fold<int>(0, (s, m) => s + m.nbCartes);
    final maitrise = valides.isNotEmpty && valides.every((m) => m.etatProgression == EtatProgression.maitrise);
    final modulesEtCartes = modules.isEmpty
        ? 'Aucun module'
        : [n(modules.length, 'module'), if (cartes > 0) n(cartes, 'carte')].join(' · ');
    // Ce qui définit le cours, en tête de ligne (US-90 CA-2) : sa langue et son niveau, ou ses ressources, sans les
    // mots ni les sujets de grammaire.
    final ressources = modules.fold<int>(0, (s, m) => s + m.nbRessources - m.nbMots - m.nbSujets);
    final sorte = langue ?? (ressources == 0 ? 'Aucune ressource' : n(ressources, 'ressource'));
    final compte = [sorte, modulesEtCartes].join(' · ');
    final String? reste = modules.isEmpty
        ? null
        : cartesDuJour > 0
        ? '$cartesDuJour à réviser aujourd’hui'
        : retention.mesurable
        ? 'À jour'
        : 'En préparation';
    final phrase = [
      nom,
      '${sorte[0].toLowerCase()}${sorte.substring(1)}', // « anglais B1 », « 2 ressources » (US-90 CA-4)
      modulesEtCartes.replaceAll(' · ', ', '),
      if (reste != null) '${reste[0].toLowerCase()}${reste.substring(1)}',
      if (maitrise) 'maîtrisé',
      if (retention.mesurable) 'rétention ${retention.pourcentage} %, cartes vues ${retention.pourcentageVues} %',
      if (archive) 'archivé',
    ].join(', ');
    final ambre = archive ? blanc : CouleursStrata.ambre;

    final contenu = Padding(
      // « ⋮ », par-dessus, occupe le coin en haut à droite.
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.only(right: plusActions == null ? 0 : 36),
            child: Row(
              children: [
                // La traduction pour un cours de langue, le livre ouvert pour un cours de ressources (US-90 CA-1).
                Icon(langue == null ? Icons.menu_book : Icons.translate, size: 22, color: ambre),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    nom,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: blanc),
                  ),
                ),
                if (maitrise) ...[
                  const SizedBox(width: 8),
                  Icon(Icons.emoji_events, key: const ValueKey('etat'), size: 20, color: ambre),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          // L'étiquette reste calée à droite ; trop longue, c'est la ligne qui passe à la ligne (US-90 CA-5).
          Row(
            children: [
              Expanded(
                child: Text(compte, style: const TextStyle(fontSize: 15, color: Color(0xE6FFFFFF))),
              ),
              const SizedBox(width: 8),
              if (reste != null && cartesDuJour > 0)
                EtiquetteAFaire(key: const ValueKey('a-faire'), texte: reste)
              else if (reste != null)
                Row(
                  key: const ValueKey('a-faire'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (retention.mesurable)
                      Icon(Icons.check_circle, size: 18, color: archive ? blanc : vertBarre)
                    else
                      const Icon(Icons.edit_note, size: 18, color: blanc),
                    const SizedBox(width: 4),
                    Text(
                      reste,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: blanc),
                    ),
                  ],
                ),
            ],
          ),
          if (retention.mesurable) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: _Barre(retention)),
                const SizedBox(width: 12),
                Text(
                  '${retention.pourcentage} %',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: blanc),
                ),
              ],
            ),
          ],
        ],
      ),
    );

    return DecoratedBox(
      key: misEnAvant ? const ValueKey('cours-mis-en-avant') : null,
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(22)),
        border: misEnAvant ? Border.all(color: vertBarre, width: 3) : null,
      ),
      child: _cadre(contenu, phrase),
    );
  }

  Widget _cadre(Widget contenu, String phrase) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(22)),
        boxShadow: [BoxShadow(color: Color(0x4007414F), blurRadius: 14, offset: Offset(0, 5))],
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          key: const ValueKey('fond-cours'),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: const Alignment(-.5, -1),
              end: const Alignment(.5, 1),
              colors: archive ? _petroleArchive : degradePetrole,
              stops: const [0, .55, 1],
            ),
          ),
          child: Stack(
            children: [
              const Positioned(right: -34, bottom: -36, width: 170, height: 160, child: FiligraneCarte()),
              Semantics(
                container: true,
                button: ouvrir != null,
                label: phrase,
                onTap: ouvrir,
                excludeSemantics: true,
                child: InkWell(onTap: ouvrir, child: contenu),
              ),
              if (plusActions case final actions?)
                Positioned(
                  top: 0,
                  right: 0,
                  child: IconButton(
                    key: const ValueKey('plus-actions'),
                    tooltip: 'Plus d’actions pour $nom',
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    icon: const Icon(Icons.more_vert, color: CouleursStrata.blanc),
                    onPressed: actions,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// La rétention en vert, devant la part des cartes déjà vues ; sans les seuils, qui valent pour un module.
class _Barre extends StatelessWidget {
  const _Barre(this.retention);
  final Retention retention;

  @override
  Widget build(BuildContext context) => ClipRRect(
    key: const ValueKey('jauge-retention'),
    borderRadius: BorderRadius.circular(6),
    child: SizedBox(
      height: 10,
      child: LayoutBuilder(
        builder: (_, c) => Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: Color(0x38FFFFFF))),
            SizedBox(
              key: const ValueKey('jauge-vues'),
              width: c.maxWidth * retention.valeurVues,
              height: 10,
              child: const ColoredBox(color: Color(0x7AB5E3C0)),
            ),
            SizedBox(
              key: const ValueKey('jauge-remplie'),
              width: c.maxWidth * retention.valeur,
              height: 10,
              child: const ColoredBox(color: vertBarre),
            ),
          ],
        ),
      ),
    ),
  );
}
