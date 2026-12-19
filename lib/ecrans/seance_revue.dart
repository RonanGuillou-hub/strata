// Revoir les cartes d'une séance passée (US-31, EF-33 ; maquette « Revoir une séance », version 2 validée le
// 2/12/2026, variante A) : la liste des cartes de la séance, dans l'ordre, filtrable, puis chaque carte telle qu'en
// séance après la réponse. Lecture seule : rien n'est noté ni enregistré (CA-7).
import 'package:material_ui/material_ui.dart';

import '../donnees/depot_seances.dart';
import '../theme/couleurs_strata.dart';
import 'barre_seance.dart';
import 'carte_du_jour.dart' show FiligraneFond, dateLongue;
import 'fil_seances.dart' show heureCourte, tempsPasse;
import 'cartes_du_module.dart' show BoutonFiltre, CadreLigneCarte, RangeeFiltres;
import 'composants_carte.dart';
import 'navigation.dart';
import 'seance.dart' show VueCarteSeance, niveaux;
import 'titre_barre.dart';
import 'signalement.dart';
import 'selection_mot.dart';

/// Les filtres de la séance revue, ceux de l'écran 9 (CA-2) : toutes, fausses, justes.
enum FiltreRevue {
  toutes(Icons.all_inclusive, 'Toutes'),
  fausses(Icons.replay, 'Fausses'),
  justes(Icons.check, 'Justes');

  const FiltreRevue(this.icone, this.nom);
  final IconData icone;
  final String nom;

  bool garde(CarteRevue c) => switch (this) {
    toutes => true,
    fausses => !c.juste,
    justes => c.juste,
  };
}

/// Le verdict d'une carte revue (CA-3, CA-4) : « Juste » sur vert pâle, « Fausse » sur ambre pâle bordé d'ambre (une
/// carte fausse reviendra : ce n'est pas une erreur, pas de rouge), avec leur icône.
class EtiquetteVerdict extends StatelessWidget {
  const EtiquetteVerdict({super.key, required this.juste});
  final bool juste;

  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey(juste ? 'verdict-juste' : 'verdict-fausse'),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: juste ? CouleursStrata.etatVert : CouleursStrata.etatAmbre,
      borderRadius: BorderRadius.circular(4),
      border: juste ? null : Border.all(color: CouleursStrata.ambre),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(juste ? Icons.check : Icons.replay, size: 16, color: CouleursStrata.marine),
        const SizedBox(width: 5),
        Text(
          juste ? 'Juste' : 'Fausse',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
        ),
      ],
    ),
  );
}

/// La barre du haut de la séance revue : la date, le cours en sous-titre, la flèche et la maison (CA-2, US-33).
/// Le sous-titre donne aussi l'heure du début et le temps passé, une fois lus (US-88 CA-4).
AppBar _barre(DateTime jour, String nomCours, [HoraireSeance? horaire]) => AppBar(
  leading: const RetourEtAccueil(),
  leadingWidth: largeurRetourEtAccueil,
  title: TitreBarre(
    'Séance du ${dateLongue(jour)}',
    sousTitre: [
      nomCours,
      if (horaire?.debut case final d?) heureCourte(d),
      if (horaire case final h? when h.duree > Duration.zero) tempsPasse(h.duree),
    ].join(' · '),
  ),
  actions: const [BoutonSignaler()],
);

String _decompte(List<CarteRevue> cartes) {
  final justes = cartes.where((c) => c.juste).length;
  final fausses = cartes.length - justes;
  return '$justes ${justes > 1 ? 'justes' : 'juste'} · $fausses ${fausses > 1 ? 'fausses' : 'fausse'}';
}

/// La séance revue, écran de liste (CA-2, CA-3, CA-6).
class EcranSeanceRevue extends StatefulWidget {
  const EcranSeanceRevue({
    super.key,
    required this.depot,
    required this.jour,
    required this.coursId,
    required this.nomCours,
    this.ajouterMot,
  });

  final DepotSeances depot;

  /// « Ajouter aux mots » d'un mot lu dans une carte, dans un cours de langue (US-79) ; null sinon.
  final AjouterMot? ajouterMot;

  /// Le jour de la séance, en date locale.
  final DateTime jour;
  final int coursId;
  final String nomCours;

  @override
  State<EcranSeanceRevue> createState() => _EtatSeanceRevue();
}

class _EtatSeanceRevue extends State<EcranSeanceRevue> {
  List<CarteRevue>? _cartes;
  HoraireSeance? _horaire;
  var _filtre = FiltreRevue.toutes;

  @override
  void initState() {
    super.initState();
    widget.depot.cartesRevues(jour: widget.jour, coursId: widget.coursId).then((cartes) {
      if (mounted) setState(() => _cartes = cartes);
    });
    widget.depot.horaire(jour: widget.jour, coursId: widget.coursId).then((horaire) {
      if (mounted) setState(() => _horaire = horaire);
    });
  }

  void _ouvrir(List<CarteRevue> visibles, int index) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => EcranCarteRevue(
        jour: widget.jour,
        nomCours: widget.nomCours,
        toutes: _cartes!,
        cartes: visibles,
        index: index,
        filtre: _filtre,
        ajouterMot: widget.ajouterMot,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final cartes = _cartes;
    final visibles = cartes?.where(_filtre.garde).toList() ?? const <CarteRevue>[];
    return Scaffold(
      appBar: _barre(widget.jour, widget.nomCours, _horaire),
      backgroundColor: CouleursStrata.grisClair,
      body: cartes == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                KeyedSubtree(
                  key: const ValueKey('bandeau-revue'),
                  child: BandeauAvancement(
                    haut: 4,
                    grand: '${cartes.length}',
                    petit: cartes.length > 1 ? 'cartes révisées' : 'carte révisée',
                    decompte: _decompte(cartes),
                    lecture: '${cartes.length} cartes révisées, ${_decompte(cartes).replaceAll(' · ', ', ')}',
                    barre: BarreSeance(resultats: [for (final c in cartes) c.juste], total: cartes.length),
                  ),
                ),
                Expanded(
                  child: Stack(
                    children: [
                      const Positioned.fill(child: FiligraneFond()),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          RangeeFiltres(
                            filtres: [
                              for (final f in FiltreRevue.values)
                                BoutonFiltre(
                                  cle: 'filtre-${f.name}',
                                  icone: f.icone,
                                  nom: f.nom,
                                  nombre: cartes.where(f.garde).length,
                                  actif: f == _filtre,
                                  choisir: () => setState(() => _filtre = f),
                                ),
                            ],
                          ),
                          Expanded(
                            child: visibles.isEmpty
                                ? _Vide(filtre: _filtre)
                                : ListView.separated(
                                    key: const ValueKey('liste-revue'),
                                    padding: EdgeInsets.fromLTRB(
                                      12,
                                      4,
                                      12,
                                      24 + MediaQuery.viewPaddingOf(context).bottom,
                                    ),
                                    itemCount: visibles.length,
                                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                                    itemBuilder: (_, i) =>
                                        LigneCarteRevue(carte: visibles[i], ouvrir: () => _ouvrir(visibles, i)),
                                  ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

/// Un filtre sans carte (CA-6) : « Aucune carte fausse dans cette séance », avec l'icône du filtre.
class _Vide extends StatelessWidget {
  const _Vide({required this.filtre});
  final FiltreRevue filtre;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(32, 0, 32, 60),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(filtre.icone, size: 40, color: CouleursStrata.marine),
          const SizedBox(height: 8),
          Text(
            switch (filtre) {
              FiltreRevue.fausses => 'Aucune carte fausse dans cette séance',
              FiltreRevue.justes => 'Aucune carte juste dans cette séance',
              FiltreRevue.toutes => 'Aucune carte dans cette séance',
            },
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 20, color: CouleursStrata.marine),
          ),
        ],
      ),
    ),
  );
}

/// Une carte de la séance revue (CA-3) : le cadre des lignes de l'écran 9, avec son rang, son verdict à droite et,
/// sous la question, la réponse choisie (QCM) ou le niveau donné (question ouverte).
class LigneCarteRevue extends StatelessWidget {
  const LigneCarteRevue({super.key, required this.carte, required this.ouvrir});
  final CarteRevue carte;
  final VoidCallback ouvrir;

  @override
  Widget build(BuildContext context) {
    final c = carte.carte;
    final (_, palier, _) = paliersCarte[c.palier]!;
    final reponse = c.ouverte
        ? 'Votre niveau : ${niveaux[carte.etoiles - 1].$1}'
        : 'Votre réponse : ${carte.choix ?? ''}';
    final type = typeDeCarte(c.type, qcm: c.qcm, deDocument: c.deDocument).$2;
    return CadreLigneCarte(
      key: ValueKey('ligne-revue-${carte.rang}'),
      rang: carte.rang,
      qcm: c.qcm,
      type: c.type,
      deDocument: c.deDocument,
      palier: c.palier,
      question: c.question,
      droite: EtiquetteVerdict(juste: carte.juste),
      dessous: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              c.qcm
                  ? Icons.radio_button_checked
                  : c.aReconstruire
                  ? Icons.reorder
                  : c.aVoixHaute
                  ? Icons.mic_none
                  : c.saisie
                  ? Icons.edit
                  : Icons.star_outline,
              size: 16,
              color: CouleursStrata.marine,
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              reponse,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, height: 18 / 13, color: CouleursStrata.grisFonce),
            ),
          ),
        ],
      ),
      lecture:
          'Carte ${carte.rang}, ${c.qcm ? type : type.toLowerCase()}, ${palier.toLowerCase()}, '
          '${carte.juste ? 'juste' : 'fausse'}, ${reponse[0].toLowerCase()}${reponse.substring(1)}. ${c.question}',
      ouvrir: ouvrir,
    );
  }
}

/// Une carte revue (CA-4, CA-5) : la carte de la séance après la réponse, en lecture, son verdict en haut à droite ;
/// « Précédente » et « Suivante » parcourent les [cartes] du filtre choisi.
class EcranCarteRevue extends StatefulWidget {
  const EcranCarteRevue({
    super.key,
    required this.jour,
    required this.nomCours,
    required this.toutes,
    required this.cartes,
    required this.index,
    required this.filtre,
    this.ajouterMot,
  });

  /// « Ajouter aux mots » (US-79) ; null hors d'un cours de langue.
  final AjouterMot? ajouterMot;

  final DateTime jour;
  final String nomCours;

  /// Toutes les cartes de la séance, pour la barre et le décompte du bandeau.
  final List<CarteRevue> toutes;

  /// Les cartes du filtre choisi, que « Précédente » et « Suivante » parcourent.
  final List<CarteRevue> cartes;
  final int index;
  final FiltreRevue filtre;

  @override
  State<EcranCarteRevue> createState() => _EtatCarteRevue();
}

class _EtatCarteRevue extends State<EcranCarteRevue> {
  late var _index = widget.index;
  var _sectionOuverte = false;

  void _aller(int pas) => setState(() {
    _index += pas;
    _sectionOuverte = false;
  });

  @override
  Widget build(BuildContext context) {
    final revue = widget.cartes[_index];
    final carte = revue.carte;
    // « Carte 4 sur 18 », ou « Fausse 1 sur 2 » dans le filtre « Fausses » (CA-5).
    final mot = switch (widget.filtre) {
      FiltreRevue.toutes => 'Carte',
      FiltreRevue.fausses => 'Fausse',
      FiltreRevue.justes => 'Juste',
    };
    final total = widget.cartes.length;
    final premiere = _index == 0;
    final derniere = _index + 1 >= total;
    return Scaffold(
      appBar: _barre(widget.jour, widget.nomCours),
      backgroundColor: CouleursStrata.grisClair,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BandeauAvancement(
            haut: 4,
            grand: '$mot ${_index + 1}',
            petit: 'sur $total',
            decompte: _decompte(widget.toutes),
            lecture: '$mot ${_index + 1} sur $total',
            barre: BarreSeance(resultats: [for (final c in widget.toutes) c.juste], total: widget.toutes.length),
          ),
          Expanded(
            child: SingleChildScrollView(
              key: ValueKey('defilement-revue-${revue.rang}'),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  VueCarteSeance(
                    carte: carte,
                    choix: carte.ouverte ? null : revue.choix,
                    juste: revue.juste,
                    explication: revue.juste ? null : revue.explication,
                    repondu: true,
                    verdict: EtiquetteVerdict(juste: revue.juste),
                    niveau: carte.ouverte ? revue.etoiles : null,
                    ajouterAuxMots: selectionVersMots(context, widget.ajouterMot),
                    toutSelectionnable: true,
                  ),
                  if (carte.section case final section?) ...[
                    const SizedBox(height: 10),
                    VueSection(
                      section: section,
                      ouverte: _sectionOuverte,
                      basculer: () => setState(() => _sectionOuverte = !_sectionOuverte),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: CouleursStrata.fond,
          border: Border(top: BorderSide(color: CouleursStrata.filet)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 76,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                    onPressed: premiere ? null : () => _aller(-1),
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('Précédente'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                      onPressed: derniere ? null : () => _aller(1),
                      icon: const Icon(Icons.arrow_forward),
                      label: const Text('Suivante'),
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
