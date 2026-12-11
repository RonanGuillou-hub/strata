import 'dart:async';
import 'dart:math' show max;

import 'navigation.dart';

import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../configuration.dart' show seuilDeblocage;
import '../donnees/depot_cours.dart';
import '../donnees/depot_modules.dart';
import '../donnees/depot_mots.dart';
import '../donnees/langues.dart';
import '../donnees/depot_parametres.dart';
import '../theme/couleurs_strata.dart';
import '../theme/theme_strata.dart';
import '../donnees/depot_ressources.dart';
import '../regles/generateur.dart';
import 'archivage.dart';
import 'bandeau.dart';
import 'carte_du_jour.dart' show FiligraneFond, vertBarre;
import 'fiche_module.dart';
import 'mots.dart';
import 'notification.dart';
import 'selecteur_fichier.dart';
import 'titre_barre.dart';
import 'signalement.dart';

/// L'assistant d'ajout de module ouvert hors de la liste, depuis la fiche du cours (US-38 CA-4, CA-5) : fermé sur la
/// fiche du module (génération lancée, module validé), celle-ci s'ouvre ensuite, comme depuis la liste (US-24 CA-5,
/// CA-6) ; son retour ramène à l'écran d'où l'on vient.
Future<void> lancerAssistantModule(
  BuildContext context, {
  required int coursId,
  required DepotModules depotModules,
  Generateur? generateur,
  Future<void> Function()? parametres,
}) async {
  final sortie = await Navigator.of(context).push(
    MaterialPageRoute<SortieAssistant>(
      builder: (_) => EcranAssistantModule(
        coursId: coursId,
        depotModules: depotModules,
        depotRessources: DepotRessources(depotModules.base),
        generateur: generateur,
        parametres: parametres,
      ),
    ),
  );
  if (sortie == null || !context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => EcranFicheModule(
        module: sortie.module,
        depotModules: depotModules,
        depotRessources: DepotRessources(depotModules.base),
        generateur: generateur,
        parametres: parametres,
        annonce: sortie.annonce,
      ),
    ),
  );
}

/// Écran 2, Modules du cours : les modules dans l'ordre d'étude (US-02, EF-02), selon la maquette validée
/// le 24 novembre 2026. La rétention de chaque module (EF-21) viendra avec la story qui la calcule.
class EcranModulesDuCours extends StatefulWidget {
  const EcranModulesDuCours({
    super.key,
    required this.cours,
    required this.depotModules,
    this.generateur,
    this.parametres,
    this.depotParametres,
    this.choisir = choisirAvecAndroid,
    this.lire = lireEnArrierePlan,
  });

  final Cours cours;
  final DepotModules depotModules;

  /// Sélecteur et lecture des fichiers, passés à la fiche et à l'assistant ; doublures dans les tests d'écran.
  final ChoisirFichier choisir;
  final LireFichier lire;

  /// Génération des cartes (US-05) ; absent dans les tests qui ne s'en servent pas.
  final Generateur? generateur;

  /// Ouvre les Paramètres (clé d'accès absente ou refusée, US-05 CA-6).
  final Future<void> Function()? parametres;

  /// Garde le choix du bandeau réduit ou déplié, le même que sur l'accueil (US-29 CA-3, US-18 CA-6).
  final DepotParametres? depotParametres;

  @override
  State<EcranModulesDuCours> createState() => _EtatModulesDuCours();
}

class _EtatModulesDuCours extends State<EcranModulesDuCours> {
  List<Module>? _modules;
  var _archives = const <Module>[];
  var _bandeauReduit = false;

  /// Générations suivies, pour redessiner la ligne quand l'une commence ou finit (US-05 CA-11).
  final _suivis = <Listenable>{};

  @override
  void initState() {
    super.initState();
    _charger();
    widget.depotParametres?.bandeauReduit().then((reduit) {
      if (mounted) setState(() => _bandeauReduit = reduit);
    });
  }

  /// Un appui sur le bandeau le réduit ou le déplie ; le choix est gardé, d'une ouverture à l'autre (US-29 CA-3).
  void _basculerBandeau() {
    setState(() => _bandeauReduit = !_bandeauReduit);
    widget.depotParametres?.reglerBandeau(reduit: _bandeauReduit);
  }

  @override
  void dispose() {
    for (final s in _suivis) {
      s.removeListener(_charger);
    }
    super.dispose();
  }

  Future<void> _charger() async {
    final modules = await widget.depotModules.lister(widget.cours.id);
    final archives = await widget.depotModules.listerArchives(widget.cours.id);
    if (!mounted) return;
    _archives = archives;
    final generateur = widget.generateur;
    if (generateur != null) {
      for (final m in modules) {
        final suivi = generateur.suivre(m.id);
        if (_suivis.add(suivi)) suivi.addListener(_charger);
      }
    }
    setState(() => _modules = modules);
  }

  /// « + » ouvre l'assistant de création à l'étape 1, le nom (US-24 CA-1) ; il remplace la fenêtre
  /// « Nouveau module » d'US-02.
  Future<void> _ajouter() async {
    final sortie = await Navigator.of(context).push(
      MaterialPageRoute<SortieAssistant>(
        builder: (_) => EcranAssistantModule(
          coursId: widget.cours.id,
          depotModules: widget.depotModules,
          depotRessources: DepotRessources(widget.depotModules.base),
          generateur: widget.generateur,
          parametres: widget.parametres,
          choisir: widget.choisir,
          lire: widget.lire,
        ),
      ),
    );
    await _charger();
    // Fermé aux étapes 3 et 4, ou après la validation : la fiche du module prend le relais (US-24 CA-5, CA-6).
    if (sortie != null && mounted) await _ouvrir(sortie.module, annonce: sortie.annonce);
  }

  Future<void> _ouvrir(Module module, {String? annonce}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EcranFicheModule(
          module: module,
          depotModules: widget.depotModules,
          depotRessources: DepotRessources(widget.depotModules.base),
          generateur: widget.generateur,
          parametres: widget.parametres,
          choisir: widget.choisir,
          lire: widget.lire,
          annonce: annonce,
        ),
      ),
    );
    await _charger();
  }

  /// « ⋮ » d'un module : son volet, « Modifier », « Débloquer » ou « Bloquer » (US-47), « Archiver » (US-32 CA-1,
  /// CA-2).
  Future<void> _plusActions(Module module) async {
    final cours = widget.cours;
    final action = await ouvrirVoletModule(
      context,
      module,
      ajouterMots: cours.deLangue && module.etatPreparation != EtatPreparation.genere,
    );
    if (!mounted) return;
    switch (action) {
      case ActionVolet.modifier:
        await _ouvrir(module);
      case ActionVolet.debloquer:
        await _choisirALaMain(widget.depotModules.debloquerALaMain(module.id), 'Module débloqué', Icons.lock_open);
      case ActionVolet.bloquer:
        await _choisirALaMain(widget.depotModules.bloquerALaMain(module.id), 'Module bloqué', Icons.lock_outline);
      case ActionVolet.archiver:
        await _archiver(module);
      case ActionVolet.ajouterMots:
        await _ajouterMots(module);
      case ActionVolet.reactiver || null:
        break;
    }
  }

  /// « Ajouter des mots » du volet d'un module (US-50 CA-1) : son écran « Mots » ; une génération lancée de là se suit
  /// sur la fiche du module, comme depuis le volet du cours.
  Future<void> _ajouterMots(Module module) async {
    int? lance;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EcranMots(
          moduleId: module.id,
          nomModule: module.nom,
          nomCours: widget.cours.nom,
          langue: nomLangue(widget.cours.langueApprise!),
          depot: DepotMots(widget.depotModules.base),
          generateur: widget.generateur,
          lance: (id) => lance = id,
        ),
      ),
    );
    if (!mounted) return;
    if (lance != null) {
      await _ouvrir(module);
    } else {
      await _charger();
    }
  }

  /// Débloque ou bloque un module à la main (US-47 CA-3) : aussitôt, sans confirmation, le volet ayant dit ce qui
  /// change ; la notification propose « Annuler », qui remet l'état d'avant (CA-9).
  Future<void> _choisirALaMain(Future<ChoixManuel> choix, String annonce, IconData icone) async {
    final fait = await choix;
    await _charger();
    if (!mounted) return;
    signaler(
      context,
      annonce,
      icone: icone,
      action: ActionNotification(
        libelle: 'Annuler',
        icone: Icons.undo,
        faire: () async {
          await widget.depotModules.annulerChoix(fait);
          await _charger();
        },
      ),
    );
  }

  /// Archive un module après confirmation (CA-2, CA-3) ; la notification propose « Annuler », qui le réactive.
  Future<void> _archiver(Module module) async {
    final oui = await demanderArchivage(
      context,
      nom: module.nom,
      explication:
          'Le module sort de la liste, des séances et de la progression. Ses cartes et leur mémoire sont gardées : '
          'vous pourrez le réactiver.',
    );
    if (!oui) return;
    await widget.depotModules.archiver(module.id);
    await _charger();
    if (!mounted) return;
    signaler(
      context,
      'Module archivé',
      icone: Icons.inventory_2_outlined,
      action: ActionNotification(
        libelle: 'Annuler',
        icone: Icons.undo,
        faire: () => _reactiver(module, annoncer: false),
      ),
    );
  }

  /// « ⋮ » d'un module archivé : « Réactiver » (CA-6, CA-7).
  Future<void> _plusActionsArchive(Module module) async {
    if (await ouvrirVoletModule(context, module, archive: true) == ActionVolet.reactiver) await _reactiver(module);
  }

  Future<void> _reactiver(Module module, {bool annoncer = true}) async {
    await widget.depotModules.reactiver(module.id);
    await _charger();
    if (annoncer && mounted) signaler(context, 'Module réactivé', icone: Icons.unarchive_outlined);
  }

  Future<void> _deplacer(Module module, int place) async {
    // Affichage immédiat, puis enregistrement ; en cas de refus, on recharge l'ordre enregistré.
    setState(() {
      _modules!
        ..remove(module)
        ..insert(place, module);
    });
    try {
      await widget.depotModules.deplacer(module.id, place);
    } on PlaceInterdite catch (refus) {
      if (mounted) signaler(context, refus.toString(), nature: NatureNotification.avertissement);
    }
    await _charger();
  }

  @override
  Widget build(BuildContext context) => VueModulesDuCours(
    titre: widget.cours.nom,
    bandeauReduit: _bandeauReduit,
    basculerBandeau: _basculerBandeau,
    modules: _modules,
    ajouter: _ajouter,
    ouvrir: _ouvrir,
    deplacer: _deplacer,
    archives: _archives,
    plusActions: _plusActions,
    plusActionsArchive: _plusActionsArchive,
    enGeneration: {
      for (final m in _modules ?? const <Module>[])
        if (widget.generateur?.enCours(m.id) ?? false) m.id,
    },
    causesEchec: {for (final m in _modules ?? const <Module>[]) m.id: ?widget.generateur?.causeEchec(m.id)},
  );
}

/// Ce que montre l'écran, sans accès à la base (sert aussi aux aperçus). [modules] vaut null pendant le chargement.
///
/// Glisser-déposer fait main (demande de l'utilisateur, 25/11) : la carte déplacée, en marine, suit le doigt ;
/// une ligne marine montre où elle tombera, et n'apparaît qu'aux places permises (US-02 CA-3).
class VueModulesDuCours extends StatefulWidget {
  const VueModulesDuCours({
    super.key,
    required this.titre,
    required this.modules,
    required this.ajouter,
    required this.ouvrir,
    required this.deplacer,
    this.enGeneration = const {},
    this.causesEchec = const {},
    this.bandeauReduit = false,
    this.basculerBandeau,
    this.archives = const [],
    this.plusActions,
    this.plusActionsArchive,
  });

  final String titre;

  /// Les modules archivés du cours, que montrent les filtres « Tous » et « Archivés » (US-32 CA-6).
  final List<Module> archives;

  /// « ⋮ » d'un module : son volet (US-32 CA-1) ; d'un module archivé : « Réactiver » (CA-6).
  final void Function(Module)? plusActions;
  final void Function(Module)? plusActionsArchive;

  /// Le bandeau est réduit, au choix de l'apprenant ; [basculerBandeau] change ce choix. Sans lui (aperçus,
  /// tests de la vue), l'écran le garde le temps de son affichage.
  final bool bandeauReduit;
  final VoidCallback? basculerBandeau;

  /// Cause connue du dernier échec de génération, par module (maquette de la ligne de module, cas 4).
  final Map<int, CauseEchec> causesEchec;

  /// Modules dont les cartes sont en cours de génération (US-05 CA-11).
  final Set<int> enGeneration;
  final List<Module>? modules;
  final VoidCallback ajouter;
  final void Function(Module) ouvrir;
  final void Function(Module module, int place) deplacer;

  @override
  State<VueModulesDuCours> createState() => _EtatVueModulesDuCours();
}

class _EtatVueModulesDuCours extends State<VueModulesDuCours> {
  final _cles = <int, GlobalKey>{};
  final _cleListe = GlobalKey();
  final _defilement = ScrollController();

  /// Module en cours de glissement, et hauteur de sa ligne.
  Module? _glisse;
  double _hauteur = 0;

  /// Où tomberait le module : avant la ligne d'indice [_cible] (= nombre de lignes : après la dernière).
  /// Null si la place visée n'est pas permise, ou ne change rien.
  int? _cible;

  /// Milieu vertical de la carte déplacée, sur l'écran ; et vitesse du défilement automatique près des bords.
  double? _milieu;
  Timer? _minuterie;
  double _vitesse = 0;

  /// Le bandeau réduit d'un appui (US-29 CA-3, comme sur l'accueil), ou parce qu'on a fait remonter la liste.
  var _reduit = false;

  /// Le filtre en tête de liste : tous, actifs, archivés ; « Actifs » à l'ouverture (US-32 CA-6).
  var _filtre = FiltreArchive.actifs;
  var _remonte = false;

  @override
  void initState() {
    super.initState();
    _defilement.addListener(() {
      final remonte = _defilement.offset > 24;
      if (remonte != _remonte) setState(() => _remonte = remonte);
    });
  }

  @override
  void dispose() {
    _minuterie?.cancel();
    _defilement.dispose();
    super.dispose();
  }

  void _commencer(Module module) => setState(() {
    _glisse = module;
    _cible = null;
  });

  void _finir() {
    _minuterie?.cancel();
    _minuterie = null;
    _vitesse = 0;
    _milieu = null;
    if (mounted) {
      setState(() {
        _glisse = null;
        _cible = null;
      });
    }
  }

  void _deposer(Module module) {
    final liste = widget.modules!;
    final cible = _cible;
    if (cible == null) return;
    final ancienne = liste.indexOf(module);
    widget.deplacer(module, cible > ancienne ? cible - 1 : cible);
  }

  /// Cherche la place visée par la carte déplacée, d'après son milieu [y] sur l'écran.
  void _viser(double y) {
    _milieu = y;
    final liste = widget.modules!;
    final glisse = _glisse;
    if (glisse == null) return;
    var k = liste.length;
    for (final (i, m) in liste.indexed) {
      final boite = _cles[m.id]?.currentContext?.findRenderObject() as RenderBox?;
      if (boite == null || !boite.attached) continue;
      if (y < boite.localToGlobal(Offset(0, boite.size.height / 2)).dy) {
        k = i;
        break;
      }
    }
    final ancienne = liste.indexOf(glisse);
    final place = k > ancienne ? k - 1 : k;
    final figes = liste.where((m) => !m.modifiable).length;
    final cible = place == ancienne || place < figes ? null : k;
    if (cible != _cible) setState(() => _cible = cible);
  }

  /// Fait défiler la liste quand le doigt approche du haut ou du bas.
  void _suivreDoigt(Offset doigt) {
    final boite = _cleListe.currentContext?.findRenderObject() as RenderBox?;
    if (boite == null) return;
    final haut = boite.localToGlobal(Offset.zero).dy;
    final bas = haut + boite.size.height;
    const zone = 64.0;
    _vitesse = doigt.dy < haut + zone ? -10 : (doigt.dy > bas - zone ? 10 : 0);
    if (_vitesse == 0) {
      _minuterie?.cancel();
      _minuterie = null;
    } else {
      _minuterie ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
        if (!_defilement.hasClients) return;
        final position = _defilement.position;
        final suivant = (position.pixels + _vitesse).clamp(position.minScrollExtent, position.maxScrollExtent);
        if (suivant == position.pixels) return;
        _defilement.jumpTo(suivant);
        if (_milieu != null) _viser(_milieu!);
      });
    }
  }

  Widget _poignee(Module module, GlobalKey cle, Widget icone) => Draggable<Module>(
    data: module,
    axis: Axis.vertical,
    // La carte déplacée garde, sous le doigt, la position de la ligne qu'elle quitte.
    dragAnchorStrategy: (_, _, doigt) {
      final boite = cle.currentContext!.findRenderObject()! as RenderBox;
      _hauteur = boite.size.height;
      return boite.globalToLocal(doigt);
    },
    feedback: _CarteEnVol(module: module, cle: cle),
    onDragStarted: () => _commencer(module),
    onDragUpdate: (details) => _suivreDoigt(details.globalPosition),
    onDragEnd: (_) => _finir(),
    onDraggableCanceled: (_, _) => _finir(),
    child: icone,
  );

  @override
  Widget build(BuildContext context) {
    final liste = widget.modules;
    final actifs = liste != null && _filtre.montreActifs ? liste : const <Module>[];
    final archives = _filtre.montreArchives ? widget.archives : const <Module>[];
    return Scaffold(
      // Le même fond que l'onglet Cours (remarque de l'utilisateur, 10/12).
      backgroundColor: CouleursStrata.grisClair,
      // Le nom du cours et, dessous, ses modules et ses cartes (US-29 CA-1).
      appBar: AppBar(
        leading: const RetourEtAccueil(),
        leadingWidth: largeurRetourEtAccueil,
        title: TitreBarre(
          widget.titre,
          sousTitre: liste == null ? null : resumeModulesCartes(liste),
          cleSousTitre: const ValueKey('resume-cours'),
        ),
        actions: const [BoutonSignaler()],
      ),
      body: liste == null
          ? const SizedBox.shrink()
          : Column(
              children: [
                Bandeau(
                  tuiles: tuilesModules(liste),
                  reduit: (widget.basculerBandeau == null ? _reduit : widget.bandeauReduit) || _remonte,
                  basculer: widget.basculerBandeau ?? () => setState(() => _reduit = !_reduit),
                ),
                FiltresArchive(
                  filtre: _filtre,
                  actifs: liste.length,
                  archives: widget.archives.length,
                  choisir: (f) => setState(() => _filtre = f),
                ),
                Expanded(
                  child: Stack(
                    children: [
                      const Positioned.fill(child: FiligraneFond()),
                      DragTarget<Module>(
                        onWillAcceptWithDetails: (_) => true,
                        onMove: (details) => _viser(details.offset.dy + _hauteur / 2),
                        onLeave: (_) => setState(() => _cible = null),
                        onAcceptWithDetails: (details) => _deposer(details.data),
                        builder: (context, _, _) => ListView.builder(
                          key: _cleListe,
                          controller: _defilement,
                          // Marge du bas : le dernier module reste visible au-dessus du bouton « + ».
                          padding: EdgeInsets.fromLTRB(12, 8, 12, 96 + MediaQuery.viewPaddingOf(context).bottom),
                          itemCount: max(1, actifs.length + archives.length),
                          itemBuilder: (context, i) {
                            if (actifs.isEmpty && archives.isEmpty) {
                              return VideFiltre(
                                _filtre == FiltreArchive.archives ? 'Aucun module archivé' : 'Aucun module',
                              );
                            }
                            // Les modules actifs, puis les archivés, en retrait (US-32 CA-6).
                            if (i >= actifs.length) {
                              final archive = archives[i - actifs.length];
                              final reactiver = widget.plusActionsArchive;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: LigneModule(
                                  key: ValueKey('archive-${archive.id}'),
                                  module: archive,
                                  archive: true,
                                  ouvrir: () => reactiver?.call(archive),
                                  plusActions: reactiver == null ? null : () => reactiver(archive),
                                ),
                              );
                            }
                            final module = liste[i];
                            final cle = _cles.putIfAbsent(module.id, GlobalKey.new);
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Opacity(
                                    opacity: _glisse?.id == module.id ? 0.4 : 1,
                                    child: LigneModule(
                                      key: cle,
                                      module: module,
                                      ouvrir: () => widget.ouvrir(module),
                                      poignee: (icone) => _poignee(module, cle, icone),
                                      enGeneration: widget.enGeneration.contains(module.id),
                                      causeEchec: widget.causesEchec[module.id],
                                      plusActions: widget.plusActions == null
                                          ? null
                                          : () => widget.plusActions!(module),
                                    ),
                                  ),
                                  if (_cible == i) const Positioned(top: -9, left: 0, right: 0, child: LigneDeDepot()),
                                  if (_cible == liste.length && i == liste.length - 1)
                                    const Positioned(bottom: -9, left: 0, right: 0, child: LigneDeDepot()),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: widget.ajouter,
        tooltip: 'Ajouter un module',
        child: const Icon(Icons.add),
      ),
    );
  }
}

/// « 6 modules · 124 cartes » : les cartes de tous les modules, à vérifier ou acceptées (US-29 CA-1).
String resumeModulesCartes(Iterable<Module> liste) {
  final cartes = liste.fold<int>(0, (n, m) => n + m.nbCartes);
  String n(int nb, String mot) => '$nb ${nb > 1 ? '${mot}s' : mot}';
  return '${n(liste.length, 'module')} · ${n(cartes, 'carte')}';
}

/// Les trois tuiles de l'en-tête, les mêmes que sur l'accueil (US-29 CA-2, maquette des cartes vues, cas E-A) ; elles
/// servent aussi à l'onglet Cours, pour tous les cours, avec [cartesDuJour] (US-30 CA-4) :
/// les cartes à réviser aujourd'hui, les modules débloqués sur le total (un module maîtrisé ou à consolider
/// compte comme débloqué, cadenas ouvert), les modules maîtrisés.
List<TuileBandeau> tuilesModules(Iterable<Module> liste, {int? cartesDuJour}) {
  final cartes = cartesDuJour ?? liste.fold<int>(0, (n, m) => n + m.cartesDuJour);
  final debloques = liste
      .where(
        (m) =>
            m.etatPreparation == EtatPreparation.valide && !m.sansCarte && m.etatProgression != EtatProgression.bloque,
      )
      .length;
  final maitrises = liste.where((m) => m.etatProgression == EtatProgression.maitrise).length;
  final libelleCartes = cartes > 1 ? 'cartes à réviser aujourd’hui' : 'carte à réviser aujourd’hui';
  final libelleDebloques = debloques > 1 ? 'modules débloqués' : 'module débloqué';
  final libelleMaitrises = maitrises > 1 ? 'modules maîtrisés' : 'module maîtrisé';
  return [
    TuileBandeau(
      icone: pastille(CouleursStrata.ambre, Icons.style),
      chiffre: '$cartes',
      libelle: libelleCartes,
      phrase: '$cartes $libelleCartes',
    ),
    TuileBandeau(
      icone: pastille(vertBarre, Icons.lock_open),
      chiffre: '$debloques/${liste.length}',
      libelle: libelleDebloques,
      phrase: '$debloques $libelleDebloques sur ${liste.length}',
    ),
    TuileBandeau(
      icone: pastille(vertBarre, Icons.emoji_events),
      chiffre: '$maitrises',
      libelle: libelleMaitrises,
      phrase: '$maitrises $libelleMaitrises',
    ),
  ];
}

/// Un cours de l'onglet Cours, sous la forme d'une ligne de module (US-30 CA-1 à CA-3, maquette de l'onglet Cours,
/// variante A) : bande verte dès qu'un module est validé, grise sinon ; nom en gras ; compteurs à icônes (modules,
/// cartes) ; ce qu'il reste à faire ; la coupe quand tous ses modules validés sont maîtrisés ; en bas, la jauge du
/// cours en deux verts. Le lecteur d'écran la dit en une phrase (CA-5).
class LigneCours extends StatelessWidget {
  const LigneCours({
    super.key,
    required this.nom,
    required this.modules,
    required this.cartesDuJour,
    required this.ouvrir,
    this.plusActions,
  });
  final String nom;
  final List<Module> modules;
  final int cartesDuJour;
  final VoidCallback? ouvrir;

  /// « ⋮ » en haut à droite de la ligne : le volet du cours (US-25 CA-1). Absent, pas de bouton.
  final VoidCallback? plusActions;

  @override
  Widget build(BuildContext context) {
    String n(int nb, String mot) => nb > 1 ? '$nb ${mot}s' : '$nb $mot';
    final valides = [
      for (final m in modules)
        if (m.etatPreparation == EtatPreparation.valide && !m.sansCarte) m,
    ];
    final retention = Retention.somme([for (final m in valides) m.retention]);
    final cartes = modules.fold<int>(0, (s, m) => s + m.nbCartes);
    final maitrise = valides.isNotEmpty && valides.every((m) => m.etatProgression == EtatProgression.maitrise);
    final (Widget info, String reste) = switch (modules) {
      [] => (const _TexteGris('Aucun module'), 'aucun module'),
      _ when cartesDuJour > 0 => (
        _Etiquette(
          texte: '$cartesDuJour à réviser aujourd’hui',
          fond: CouleursStrata.ambre,
          encre: CouleursStrata.marine,
        ),
        '$cartesDuJour à réviser aujourd’hui',
      ),
      _ when retention.mesurable => (const _TexteGris('À jour'), 'à jour'),
      _ => (const _TexteGris('En préparation'), 'en préparation'),
    };
    final phrase = [
      nom,
      n(modules.length, 'module'),
      if (cartes > 0) n(cartes, 'carte'),
      reste,
      if (maitrise) 'maîtrisé',
      if (retention.mesurable) 'rétention ${retention.pourcentage} %, cartes vues ${retention.pourcentageVues} %',
    ].join(', ');
    final style = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(fontWeight: FontWeight.w700, height: 1, color: CouleursStrata.texte);
    Widget compteur(String cle, IconData icone, int nombre) => Row(
      key: ValueKey(cle),
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icone, size: 18, color: CouleursStrata.marine),
        const SizedBox(width: 4),
        Text('$nombre', style: style),
      ],
    );
    // Avec « ⋮ », la colonne de droite est réservée au bouton, en haut ; la coupe descend en bas (US-25 CA-1).
    final actions = plusActions;
    final ligne = Semantics(
      container: true,
      button: ouvrir != null,
      label: phrase,
      excludeSemantics: true,
      child: InkWell(
        onTap: ouvrir,
        child: Stack(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    key: const ValueKey('bande'),
                    width: 8,
                    color: valides.isNotEmpty ? CouleursStrata.vertVif : CouleursStrata.grisMoyen,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nom,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: CouleursStrata.texte,
                              fontSize: 19,
                              height: 1.25,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              compteur('modules', Icons.view_module_outlined, modules.length),
                              if (cartes > 0) ...[
                                const SizedBox(width: 12),
                                compteur('cartes', Icons.style_outlined, cartes),
                              ],
                              const SizedBox(width: 12),
                              Flexible(child: info),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  // La coupe d'un cours maîtrisé, centrée ; avec « ⋮ », juste à sa gauche, à la même hauteur (US-47
                  // CA-10).
                  if (maitrise)
                    SizedBox(
                      width: actions != null ? 36 : 44,
                      child: const Center(
                        child: Icon(
                          Icons.emoji_events_outlined,
                          key: ValueKey('etat'),
                          size: 28,
                          color: CouleursStrata.marine,
                        ),
                      ),
                    ),
                  if (actions != null)
                    Center(
                      child: IconButton(
                        key: const ValueKey('plus-actions'),
                        tooltip: 'Plus d’actions pour $nom',
                        icon: const Icon(Icons.more_vert, color: CouleursStrata.marine),
                        onPressed: actions,
                      ),
                    ),
                  SizedBox(width: actions != null ? 0 : (maitrise ? 6 : 12)),
                ],
              ),
            ),
            if (retention.mesurable)
              Positioned(
                left: 8,
                right: 0,
                bottom: 0,
                child: JaugeRetention(
                  key: const ValueKey('jauge-retention'),
                  retention: retention,
                  seuil: modules.firstOrNull?.seuilDeblocage ?? seuilDeblocage,
                ),
              ),
          ],
        ),
      ),
    );
    return Card(margin: EdgeInsets.zero, clipBehavior: Clip.antiAlias, child: ligne);
  }
}

/// Opacité d'un module validé mais bloqué (US-29 CA-5).
const opaciteModuleBloque = .6;

/// La ligne marine qui montre où tombera le module déplacé.
class LigneDeDepot extends StatelessWidget {
  const LigneDeDepot({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    key: const ValueKey('depot'),
    height: 10,
    child: Row(
      children: [
        Container(
          width: 10,
          decoration: const BoxDecoration(color: CouleursStrata.marine, shape: BoxShape.circle),
        ),
        Expanded(child: Container(height: 3, color: CouleursStrata.marine)),
      ],
    ),
  );
}

/// La carte qui suit le doigt : la ligne du module, en marine transparente, légèrement inclinée.
class _CarteEnVol extends StatelessWidget {
  const _CarteEnVol({required this.module, required this.cle});

  final Module module;
  final GlobalKey cle;

  @override
  Widget build(BuildContext context) {
    final largeur = (cle.currentContext?.findRenderObject() as RenderBox?)?.size.width ?? 320;
    return SizedBox(
      width: largeur,
      // Transparente, pour laisser voir la ligne de dépôt qu'elle survole (demande de l'utilisateur, 25/11).
      child: Opacity(
        key: const ValueKey('transparence'),
        opacity: 0.7,
        child: Transform.rotate(
          angle: -0.03,
          child: LigneModule(key: const ValueKey('vol'), module: module, ouvrir: () {}, enVol: true),
        ),
      ),
    );
  }
}

/// Couleur de la bande de gauche : l'état de préparation.
Color couleurPreparation(EtatPreparation etat) => switch (etat) {
  EtatPreparation.enPreparation => CouleursStrata.grisMoyen,
  EtatPreparation.genere => CouleursStrata.ambre,
  EtatPreparation.valide => CouleursStrata.vertVif,
};

/// Une ligne de la liste : bande de préparation, poignée (module en préparation) ou icône de progression,
/// nom et nombre de cartes (en préparation : ressources, sections et icône `edit_note` à droite) ; pas de flèche,
/// toute la ligne s'ouvre. [poignee] rend la poignée déplaçable ; [enVol] : la carte
/// qui suit le doigt pendant un glissement, en marine.
class LigneModule extends StatelessWidget {
  const LigneModule({
    super.key,
    required this.module,
    required this.ouvrir,
    this.poignee,
    this.enVol = false,
    this.enGeneration = false,
    this.causeEchec,
    this.plusActions,
    this.archive = false,
  });

  final Module module;
  final VoidCallback ouvrir;

  /// « ⋮ » à droite de la ligne : le volet du module (US-32 CA-1), comme celui d'un cours ; l'icône d'état est à
  /// sa gauche, à la même hauteur (US-47 CA-10). Absent, pas de bouton.
  final VoidCallback? plusActions;

  /// Module archivé, montré par les filtres « Tous » et « Archivés » : en retrait, comme un module bloqué (US-32 CA-6).
  final bool archive;

  /// Cause du dernier échec, si elle est connue : icône rouge sous le nom (maquette de la ligne de module, cas 4).
  final CauseEchec? causeEchec;
  final Widget Function(Widget icone)? poignee;
  final bool enVol;

  /// Ses cartes sont en cours de génération : bande ambre, rouet à droite, pas de poignée (US-05 CA-11).
  final bool enGeneration;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    // Validé mais bloqué : en retrait, à 60 % (US-29 CA-5 ; 75 % se voyait trop peu, essai du 30/11). Ses textes
    // passent en marine, qui garde 4,85:1 à cette opacité (le gris foncé tomberait à 3,8:1, ENF-05).
    final enRetrait =
        archive ||
        (!enVol &&
            module.etatPreparation == EtatPreparation.valide &&
            module.etatProgression == EtatProgression.bloque &&
            !module.sansCarte);
    final actions = enVol || enGeneration ? null : plusActions;
    // L'icône d'état, centrée ; avec « ⋮ », juste à sa gauche, à la même hauteur (US-47 CA-10).
    Widget colonneDroite(Widget icone) => SizedBox(
      width: actions == null ? 44 : 36,
      child: Center(child: icone),
    );
    final encre = enVol
        ? CouleursStrata.blanc
        : enRetrait
        ? CouleursStrata.marine
        : null;
    final ligne = Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: enVol ? CouleursStrata.marine : null,
      elevation: enVol ? 6 : null,
      child: InkWell(
        onTap: ouvrir,
        child: Stack(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    key: const ValueKey('bande'),
                    width: 8,
                    color: enGeneration
                        ? CouleursStrata.ambre
                        : module.generationEchouee
                        ? CouleursStrata.danger
                        : couleurPreparation(module.etatPreparation),
                  ),
                  // Poignée en préparation ; sinon le nom suit la bande à 14 dp (version 15 : plus de décalage).
                  if (module.modifiable)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Center(child: _iconeGauche()),
                    )
                  else
                    const SizedBox(width: 14),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            module.nom,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            // Nom un peu plus grand (version 15) et en gras (version 17) : maquette de la ligne de module.
                            style: textes.titleMedium?.copyWith(
                              color: encre,
                              fontSize: 19,
                              height: 1.25,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (module.modifiable) ...[
                            const SizedBox(height: 5),
                            _Compteurs(module: module, encre: encre, enGeneration: enGeneration, cause: causeEchec),
                          ] else ...[
                            const SizedBox(height: 5),
                            _AFaire(module: module, encre: encre),
                          ],
                        ],
                      ),
                    ),
                  ),
                  // Aussi pour un module validé qui reçoit les cartes de nouveaux mots (essai du 10/12).
                  if (enGeneration)
                    const SizedBox(
                      width: 44,
                      child: Center(
                        child: Stack(
                          key: ValueKey('droite'),
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 36,
                              height: 36,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: CouleursStrata.marine,
                                semanticsLabel: 'Génération en cours',
                              ),
                            ),
                            Icon(Icons.auto_awesome, size: 20, color: CouleursStrata.marine),
                          ],
                        ),
                      ),
                    )
                  else if (module.modifiable && module.generationEchouee && !enVol)
                    colonneDroite(
                      const Icon(Icons.error_outline, key: ValueKey('droite'), size: 28, color: CouleursStrata.danger),
                    ),
                  if (!enGeneration)
                    if (_iconeProgression() case final icone?) colonneDroite(icone),
                  if (actions != null)
                    Center(
                      child: IconButton(
                        key: const ValueKey('plus-actions'),
                        tooltip: 'Plus d’actions pour ${module.nom}',
                        icon: const Icon(Icons.more_vert, color: CouleursStrata.marine),
                        onPressed: actions,
                      ),
                    ),
                  // Pas de flèche d'ouverture : toute la ligne s'ouvre (maquette de la ligne de module, version 13).
                  // À droite, seulement ce qui renseigne : la génération en cours ou son échec ; ni « en préparation »
                  // ni « à vérifier », que la ligne dit déjà (essai du 27/11).
                  SizedBox(width: actions != null ? 0 : (_iconeDroite || _iconeProgression() != null ? 6 : 12)),
                ],
              ),
            ),
            // Vérification commencée : jauge en bas de la ligne (maquette de la ligne de module, cas 6).
            // Vérification commencée et pas finie : une jauge pleine n'apprend rien (essai du 27/11).
            if (_genere && module.nbCartesVerifiees > 0 && module.nbCartes > 0)
              Positioned(
                left: 8,
                right: 0,
                bottom: 0,
                child: LinearProgressIndicator(
                  key: const ValueKey('jauge'),
                  value: module.nbCartesVerifiees / module.nbCartesGenerees,
                  minHeight: 4,
                  // La teinte de la bande, plus foncée pour le contraste (version 18).
                  color: CouleursStrata.ambreFonce,
                  backgroundColor: CouleursStrata.grisClair,
                ),
              ),
            // Module validé qu'on révise : la jauge de rétention et ses seuils de 50 et 80 % (cas 8 à 11, US-17).
            if (module.etatPreparation == EtatPreparation.valide &&
                !module.sansCarte &&
                module.etatProgression != EtatProgression.bloque)
              Positioned(
                left: 8,
                right: 0,
                bottom: 0,
                child: JaugeRetention(
                  key: const ValueKey('jauge-retention'),
                  retention: module.retention,
                  seuil: module.seuilDeblocage,
                ),
              ),
          ],
        ),
      ),
    );
    return enRetrait ? Opacity(key: const ValueKey('en-retrait'), opacity: opaciteModuleBloque, child: ligne) : ligne;
  }

  /// À droite d'un module validé : le cadenas s'il est bloqué, la coupe s'il est maîtrisé (avec des confettis) ou à
  /// consolider ; rien pour un module débloqué ou sans carte (essais d'US-07 et d'US-10, 27/11).
  Widget? _iconeProgression() {
    if (module.etatPreparation != EtatPreparation.valide || module.sansCarte) return null;
    const coupe = Icons.emoji_events_outlined;
    return switch (module.etatProgression) {
      // Bloqué à la main : le même cadenas, lu autrement (US-47 CA-7).
      EtatProgression.bloque => Icon(
        Icons.lock_outline,
        key: const ValueKey('etat'),
        size: 28,
        color: CouleursStrata.marine,
        semanticLabel: module.bloqueALaMain ? 'bloqué à la main' : 'bloqué',
      ),
      EtatProgression.debloque => null,
      EtatProgression.aConsolider => const Icon(
        coupe,
        key: ValueKey('etat'),
        size: 28,
        color: CouleursStrata.marine,
        semanticLabel: 'à consolider',
      ),
      // Maîtrisé : des confettis au-dessus de la coupe, pour fêter la réussite (demande de l'utilisateur, 24/11).
      EtatProgression.maitrise => const Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 10),
            child: Icon(
              coupe,
              key: ValueKey('etat'),
              size: 28,
              color: CouleursStrata.marine,
              semanticLabel: 'maîtrisé',
            ),
          ),
          Positioned(
            top: -8,
            child: Icon(Icons.auto_awesome, key: ValueKey('confettis'), size: 15, color: CouleursStrata.marine),
          ),
        ],
      ),
    };
  }

  /// Module généré, cartes à vérifier (maquette de la ligne de module, cas 5 et 6, US-07 CA-13).
  bool get _genere => module.etatPreparation == EtatPreparation.genere;

  bool get _iconeDroite => enGeneration || (module.modifiable && module.generationEchouee && !enVol);

  /// La poignée d'un module en préparation ; rien pendant sa génération (il ne se déplace pas).
  Widget _iconeGauche() {
    if (enGeneration) return const SizedBox(width: 2);
    final icone = Icon(
      Icons.drag_indicator,
      key: const ValueKey('etat'),
      color: enVol ? CouleursStrata.blanc : CouleursStrata.gris,
      semanticLabel: 'Glisser pour déplacer',
    );
    return poignee == null ? icone : poignee!(icone);
  }
}

/// Ce que l'étiquette du lecteur d'écran dit d'un module en préparation (US-03 CA-18).
String etiquettePreparation(Module module, {bool enGeneration = false, CauseEchec? cause}) {
  String n(int nb, String mot) => nb > 1 ? '$nb ${mot}s' : '$nb $mot';
  final etat = enGeneration
      ? 'Génération en cours'
      : module.generationEchouee
      ? (cause == null ? 'Génération échouée' : 'Génération échouée : ${cause.libelle}')
      : 'En préparation';
  if (module.deLangue) return '$etat, ${_motsEnClair(module)}';
  return '$etat, ${n(module.nbRessources, 'ressource')}, ${n(module.nbSections, 'section')}';
}

/// Ce que la ligne d'un module de langue compte (US-50 CA-10) : ses mots, ou ses sujets de grammaire s'il n'a pas de
/// mot. Un seul compteur : deux feraient couper « N à réviser aujourd'hui ».
(IconData, int) _compteurMots(Module m) =>
    m.nbMots == 0 && m.nbSujets > 0 ? (Icons.rule, m.nbSujets) : (Icons.translate, m.nbMots);

/// Les mots et les sujets de grammaire d'un module de langue, pour le lecteur d'écran.
String _motsEnClair(Module m) => [
  if (m.nbMots > 0 || m.nbSujets == 0) m.nbMots > 1 ? '${m.nbMots} mots' : '${m.nbMots} mot',
  if (m.nbSujets > 0) m.nbSujets > 1 ? '${m.nbSujets} sujets de grammaire' : '1 sujet de grammaire',
].join(', ');

/// Sous le nom d'un module en préparation : nombre de ressources, puis de sections (maquette de la ligne de module,
/// version 12) ; ses mots, dans un cours de langue (US-50 CA-10). Sans ressource, le compteur est en rouge, avec une icône d'ajout de fichier.
class _Compteurs extends StatelessWidget {
  const _Compteurs({required this.module, this.encre, this.enGeneration = false, this.cause});

  final Module module;
  final Color? encre;
  final bool enGeneration;
  final CauseEchec? cause;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700, height: 1);
    final vide = module.nbRessources == 0;
    final (iconeMots, nbMots) = _compteurMots(module);
    Widget compteur(String cle, IconData icone, int nombre, {bool alerte = false}) {
      final couleurIcone = encre ?? (alerte ? CouleursStrata.danger : CouleursStrata.marine);
      return Row(
        key: ValueKey(cle),
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icone, size: 18, color: couleurIcone),
          const SizedBox(width: 4),
          Text(
            '$nombre',
            style: style?.copyWith(color: encre ?? (alerte ? CouleursStrata.danger : CouleursStrata.texte)),
          ),
        ],
      );
    }

    return Semantics(
      container: true,
      excludeSemantics: true,
      label: etiquettePreparation(module, enGeneration: enGeneration, cause: cause),
      child: Row(
        children: [
          if (module.deLangue)
            compteur('mots', iconeMots, nbMots, alerte: nbMots == 0)
          else ...[
            compteur(
              'ressources',
              vide ? Icons.upload_file : Icons.description_outlined,
              module.nbRessources,
              alerte: vide,
            ),
            const SizedBox(width: 14),
            compteur('sections', Icons.toc, module.nbSections),
          ],
          if (module.generationEchouee && !enGeneration && cause != null) ...[
            const SizedBox(width: 14),
            Icon(_icones[cause]!, key: const ValueKey('cause'), size: 18, color: encre ?? CouleursStrata.danger),
          ],
        ],
      ),
    );
  }
}

/// Icône de chaque cause d'échec, sous le nom du module.
const _icones = {
  CauseEchec.connexion: Icons.wifi_off,
  CauseEchec.cle: Icons.key_off,
  CauseEchec.service: Icons.cloud_off,
  CauseEchec.reponse: Icons.report_outlined,
};

/// Sous le nom d'un module généré ou validé : le nombre de sections et le total de cartes, puis ce qu'il reste à
/// faire (maquette de la ligne de module, version 16, variante B) : « 28 à vérifier » et « 10 à réviser aujourd'hui »
/// en ambre plein, texte marine (règle de couleur du 27/11, US-11 CA-13), ou un texte gris quand il n'y a rien à faire (« À valider », « À jour », « Sans carte ») ; rien pour un module bloqué.
class _AFaire extends StatelessWidget {
  const _AFaire({required this.module, this.encre});
  final Module module;
  final Color? encre;

  @override
  Widget build(BuildContext context) {
    String n(int nb, String mot) => nb > 1 ? '$nb ${mot}s' : '$nb $mot';
    final m = module;
    final contenu = m.deLangue ? _motsEnClair(m) : n(m.nbSections, 'section');
    final (iconeMots, nbMots) = _compteurMots(m);
    // Total de cartes : générées tant que le module est généré, actives une fois validé (version 16).
    final total = m.etatPreparation == EtatPreparation.genere ? m.nbCartesGenerees : m.nbCartes;
    final cartes = n(total, 'carte');
    final (Widget? info, String etiquette) = switch (m.etatPreparation) {
      EtatPreparation.genere when m.nbCartes > 0 => (
        _Etiquette(texte: '${m.nbCartes} à vérifier', fond: CouleursStrata.ambre, encre: CouleursStrata.marine),
        'Généré, $contenu, $cartes, ${m.nbCartes} à vérifier',
      ),
      EtatPreparation.genere => (
        _TexteGris('À valider', encre: encre),
        'Généré, $contenu, $cartes, toutes vérifiées, à valider',
      ),
      // Les cartes de nouveaux mots d'un module validé (US-51 CA-4), avant ce qu'il reste à réviser.
      _ when m.nbAVerifier > 0 => (
        _Etiquette(texte: '${m.nbAVerifier} à vérifier', fond: CouleursStrata.ambre, encre: CouleursStrata.marine),
        'Validé, ${_progression(m.etatProgression)}, $contenu, $cartes, ${m.nbAVerifier} à vérifier',
      ),
      _ when m.sansCarte => (_TexteGris('Sans carte', encre: encre), 'Validé, $contenu, sans carte'),
      _ when m.etatProgression == EtatProgression.bloque => (null, 'Validé, bloqué, $contenu, $cartes'),
      _ when m.cartesDuJour > 0 => (
        _Etiquette(
          texte: '${m.cartesDuJour} à réviser aujourd’hui',
          fond: CouleursStrata.ambre,
          encre: CouleursStrata.marine,
        ),
        'Validé, ${_progression(m.etatProgression)}, $contenu, $cartes, ${m.cartesDuJour} à réviser aujourd’hui',
      ),
      _ => (
        _TexteGris('À jour', encre: encre),
        'Validé, ${_progression(m.etatProgression)}, $contenu, $cartes, à jour',
      ),
    };
    final style = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(fontWeight: FontWeight.w700, height: 1, color: encre ?? CouleursStrata.texte);
    Widget compteur(String cle, IconData icone, int nombre) => Row(
      key: ValueKey(cle),
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icone, size: 18, color: encre ?? CouleursStrata.marine),
        const SizedBox(width: 4),
        Text('$nombre', style: style),
      ],
    );
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: etiquette,
      child: Row(
        children: [
          if (m.deLangue) compteur('mots', iconeMots, nbMots) else compteur('sections', Icons.toc, m.nbSections),
          // Pas de compteur à zéro (module sans carte).
          if (total > 0) ...[const SizedBox(width: 12), compteur('cartes', Icons.style_outlined, total)],
          if (info != null) ...[const SizedBox(width: 12), Flexible(child: info)],
        ],
      ),
    );
  }

  static String _progression(EtatProgression etat) => switch (etat) {
    EtatProgression.bloque => 'bloqué',
    EtatProgression.debloque => 'débloqué',
    EtatProgression.maitrise => 'maîtrisé',
    EtatProgression.aConsolider => 'à consolider',
  };
}

/// Étiquette ambre de ce qu'il reste à faire, chiffre et mot (« 16 à vérifier »).
class _Etiquette extends StatelessWidget {
  const _Etiquette({required this.texte, required this.fond, required this.encre});
  final String texte;
  final Color fond;
  final Color encre;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('a-faire'),
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(12)),
    child: Text(
      texte,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: encre),
    ),
  );
}

/// Rien à faire : un texte gris (« À jour · 20 cartes », « Sans carte »).
class _TexteGris extends StatelessWidget {
  const _TexteGris(this.texte, {this.encre});
  final String texte;
  final Color? encre;

  @override
  Widget build(BuildContext context) => Text(
    texte,
    key: const ValueKey('a-faire'),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(fontSize: 13, color: encre ?? CouleursStrata.texteSecondaire),
  );
}

/// Jauge de rétention d'un module validé, avec les repères des seuils de déblocage (celui du cours, 50 % par défaut,
/// aucun pour « dès ses cartes acceptées », US-61 CA-4) et 80 % (maîtrise)
/// (US-17 CA-9). Remplie en vert foncé : la teinte de la bande d'un module validé, plus foncée pour le contraste
/// (4,4:1 ; maquette de la ligne de module, version 18). Derrière, en vert pâle, la part pondérée des cartes déjà
/// vues (US-28 CA-1). Le lecteur d'écran lit les deux (CA-4).
/// La jauge de rétention en deux verts (US-17, US-28) : ligne de module, ligne de cours, carte de l'onglet
/// Progression (US-19 CA-8).
class JaugeRetention extends StatelessWidget {
  const JaugeRetention({super.key, required this.retention, this.seuil = seuilDeblocage});
  final Retention retention;
  final int seuil;

  @override
  Widget build(BuildContext context) => Semantics(
    label: retention.revise
        ? 'Rétention ${retention.pourcentage} %, cartes vues ${retention.pourcentageVues} %'
        : 'Pas encore révisé',
    child: SizedBox(
      height: 7,
      child: LayoutBuilder(
        builder: (_, contraintes) => Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 4,
              child: const ColoredBox(color: CouleursStrata.grisClair),
            ),
            // Les cartes vues en vert pâle, derrière la rétention (US-28 CA-1).
            Positioned(
              left: 0,
              bottom: 0,
              height: 4,
              width: contraintes.maxWidth * retention.valeurVues,
              child: const ColoredBox(key: ValueKey('jauge-vues'), color: CouleursStrata.vertVues),
            ),
            Positioned(
              left: 0,
              bottom: 0,
              height: 4,
              width: contraintes.maxWidth * retention.valeur,
              child: const ColoredBox(key: ValueKey('jauge-remplie'), color: CouleursStrata.vertFonce),
            ),
            for (final repere in [if (seuil > 0) seuil / 100, .8])
              Positioned(
                left: contraintes.maxWidth * repere,
                bottom: 0,
                width: 2,
                height: 7,
                child: const ColoredBox(color: CouleursStrata.grisMoyen),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Aperçu de l'écran dans VS Code (Widget Preview), avec un module dans chaque état.
@Preview(name: 'Modules du cours', size: Size(390, 700))
Widget apercuModulesDuCours() {
  Module m(int id, String nom, EtatPreparation p, EtatProgression e, [int n = 0]) =>
      Module(id: id, coursId: 1, nom: nom, rang: id, etatPreparation: p, etatProgression: e, nbCartes: n);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: themeStrata(),
    home: VueModulesDuCours(
      titre: 'Python',
      modules: [
        m(1, 'Bases du langage', EtatPreparation.valide, EtatProgression.maitrise, 28),
        m(2, 'Types et variables', EtatPreparation.valide, EtatProgression.aConsolider, 22),
        m(3, 'Fonctions', EtatPreparation.valide, EtatProgression.debloque, 25),
        m(4, 'Décorateurs', EtatPreparation.genere, EtatProgression.bloque, 18),
        m(5, 'Classes', EtatPreparation.enPreparation, EtatProgression.bloque),
        m(6, 'Modules et paquets', EtatPreparation.enPreparation, EtatProgression.bloque),
      ],
      ajouter: () {},
      ouvrir: (_) {},
      deplacer: (_, _) {},
    ),
  );
}
