// Onglet Progression de l'accueil (US-19, écran 7 ; maquette « Critères de réussite », version 2, variante A ; carte
// d'un cours, version 4, et onglet, version 5, variante A) : une carte par cours, avec son critère de progression
// réelle (C1), sa jauge et son état en mots, puis trois indicateurs du cours en tuiles ; un « ? » ouvre l'aide de C1.
// La fiabilité des cartes (C2) est dans la fiche du cours (CA-10).
import 'package:material_ui/material_ui.dart';

import '../configuration.dart' show couleursDeTest, objectifSeances;
import '../donnees/criteres.dart';
import '../donnees/depot_modules.dart';
import '../theme/couleurs_strata.dart';
import 'bandeau.dart';
import 'carte_du_jour.dart' show FiligraneCarte, FiligraneFond, vertBarre;
import 'volet.dart';

class OngletProgression extends StatelessWidget {
  const OngletProgression({
    super.key,
    required this.criteres,
    required this.modules,
    required this.revisions7Jours,
    this.revisionsParCours = const {},
    required this.bandeauReduit,
    required this.basculerBandeau,
  });
  final List<CriteresCours> criteres;

  /// Les modules de chaque cours, par identifiant de cours : les maîtrisés, et la rétention du cours (CA-3, CA-7).
  final Map<int, List<Module>> modules;

  /// Les cartes révisées ces 7 derniers jours, et les justes parmi elles (CA-7).
  final ({int cartes, int justes}) revisions7Jours;

  /// Les mêmes, par cours (CA-3) ; un cours absent n'a pas de révision ces 7 jours.
  final Map<int, ({int cartes, int justes})> revisionsParCours;

  /// Le bandeau, réduit ou déplié : le même réglage que les autres onglets (US-18 CA-6).
  final bool bandeauReduit;
  final VoidCallback basculerBandeau;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Bandeau(
        tuiles: tuilesProgression(criteres, modules, revisions7Jours),
        reduit: bandeauReduit,
        basculer: basculerBandeau,
      ),
      Expanded(
        child: Stack(
          children: [
            // Le logo en filigrane sur le fond, comme sur Révisions, au-dessus du menu en pilule (CA-9).
            const Positioned.fill(child: FiligraneFond(margeBas: 80)),
            if (criteres.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('Aucun cours actif.', style: TextStyle(color: CouleursStrata.texteSecondaire)),
                ),
              )
            else
              ListView(
                key: const ValueKey('liste-progression'),
                // Marge du bas : la dernière carte se dégage du menu en pilule.
                padding: EdgeInsets.fromLTRB(14, 12, 14, 120 + MediaQuery.viewPaddingOf(context).bottom),
                children: [
                  for (final c in criteres) ...[
                    CarteCriteres(
                      criteres: c,
                      modules: modules[c.cours.id] ?? const [],
                      revisions7Jours: revisionsParCours[c.cours.id] ?? (cartes: 0, justes: 0),
                    ),
                    const SizedBox(height: 14),
                  ],
                ],
              ),
          ],
        ),
      ),
    ],
  );
}

/// Le dégradé de la carte d'un cours : un bleu ardoise, plus clair et plus sobre que le marine de la carte du jour
/// (maquette « carte d'un cours », version 4).
const degradeCours = [
  couleursDeTest ? Color(0xFF6B3A7E) : Color(0xFF2E4677),
  couleursDeTest ? Color(0xFF582B6C) : Color(0xFF22386A),
  couleursDeTest ? Color(0xFF481F5C) : Color(0xFF1A2E5C),
];

/// Les teintes sur la carte d'un cours : filets et étiquettes en blanc translucide, texte secondaire.
const _translucide = Color(0x24FFFFFF);
const _texteDoux = Color(0xDBFFFFFF);

/// Un module qui compte dans la rétention et la maîtrise d'un cours : validé, avec des cartes.
bool _compte(Module m) => m.etatPreparation == EtatPreparation.valide && !m.sansCarte;

/// Un cours maîtrisé : tous ses modules validés le sont (comme la coupe de la ligne de cours, US-30).
bool coursMaitrise(List<Module> modules) {
  final valides = modules.where(_compte);
  return valides.isNotEmpty && valides.every((m) => m.etatProgression == EtatProgression.maitrise);
}

/// Les quatre tuiles du bandeau de l'onglet (US-19 CA-7, remarque de l'utilisateur du 2/12) : cours maîtrisés,
/// modules maîtrisés, cartes révisées ces 7 derniers jours, et la part de réponses justes, pour motiver.
List<TuileBandeau> tuilesProgression(
  List<CriteresCours> criteres,
  Map<int, List<Module>> modules,
  ({int cartes, int justes}) sept,
) {
  String n(int nb, String mot) => nb > 1 ? '$nb ${mot}s' : '$nb $mot';
  final cours = [for (final c in criteres) modules[c.cours.id] ?? const <Module>[]];
  final maitrises = cours.where(coursMaitrise).length;
  final valides = [for (final m in cours) ...m.where(_compte)];
  final modulesMaitrises = valides.where((m) => m.etatProgression == EtatProgression.maitrise).length;
  final justes = sept.cartes == 0 ? null : sept.justes * 100 ~/ sept.cartes;
  final libelleCours = maitrises > 1 ? 'cours maîtrisés' : 'cours maîtrisé';
  final libelleModules = modulesMaitrises > 1 ? 'modules maîtrisés' : 'module maîtrisé';
  final libelleCartes = sept.cartes > 1 ? 'cartes révisées ces 7 derniers jours' : 'carte révisée ces 7 derniers jours';
  return [
    TuileBandeau(
      icone: pastille(vertBarre, Icons.school),
      chiffre: '$maitrises/${cours.length}',
      libelle: libelleCours,
      phrase: '$maitrises $libelleCours sur ${cours.length}',
    ),
    TuileBandeau(
      icone: pastille(vertBarre, Icons.emoji_events),
      chiffre: '$modulesMaitrises/${valides.length}',
      libelle: libelleModules,
      phrase: '$modulesMaitrises $libelleModules sur ${valides.length}',
    ),
    TuileBandeau(
      icone: pastille(CouleursStrata.ambre, Icons.style),
      chiffre: '${sept.cartes}',
      libelle: 'révisées en 7 jours',
      phrase: '${n(sept.cartes, 'carte')} ${libelleCartes.split(' ').skip(1).join(' ')}',
    ),
    TuileBandeau(
      icone: pastille(vertBarre, Icons.check),
      chiffre: justes == null ? '–' : '$justes %',
      libelle: 'justes en 7 jours',
      phrase: justes == null
          ? 'Aucune réponse ces 7 derniers jours'
          : '$justes % de réponses justes ces 7 derniers jours',
    ),
  ];
}

/// La carte d'un cours (CA-8) : en bleu ardoise, le logo en filigrane ; le nom en blanc, la toque ambre et la coupe
/// si le cours est maîtrisé ; puis C1 et les trois indicateurs du cours en tuiles (CA-3).
class CarteCriteres extends StatelessWidget {
  const CarteCriteres({
    super.key,
    required this.criteres,
    this.modules = const [],
    this.revisions7Jours = (cartes: 0, justes: 0),
  });
  final CriteresCours criteres;
  final List<Module> modules;
  final ({int cartes, int justes}) revisions7Jours;

  @override
  Widget build(BuildContext context) {
    final c = criteres;
    final retention = Retention.somme([for (final m in modules.where(_compte)) m.retention]);
    final maitrise = coursMaitrise(modules);
    return Container(
      key: ValueKey('criteres-${c.cours.id}'),
      child: Container(
        key: const ValueKey('fond-cours'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            begin: Alignment(-.5, -1),
            end: Alignment(.5, 1),
            colors: degradeCours,
            stops: [0, .55, 1],
          ),
          boxShadow: const [BoxShadow(color: Color(0x401A2E5C), blurRadius: 20, offset: Offset(0, 8))],
        ),
        child: Stack(
          children: [
            const Positioned(right: -34, bottom: -26, width: 200, height: 190, child: FiligraneCarte()),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    container: true,
                    header: true,
                    label: maitrise ? '${c.cours.nom}, maîtrisé' : c.cours.nom,
                    child: ExcludeSemantics(
                      child: Row(
                        children: [
                          const Icon(Icons.school, size: 22, color: CouleursStrata.ambre),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              c.cours.nom,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 18,
                                height: 22 / 18,
                                fontWeight: FontWeight.w700,
                                color: CouleursStrata.blanc,
                              ),
                            ),
                          ),
                          if (maitrise) ...[
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.emoji_events,
                              key: ValueKey('coupe-cours'),
                              size: 18,
                              color: CouleursStrata.ambre,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  _ProgressionReelle(criteres: c),
                  _Indicateurs(retention: retention, revisions: revisions7Jours),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Les trois indicateurs du cours (CA-3), avec la tuile du bandeau : la rétention (l'anneau pour icône), les cartes
/// vues sur les cartes actives, la part de réponses justes ces 7 derniers jours.
class _Indicateurs extends StatelessWidget {
  const _Indicateurs({required this.retention, required this.revisions});
  final Retention retention;
  final ({int cartes, int justes}) revisions;

  @override
  Widget build(BuildContext context) {
    final mesuree = retention.revise;
    final justes = revisions.cartes == 0 ? null : revisions.justes * 100 ~/ revisions.cartes;
    final vues = retention.vues;
    final cartes = retention.cartes;
    Widget tuile(String cle, Widget Function(double) icone, String chiffre, String libelle, String phrase) => Expanded(
      child: TuileIndicateur(
        key: ValueKey('indicateur-$cle'),
        compacte: true,
        pastille: icone(30),
        chiffre: chiffre,
        libelle: libelle,
        phrase: phrase,
      ),
    );
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.only(top: 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _translucide)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            tuile(
              'retention',
              anneauSeul(mesuree ? retention.valeur : 0),
              mesuree ? '${retention.pourcentage}\u00a0%' : '–',
              'rétention',
              mesuree ? 'Rétention ${retention.pourcentage} %' : 'Rétention pas encore mesurée',
            ),
            const SizedBox(width: 8),
            tuile(
              'vues',
              pastille(const Color(0xFFA9BDF0), Icons.visibility),
              '$vues/$cartes',
              'cartes vues',
              '$vues ${vues > 1 ? 'cartes vues' : 'carte vue'} sur $cartes',
            ),
            const SizedBox(width: 8),
            tuile(
              'justes',
              justes == null
                  ? pastille(const Color(0x38FFFFFF), Icons.check, couleurIcone: CouleursStrata.blanc)
                  : pastille(vertBarre, Icons.check),
              justes == null ? '–' : '$justes\u00a0%',
              'justes en 7 jours',
              justes == null
                  ? 'Aucune réponse ces 7 derniers jours'
                  : '$justes % de réponses justes ces 7 derniers jours',
            ),
          ],
        ),
      ),
    );
  }
}

/// C1, « Progression réelle » (CA-2) : sans étiquette (remarque du 3/12), chiffres en blanc, le « ? » à droite, jauge des séances en vert sur une
/// piste translucide, état sans fond, en blanc, avec son icône de couleur.
class _ProgressionReelle extends StatelessWidget {
  const _ProgressionReelle({required this.criteres});
  final CriteresCours criteres;

  static const _titre = 'Progression réelle';

  /// L'icône de l'état et sa couleur (orange clair pour un objectif manqué, comme « à consolider » : ni rouge, ce
  /// n'est pas une erreur, ni ambre plein, rien à faire maintenant).
  (IconData, Color) _icone(EtatCritere etat) => switch (etat) {
    EtatCritere.atteint => (Icons.emoji_events, vertBarre),
    EtatCritere.enCours => (Icons.hourglass_top, const Color(0xFFA9BDF0)),
    EtatCritere.nonAtteint => (Icons.flag, const Color(0xFFFFB27A)),
    EtatCritere.attente => (Icons.more_horiz, const Color(0x99FFFFFF)),
  };

  void _ouvrirAide(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: CouleursStrata.blanc,
    builder: (contexte) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 0, 0, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TeteVolet(_titre),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Ce que Strata cherche à prouver : qu’on maîtrise vraiment ce qu’on révise. Un module est maîtrisé '
                    'quand sa rétention atteint 80 %.',
                    style: TextStyle(fontSize: 15, height: 22 / 15),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: CouleursStrata.codeFond, borderRadius: BorderRadius.circular(12)),
                    child: const Text.rich(
                      TextSpan(
                        style: TextStyle(fontSize: 14, height: 20 / 14, color: CouleursStrata.texte),
                        children: [
                          TextSpan(
                            text: 'Objectif : ',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(
                            text:
                                'au moins un module maîtrisé en $objectifSeances séances de révision au plus. Une séance '
                                'compte dès qu’une carte est révisée, une par jour et par cours.',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(contexte).pop(),
                      icon: const Icon(Icons.check),
                      label: const Text('Compris'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = criteres;
    final jugement = etatC1(c);
    final (iconeEtat, couleurEtat) = _icone(jugement.etat);
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.only(top: 6),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _translucide)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            label: phraseC1(c),
            container: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Le « ? » à droite du chiffre (remarque de l'utilisateur du 3/12 : plus d'étiquette au-dessus) ; sa
                // cible de 48 dp déborde sans grandir la ligne.
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 36),
                      child: ExcludeSemantics(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '${c.maitrises}',
                                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontSize: 28,
                                  height: 30 / 28,
                                  color: CouleursStrata.blanc,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                              TextSpan(
                                text: valeurC1(c).substring('${c.maitrises}'.length),
                                style: const TextStyle(fontSize: 14, color: _texteDoux),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: -12,
                      top: -9,
                      child: IconButton(
                        tooltip: 'Qu’est-ce que la progression réelle ?',
                        onPressed: () => _ouvrirAide(context),
                        icon: const Icon(Icons.help_outline, size: 20, color: Color(0xB3FFFFFF)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: SizedBox(
                    height: 10,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const ColoredBox(color: Color(0x29FFFFFF)),
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: (c.seances / objectifSeances).clamp(0, 1).toDouble(),
                          child: DecoratedBox(
                            decoration: BoxDecoration(color: vertBarre, borderRadius: BorderRadius.circular(5)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ExcludeSemantics(
                  child: Row(
                    key: const ValueKey('etat-c1'),
                    children: [
                      Icon(iconeEtat, size: 18, color: couleurEtat),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          jugement.texte,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 18 / 14,
                            fontWeight: FontWeight.w700,
                            color: CouleursStrata.blanc,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
