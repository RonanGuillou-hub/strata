import 'navigation.dart';

import 'package:material_ui/material_ui.dart';

import '../donnees/depot_seances.dart' show CarteDeSeance;
import '../donnees/depot_verification.dart';
import '../donnees/langues.dart' show nomLangue;
import '../regles/ecoute.dart';
import '../theme/couleurs_strata.dart';
import 'barre_seance.dart';
import 'composants_carte.dart';
import 'composants_fiche.dart' show ChoixEnLigne;
import 'feu_artifice.dart';
import 'lecture.dart' show PhraseALire;
import 'notification.dart';
import 'reponse_tapee.dart' show phraseCompletee;
import 'titre_barre.dart';
import 'volet.dart';
import 'signalement.dart';
import 'selection_mot.dart';

/// Écran 4, Vérification (US-07 ; maquette validée le 27/11/2026, variante A) : les cartes générées d'un module,
/// une par une, en entier, avec la section d'origine repliée sous la carte ; « Rejeter » et « Accepter » fixés en
/// bas ; « Corriger » le palier ; avancement en tête. Chaque décision est enregistrée aussitôt (CA-2), la
/// vérification reprend donc où elle en était (CA-6). L'annulation (US-08) et la validation (US-10) viendront.
class EcranVerification extends StatefulWidget {
  const EcranVerification({
    super.key,
    required this.moduleId,
    required this.nomModule,
    required this.depot,
    this.etapeAssistant,
    this.nomCours,
    this.ajouterMot,
  });

  /// « Ajouter aux mots » d'un mot lu dans la carte, dans un cours de langue (US-79) ; null sinon.
  final AjouterMot? ajouterMot;

  final int moduleId;
  final String nomModule;
  final DepotVerification depot;

  /// Le cours du module, en sous-titre de la barre (US-25 CA-7).
  final String? nomCours;

  /// Étape de l'assistant de création quand il ouvre la vérification (US-24) : jauge en tête (CA-11) ;
  /// null depuis la fiche du module.
  final int? etapeAssistant;

  @override
  State<EcranVerification> createState() => _EtatVerification();
}

/// Étapes de l'assistant de création (US-24, quatre depuis le 26/11/2026).
const etapesAssistant = 4;

class _EtatVerification extends State<EcranVerification> {
  CarteAVerifier? _carte;
  Avancement? _avancement;
  List<MotifRejet> _motifs = const [];
  bool _sectionOuverte = false;
  bool _occupe = false;
  final _cleSection = GlobalKey();
  final _defilement = ScrollController();

  /// La carte qui vient d'être décidée, pendant qu'elle quitte l'écran (essai du 27/11 : sans cela, la suivante
  /// semblait être la même qui revenait) : la carte, d'où elle part, et de quel côté (1 à droite, -1 à gauche).
  (CarteAVerifier, double, int)? _partante;

  /// Décalage horizontal de la carte pendant un balayage, et si le doigt la tient encore.
  double _decalage = 0;
  bool _tenue = false;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  @override
  void dispose() {
    _defilement.dispose();
    super.dispose();
  }

  /// Dans un module validé, la première génération de nouveaux mots à vérifier (US-51 CA-4), lue à l'ouverture :
  /// le compte et l'annulation ne portent que sur ces cartes.
  int? _depuis;
  var _depuisLu = false;

  Future<void> _charger() async {
    final depot = widget.depot;
    if (!_depuisLu) {
      _depuis = await depot.premiereGenerationAVerifier(widget.moduleId);
      _depuisLu = true;
    }
    final (carte, avancement, motifs) = await (
      depot.prochaine(widget.moduleId),
      depot.avancement(widget.moduleId, depuis: _depuis),
      depot.motifs(),
    ).wait;
    if (!mounted) return;
    final nouvelle = carte?.id != _carte?.id;
    // Une nouvelle carte se lit depuis le haut.
    if (nouvelle && _defilement.hasClients) _defilement.jumpTo(0);
    setState(() {
      if (nouvelle) _sectionOuverte = false;
      _carte = carte;
      _avancement = avancement;
      _motifs = motifs;
      _occupe = false;
      _decalage = 0;
    });
  }

  /// Une décision, puis la carte suivante ; un refus (carte déjà décidée ailleurs) recharge l'écran. Une fois la
  /// décision enregistrée, la carte part du côté choisi (`sens`), et la suivante apparaît à sa place.
  Future<void> _decider(
    Future<void> Function() action,
    String annonce,
    NatureNotification nature,
    IconData icone,
    int sens,
  ) async {
    if (_occupe) return;
    setState(() => _occupe = true);
    try {
      await action();
      if (mounted && !MediaQuery.disableAnimationsOf(context)) {
        setState(() => _partante = (_carte!, _decalage, sens));
      }
      if (mounted) {
        // « Annuler » dans le bandeau qui rappelle la décision (US-08 CA-1).
        signaler(
          context,
          annonce,
          nature: nature,
          icone: icone,
          action: ActionNotification(libelle: 'Annuler', icone: Icons.undo, faire: _annuler),
        );
      }
    } on DecisionImpossible catch (refus) {
      if (mounted) signaler(context, refus.raison, nature: NatureNotification.avertissement);
    }
    await _charger();
  }

  Future<void> _accepter() {
    final carte = _carte!;
    return _decider(
      () => widget.depot.accepter(carte.id),
      'Carte acceptée',
      NatureNotification.confirmation,
      Icons.thumb_up,
      1,
    );
  }

  /// « Rejeter » ouvre le volet des motifs ; un appui sur un motif rejette la carte, le fermer ne décide rien (CA-9).
  Future<void> _rejeter() async {
    final carte = _carte!;
    final motif = await showModalBottomSheet<MotifRejet>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: CouleursStrata.fond,
      builder: (_) => _VoletMotifs(motifs: _motifs),
    );
    if (motif == null) return;
    await _decider(
      () => widget.depot.rejeter(carte.id, motif.code),
      'Carte rejetée : ${motif.libelle.toLowerCase()}',
      NatureNotification.information,
      Icons.close,
      -1,
    );
  }

  /// « Corriger » ouvre le volet des paliers ; un appui enregistre la correction (CA-8).
  Future<void> _corrigerPalier() async {
    final carte = _carte!;
    final palier = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: CouleursStrata.fond,
      builder: (_) => VoletPaliers(actuel: carte.palierAffiche, propose: carte.palier),
    );
    if (palier == null || palier == carte.palierAffiche) return;
    try {
      await widget.depot.corrigerPalier(carte.id, palier);
    } on DecisionImpossible catch (refus) {
      if (mounted) signaler(context, refus.raison, nature: NatureNotification.avertissement);
    }
    await _charger();
  }

  /// Déplier la section la fait venir en haut de l'écran, pour qu'on la lise sans chercher (essai du 27/11).
  void _basculerSection() {
    setState(() => _sectionOuverte = !_sectionOuverte);
    if (!_sectionOuverte) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final contexte = _cleSection.currentContext;
      if (contexte == null || !contexte.mounted) return;
      Scrollable.ensureVisible(
        contexte,
        duration: MediaQuery.disableAnimationsOf(contexte) ? Duration.zero : const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  /// « Annuler la dernière décision » (US-08) : depuis la flèche de la barre du haut ou le bandeau ; la carte
  /// revient à l'écran, à vérifier, et l'avancement recule d'une carte.
  Future<void> _annuler() async {
    if (!mounted || _occupe) return;
    setState(() => _occupe = true);
    try {
      await widget.depot.annulerDerniere(widget.moduleId, depuis: _depuis);
      if (mounted) signaler(context, 'Décision annulée', nature: NatureNotification.information, icone: Icons.undo);
    } on DecisionImpossible catch (refus) {
      if (mounted) signaler(context, refus.raison, nature: NatureNotification.avertissement);
    }
    await _charger();
  }

  /// « Valider » (US-10 CA-3) : une fenêtre prévient que les décisions deviendront définitives ; confirmée, la
  /// validation est enregistrée et l'écran se ferme en rendant le nombre de cartes actives à la fiche (CA-7).
  Future<void> _valider() async {
    final acceptees = _avancement!.acceptees;
    final cartes = acceptees == 0
        ? 'Aucune carte n’est acceptée : le module sera « sans carte » et ne bloquera pas le suivant.'
        : '${acceptees > 1 ? '$acceptees cartes acceptées entreront' : '1 carte acceptée entrera'} en révision.';
    final confirme = await showDialog<bool>(
      context: context,
      builder: (contexte) => AlertDialog(
        title: const Text('Valider le module ?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Les décisions deviendront définitives.'),
            const SizedBox(height: 12),
            Text(cartes, style: TextStyle(fontSize: 14, color: CouleursStrata.texte)),
          ],
        ),
        actions: [
          OutlinedButton.icon(
            onPressed: () => Navigator.of(contexte).pop(false),
            icon: const Icon(Icons.close),
            label: const Text('Annuler'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(contexte).pop(true),
            icon: const Icon(Icons.verified),
            label: const Text('Valider'),
          ),
        ],
      ),
    );
    if (confirme != true || !mounted) return;
    setState(() => _occupe = true);
    try {
      final actives = await widget.depot.valider(widget.moduleId);
      if (mounted) Navigator.of(context).pop(actives);
    } on DecisionImpossible catch (refus) {
      if (mounted) signaler(context, refus.raison, nature: NatureNotification.avertissement);
      await _charger();
    }
  }

  // ------------------------------------------------------------------------------------------ balayage

  void _glisser(DragUpdateDetails d) => setState(() {
    _tenue = true;
    _decalage += d.delta.dx;
  });

  /// Au-delà d'un tiers de l'écran : à droite, la carte est acceptée ; à gauche, les motifs s'ouvrent. En deçà, ou
  /// si le volet se ferme sans motif, la carte revient à sa place (CA-10).
  void _lacher(DragEndDetails _) {
    final seuil = MediaQuery.sizeOf(context).width / 3;
    final decalage = _decalage;
    setState(() {
      _tenue = false;
      // Acceptée, la carte reste où le doigt l'a laissée, puis part à droite ; sinon elle revient.
      if (decalage <= seuil) _decalage = 0;
    });
    if (decalage > seuil) {
      _accepter();
    } else if (decalage < -seuil) {
      _rejeter();
    }
  }

  @override
  Widget build(BuildContext context) {
    final carte = _carte;
    final avancement = _avancement;
    final assistant = widget.etapeAssistant;
    return Scaffold(
      appBar: AppBar(
        // Ouverte par l'assistant : sa croix, sans maison (US-33 CA-1).
        leading: assistant == null
            ? const RetourEtAccueil()
            : IconButton(
                tooltip: 'Fermer l’assistant',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
        leadingWidth: assistant == null ? largeurRetourEtAccueil : null,
        title: TitreModule(widget.nomModule, nomCours: widget.nomCours),
        actions: [
          // Grisée tant qu'aucune carte n'est décidée ; disponible aussi sur l'écran de fin, avant de valider.
          IconButton(
            key: const ValueKey('annuler-derniere'),
            tooltip: 'Annuler la dernière décision',
            icon: const Icon(Icons.undo),
            onPressed:
                (avancement?.verifiees ?? 0) > 0 &&
                    (!(avancement?.moduleValide ?? true) || avancement!.apports) &&
                    !_occupe
                ? _annuler
                : null,
          ),
          const BoutonSignaler(),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (assistant != null) JaugeAssistant(etape: assistant, titre: 'Vérification des cartes'),
          if (avancement != null) _EnTete(avancement: avancement),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: switch ((avancement, carte)) {
                    (null, _) => const Center(child: CircularProgressIndicator()),
                    (final Avancement a, null) => _Fin(avancement: a),
                    (_, final CarteAVerifier c) => SingleChildScrollView(
                      controller: _defilement,
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Une clé par carte : la suivante ne reprend pas le décalage de la précédente, elle apparaît.
                          KeyedSubtree(
                            key: ValueKey(c.id),
                            child: _Apparition(
                              child: _balayable(
                                _VueCarte(
                                  key: const ValueKey('carte'),
                                  carte: c,
                                  module: widget.nomModule,
                                  corriger: _occupe ? null : _corrigerPalier,
                                  ajouterAuxMots: selectionVersMots(context, widget.ajouterMot),
                                ),
                              ),
                            ),
                          ),
                          if (c.section case final section?) ...[
                            const SizedBox(height: 12),
                            VueSection(
                              key: _cleSection,
                              section: section,
                              ouverte: _sectionOuverte,
                              basculer: _basculerSection,
                            ),
                          ],
                        ],
                      ),
                    ),
                  },
                ),
                if (_partante case (final carte, final depart, final sens))
                  Positioned(
                    key: ValueKey('partante-${carte.id}'),
                    left: 14,
                    right: 14,
                    top: 14,
                    child: IgnorePointer(
                      child: _Depart(
                        depart: depart,
                        sens: sens,
                        fin: () => setState(() => _partante = null),
                        child: _VueCarte(carte: carte, module: widget.nomModule, corriger: null),
                      ),
                    ),
                  ),
                if (_signe() case final signe?) Center(child: IgnorePointer(child: signe)),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: carte != null
          ? _barre()
          : (avancement?.terminee ?? false) && !avancement!.moduleValide
          ? _BarreValider(valider: _occupe ? null : _valider)
          // Les cartes de nouveaux mots d'un module validé : pas de « Valider », elles sont déjà en révision
          // (US-51 CA-4).
          : (avancement?.terminee ?? false) && avancement!.apports
          ? _BarreValider(libelle: 'Terminer', icone: Icons.check, valider: () => Navigator.of(context).pop())
          : null,
    );
  }

  Widget _balayable(Widget carte) {
    final largeur = MediaQuery.sizeOf(context).width;
    final sansAnimation = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      onHorizontalDragUpdate: _occupe ? null : _glisser,
      onHorizontalDragEnd: _occupe ? null : _lacher,
      child: AnimatedContainer(
        duration: _tenue || sansAnimation ? Duration.zero : const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        transformAlignment: const Alignment(0, 1.4),
        transform: Matrix4.translationValues(_decalage, 0, 0)..rotateZ(_decalage / largeur * 0.25),
        child: carte,
      ),
    );
  }

  /// Le signe du balayage, au centre de l'écran (CA-10, essai du 27/11) : rien avant un centimètre, pour éviter
  /// les faux signes en faisant défiler ; puis il se précise, et il est net quand lâcher la carte décide.
  Widget? _signe() {
    final distance = _decalage.abs();
    if (!_tenue || distance <= unCentimetre) return null;
    final seuil = MediaQuery.sizeOf(context).width / 3;
    final nettete = ((distance - unCentimetre) / (seuil - unCentimetre)).clamp(.25, 1.0);
    return SigneBalayage(accepter: _decalage > 0, nettete: nettete);
  }

  Widget _barre() => DecoratedBox(
    key: const ValueKey('barre-actions'),
    decoration: BoxDecoration(
      color: CouleursStrata.fond,
      border: Border(top: BorderSide(color: CouleursStrata.filet)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: _occupe ? null : _rejeter,
                icon: const Icon(Icons.close),
                label: const Text('Rejeter'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: _occupe ? null : _accepter,
                icon: const Icon(Icons.thumb_up),
                label: const Text('Accepter'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// --------------------------------------------------------------------------------------- carte choisie

/// Une carte ouverte depuis la liste des cartes du module (US-09 CA-2, maquette de l'écran 9, cas A3) : la vue de la
/// vérification, sans le compteur, avec la décision actuelle en haut ; « Rejeter » et « Accepter » en bas, celle
/// déjà prise grisée. Changer la décision ferme l'écran en rendant l'annonce de la notification. Module validé
/// ([lecture]) : ni boutons ni palier à choisir (CA-4).
class EcranCarteChoisie extends StatefulWidget {
  const EcranCarteChoisie({
    super.key,
    required this.carteId,
    required this.nomModule,
    required this.depot,
    this.lecture = false,
    this.nomCours,
    this.ajouterMot,
  });

  /// « Ajouter aux mots » d'un mot lu dans la carte, dans un cours de langue (US-79) ; null sinon.
  final AjouterMot? ajouterMot;

  final int carteId;
  final String nomModule;
  final DepotVerification depot;
  final bool lecture;

  /// Le cours du module, en sous-titre de la barre (US-25 CA-7).
  final String? nomCours;

  @override
  State<EcranCarteChoisie> createState() => _EtatCarteChoisie();
}

class _EtatCarteChoisie extends State<EcranCarteChoisie> {
  CarteAVerifier? _carte;
  List<MotifRejet> _motifs = const [];
  bool _sectionOuverte = false;
  bool _occupe = false;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    final (carte, motifs) = await (widget.depot.carte(widget.carteId), widget.depot.motifs()).wait;
    if (mounted) {
      setState(() {
        _carte = carte;
        _motifs = motifs;
        _occupe = false;
      });
    }
  }

  Future<void> _changer(Future<void> Function() action, String annonce) async {
    setState(() => _occupe = true);
    try {
      await action();
      if (mounted) Navigator.of(context).pop(annonce);
    } on DecisionImpossible catch (refus) {
      if (mounted) signaler(context, refus.raison, nature: NatureNotification.avertissement);
      await _charger();
    }
  }

  Future<void> _rejeter() async {
    final carte = _carte!;
    final motif = await showModalBottomSheet<MotifRejet>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: CouleursStrata.fond,
      builder: (_) => _VoletMotifs(motifs: _motifs),
    );
    if (motif == null) return;
    await _changer(
      () => widget.depot.rejeter(carte.id, motif.code, changer: true),
      'Carte rejetée : ${motif.libelle.toLowerCase()}',
    );
  }

  Future<void> _corrigerPalier() async {
    final carte = _carte!;
    final palier = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: CouleursStrata.fond,
      builder: (_) => VoletPaliers(actuel: carte.palierAffiche, propose: carte.palier),
    );
    if (palier == null || palier == carte.palierAffiche) return;
    try {
      await widget.depot.corrigerPalier(carte.id, palier);
    } on DecisionImpossible catch (refus) {
      if (mounted) signaler(context, refus.raison, nature: NatureNotification.avertissement);
    }
    await _charger();
  }

  @override
  Widget build(BuildContext context) {
    final carte = _carte;
    return Scaffold(
      appBar: AppBar(
        leading: const RetourEtAccueil(),
        leadingWidth: largeurRetourEtAccueil,
        title: TitreModule(widget.nomModule, nomCours: widget.nomCours),
        actions: const [BoutonSignaler()],
      ),
      body: carte == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (carte.decision != Decision.aVerifier) ...[
                    _DecisionActuelle(carte: carte, lecture: widget.lecture),
                    const SizedBox(height: 12),
                  ],
                  _VueCarte(
                    key: const ValueKey('carte'),
                    carte: carte,
                    module: widget.nomModule,
                    corriger: _occupe ? null : _corrigerPalier,
                    palierModifiable: !widget.lecture,
                    ajouterAuxMots: selectionVersMots(context, widget.ajouterMot),
                  ),
                  // Une carte écrite à la main n'a pas de section d'origine (US-46 CA-5).
                  if (carte.section case final section?) ...[
                    const SizedBox(height: 12),
                    VueSection(
                      section: section,
                      ouverte: _sectionOuverte,
                      basculer: () => setState(() => _sectionOuverte = !_sectionOuverte),
                    ),
                  ],
                ],
              ),
            ),
      bottomNavigationBar: carte == null || widget.lecture
          ? null
          : DecoratedBox(
              key: const ValueKey('barre-actions'),
              decoration: BoxDecoration(
                color: CouleursStrata.fond,
                border: Border(top: BorderSide(color: CouleursStrata.filet)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                          onPressed: _occupe || carte.decision == Decision.rejetee ? null : _rejeter,
                          icon: const Icon(Icons.close),
                          label: const Text('Rejeter'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                          onPressed: _occupe || carte.decision == Decision.acceptee
                              ? null
                              : () => _changer(() => widget.depot.accepter(carte.id, changer: true), 'Carte acceptée'),
                          icon: const Icon(Icons.thumb_up),
                          label: const Text('Accepter'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

/// La décision actuelle d'une carte, en haut de la carte choisie (« Rejetée : en double. »).
class _DecisionActuelle extends StatelessWidget {
  const _DecisionActuelle({required this.carte, required this.lecture});
  final CarteAVerifier carte;
  final bool lecture;

  @override
  Widget build(BuildContext context) {
    final acceptee = carte.decision == Decision.acceptee;
    return Container(
      key: const ValueKey('decision-actuelle'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: acceptee ? CouleursStrata.etatVert : CouleursStrata.etatRouge,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(acceptee ? Icons.check : Icons.close, color: CouleursStrata.marine),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: acceptee ? 'Acceptée' : 'Rejetée'),
                  if (!acceptee && carte.motif != null)
                    TextSpan(
                      text: ' : ${carte.motif!.toLowerCase()}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  TextSpan(text: lecture ? '.' : '. Vous pouvez encore changer d’avis.'),
                ],
              ),
              style: TextStyle(fontSize: 14, height: 19 / 14, color: CouleursStrata.marine),
            ),
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------------------------------- en tête

/// Jauge de l'assistant de création (US-24) : le titre de l'étape et « Étape N sur 4 » ; reprise par la
/// vérification quand l'assistant l'a ouverte (US-07 CA-11).
class JaugeAssistant extends StatelessWidget {
  const JaugeAssistant({super.key, required this.etape, required this.titre});
  final int etape;
  final String titre;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(color: CouleursStrata.blanc, fontWeight: FontWeight.w700, fontSize: 14);
    return ColoredBox(
      color: CouleursStrata.barre,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(titre, style: style, overflow: TextOverflow.ellipsis),
                ),
                const SizedBox(width: 12),
                Text('Étape $etape sur $etapesAssistant', style: style),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: etape / etapesAssistant,
                minHeight: 6,
                color: CouleursStrata.ambre,
                backgroundColor: Colors.white24,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Avancement de la vérification (US-07 CA-4) dans le bandeau de la séance (US-27, maquette validée le 1/12/2026,
/// variante A) : « Carte 6 sur 21 », « 4 acceptées · 1 rejetée », la barre vert / rouge clair / reste, sans trait de
/// moitié ; une fois tout vérifié, « 21 cartes vérifiées ». Annoncé au lecteur d'écran quand il change.
class _EnTete extends StatelessWidget {
  const _EnTete({required this.avancement});
  final Avancement avancement;

  @override
  Widget build(BuildContext context) {
    final a = avancement;
    String n(int nb, String mot) => '$nb ${nb > 1 ? '${mot}s' : mot}';
    final decompte = a.verifiees == 0
        ? null
        : a.rejetees == 0
        ? n(a.acceptees, 'acceptée')
        : '${n(a.acceptees, 'acceptée')} · ${n(a.rejetees, 'rejetée')}';
    final fini = a.terminee;
    final grand = fini
        ? '${a.total} ${a.total > 1 ? 'cartes vérifiées' : 'carte vérifiée'}'
        : 'Carte ${a.verifiees + 1}';
    return BandeauAvancement(
      haut: 4,
      grand: grand,
      petit: fini ? null : 'sur ${a.total}',
      decompte: decompte,
      lecture: [
        fini ? grand : 'Carte ${a.verifiees + 1} sur ${a.total}',
        ?decompte?.replaceAll(' · ', ', '),
      ].join(', '),
      barre: BarreSeance(
        resultats: [for (var i = 0; i < a.acceptees; i++) true, for (var i = 0; i < a.rejetees; i++) false],
        total: a.total,
        couleurFausses: PaletteStrata.claire.etatRouge, // sur la barre, foncée dans les deux thèmes
        moitie: false,
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------- carte

/// La carte en entier (CA-1) : type, palier à choisir (▾), question, réponse ou propositions, éclaircissement.
class _VueCarte extends StatelessWidget {
  const _VueCarte({
    super.key,
    required this.carte,
    required this.module,
    required this.corriger,
    this.palierModifiable = true,
    this.ajouterAuxMots,
  });
  final CarteAVerifier carte;

  /// La question, la réponse ou les propositions et « En savoir plus » se sélectionnent, dans un cours de langue
  /// (US-79 CA-1).
  final void Function(String selection, String texte)? ajouterAuxMots;
  final String module;
  final VoidCallback? corriger;

  /// Faux, le palier ne se change pas : la carte d'un module validé, ouverte en lecture depuis la liste des cartes (US-09 CA-4).
  final bool palierModifiable;

  Widget _etiquetteType() => EtiquetteCarte(
    icone: typeDeCarte(carte.type, qcm: carte.qcm, question: carte.question, deDocument: carte.sujet == null).$1,
    libelle: typeDeCarte(carte.type, qcm: carte.qcm, question: carte.question, deDocument: carte.sujet == null).$2,
    fond: CouleursStrata.etatGris,
  );

  Widget _etiquettePalier() {
    final (icone, palier, _) = paliersCarte[carte.palierAffiche]!;
    return Semantics(
      label: 'Palier : $palier${carte.palierCorrige != null ? ', corrigé' : ''}',
      excludeSemantics: true,
      child: EtiquetteCarte(
        icone: icone,
        libelle: palier,
        fond: CouleursStrata.etatBleu,
        note: carte.palierCorrige != null ? 'corrigé' : null,
      ),
    );
  }

  /// La carte telle que la séance la montre.
  CarteDeSeance get _enSeance => CarteDeSeance(
    id: carte.id,
    question: carte.enonce,
    qcm: carte.qcm,
    type: carte.type,
    phrase: carte.phrase,
    indice: carte.indice,
    sujet: carte.sujet,
    reponse: carte.reponseExacte,
    propositions: carte.propositions,
  );

  /// Ce qui suit la consigne, comme en séance une fois la réponse donnée : l'indice à la place de la question d'une
  /// phrase à trous ; rien pour un sujet de grammaire, déjà dans la ligne de contexte.
  List<Widget> _question(CarteDeSeance c) {
    final Widget? question = c.aVoixHaute
        ? PhraseALire(carte: c)
        : c.indice != null
        ? QuestionCarte(c.indice!)
        : c.aCompleter || (c.aReconstruire && c.sansTraduction)
        ? null
        : QuestionCarte(c.dictee ? 'Écrivez ce que vous entendez.' : questionAffichee(c.type, c.question));
    return [?question, const SizedBox(height: 12)];
  }

  @override
  Widget build(BuildContext context) {
    final (_, palier, _) = paliersCarte[carte.palierAffiche]!;
    final c = _enSeance;
    final consigne = consigneCarte(
      c.type,
      c.question,
      carte.langue == null ? null : nomLangue(carte.langue!),
      indice: c.indice != null,
    );
    return Material(
      color: CouleursStrata.fond,
      elevation: 1,
      shadowColor: CouleursStrata.ombre.withValues(alpha: .3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: CouleursStrata.filet),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Le palier se choisit à droite, en gras avec ▾, comme un réglage (demande de l'utilisateur, 10/12).
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (!palierModifiable)
                  Expanded(child: Wrap(spacing: 8, runSpacing: 6, children: [_etiquetteType(), _etiquettePalier()]))
                else ...[
                  Flexible(child: _etiquetteType()),
                  const SizedBox(width: 8),
                  Flexible(
                    child: ChoixEnLigne(
                      key: const ValueKey('corriger'),
                      libelle: 'Palier',
                      valeur: palier,
                      appui: corriger,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            LigneContexte(module: module, section: carte.section, sujet: carte.sujet),
            const SizedBox(height: 6),
            // Les mêmes composants et les mêmes tailles qu'en séance (US-27 CA-3). Un seul bloc sélectionnable : la
            // sélection peut aller de la question à « En savoir plus » (US-79 CA-1).
            ZoneSelectionnable(
              texte: [
                if (!c.aCompleter) questionAffichee(c.type, c.question),
                ?c.indice,
                if (carte.qcm) ...carte.propositions else c.texteComplet,
                ...carte.autresReponses,
                eclaircissement(carte.eclaircissement),
                ?carte.approfondissement,
              ].join('\n'),
              ajouter: ajouterAuxMots,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (consigne != null) RubriqueCarte(consigne),
                  ..._question(c),
                  if (carte.qcm) ...[
                    const RubriqueCarte('Propositions'),
                    for (final p in carte.propositions)
                      PropositionQcm(
                        texte: p,
                        etat: p == carte.reponse ? EtatProposition.juste : EtatProposition.neutre,
                      ),
                  ] else if (!c.aVoixHaute) ...[
                    const RubriqueCarte('Réponse'),
                    if (c.phrase == null)
                      TexteAvecCode(c.reponse)
                    else
                      // Le verbe entre parenthèses d'un sujet de grammaire reste : il se vérifie aussi.
                      Text.rich(phraseCompletee(c, phrase: c.phrase!, souligner: true)),
                    if (carte.autresReponses.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text('Aussi admis : ${carte.autresReponses.join(', ')}'),
                    ],
                    if (c.dictee && !c.sansTraduction) ...[
                      const SizedBox(height: 12),
                      const RubriqueCarte('Traduction'),
                      Text(c.question),
                    ],
                  ],
                  const SizedBox(height: 12),
                  const RubriqueCarte('En savoir plus'),
                  TexteAvecCode(eclaircissement(carte.eclaircissement)),
                  // L'approfondissement demandé en séance, avec sa mention (US-48 CA-6).
                  if (carte.approfondissement case final texte?) ...[
                    const SizedBox(height: 12),
                    BlocApprofondissement(texte: texte, sansCours: carte.section == null),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------------------------------------------------- volets

/// « Rejeter » : les quatre motifs, avec leur définition (CA-3, CA-9).
class _VoletMotifs extends StatelessWidget {
  const _VoletMotifs({required this.motifs});
  final List<MotifRejet> motifs;

  static const _icones = {
    'fausse': Icons.cancel_outlined,
    'hors_sujet': Icons.location_off_outlined,
    'en_double': Icons.content_copy,
    'mal_formulee': Icons.help_outline,
  };

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TeteVolet('Pourquoi la rejeter ?'),
          for (final m in motifs)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: ChoixVolet(
                icone: _icones[m.code] ?? Icons.block,
                libelle: m.libelle,
                explication: m.definition,
                choisir: () => Navigator.of(context).pop(m),
              ),
            ),
        ],
      ),
    ),
  );
}

/// « Corriger » : les trois paliers ; le proposé est marqué, l'actuel est coché (CA-8).
/// Le volet des paliers (CA-8) : un appui rend le code du palier choisi. À la vérification, le palier [propose] par
/// la génération est marqué et la note dit qu'il est gardé ; pour une carte écrite à la main (US-46 CA-2), il n'y en
/// a pas.
class VoletPaliers extends StatelessWidget {
  const VoletPaliers({super.key, required this.actuel, this.propose, this.titre = 'Corriger le palier'});
  final String actuel;
  final String? propose;
  final String titre;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TeteVolet(titre),
          for (final MapEntry(key: code, value: (icone, libelle, explication)) in paliersCarte.entries)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: ChoixVolet(
                icone: icone,
                libelle: libelle,
                explication: explication,
                actuel: code == actuel,
                choisir: () => Navigator.of(context).pop(code),
                fin: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (code == propose)
                      Container(
                        margin: const EdgeInsets.only(left: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          border: Border.all(color: CouleursStrata.marine),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Proposé',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
                        ),
                      ),
                    if (code == actuel)
                      Padding(
                        padding: EdgeInsets.only(left: 8),
                        child: Icon(Icons.check, color: CouleursStrata.marine, semanticLabel: 'palier actuel'),
                      ),
                  ],
                ),
              ),
            ),
          if (propose != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Text(
                'Le palier proposé par la génération est gardé à part ; on peut encore le changer tant que le module '
                'n’est pas validé.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
        ],
      ),
    ),
  );
}

// ------------------------------------------------------------------------------------- balayage, fin

/// Un centimètre à l'écran, en dp (160 dp par pouce) : en deçà, un balayage ne montre rien.
const unCentimetre = 160 / 2.54;

/// Signe du balayage (CA-10) : un gros pouce vert pour accepter, une grosse croix rouge pour rejeter, sur un disque
/// blanc qui le détache du texte de la carte. Purement visuel : la décision est annoncée par le bandeau.
class SigneBalayage extends StatelessWidget {
  const SigneBalayage({super.key, required this.accepter, required this.nettete});
  final bool accepter;

  /// De 0,25 (le geste commence) à 1 (lâcher la carte décide).
  final double nettete;

  @override
  Widget build(BuildContext context) {
    final couleur = accepter ? CouleursStrata.vertFonce : CouleursStrata.danger;
    return ExcludeSemantics(
      child: Opacity(
        opacity: nettete,
        child: Transform.scale(
          scale: .8 + .2 * nettete,
          child: Container(
            width: 132,
            height: 132,
            decoration: BoxDecoration(
              color: CouleursStrata.fond.withValues(alpha: .92),
              shape: BoxShape.circle,
              border: Border.all(color: couleur, width: 4),
              boxShadow: [BoxShadow(color: CouleursStrata.ombre.withValues(alpha: .25), blurRadius: 16)],
            ),
            child: Icon(accepter ? Icons.thumb_up : Icons.close, size: 76, color: couleur),
          ),
        ),
      ),
    );
  }
}

/// « Valider », fixé en bas comme les boutons de décision (maquette de l'écran Vérification, A10 ; US-10 CA-1).
class _BarreValider extends StatelessWidget {
  const _BarreValider({required this.valider, this.libelle = 'Valider', this.icone});
  final VoidCallback? valider;
  final String libelle;
  final IconData? icone;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    key: const ValueKey('barre-valider'),
    decoration: BoxDecoration(
      color: CouleursStrata.fond,
      border: Border(top: BorderSide(color: CouleursStrata.filet)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: valider,
          icon: Icon(icone ?? Icons.verified),
          label: Text(libelle),
        ),
      ),
    ),
  );
}

/// Toutes les cartes sont vérifiées : un feu d'artifice (essai du 27/11), le récapitulatif (US-10 CA-1) et ce
/// que fera la validation. Le récapitulatif et « Valider » viendront avec US-10.
class _Fin extends StatelessWidget {
  const _Fin({required this.avancement});
  final Avancement avancement;

  @override
  Widget build(BuildContext context) {
    String n(int nb, String mot) => nb > 1 ? '$nb ${mot}s' : '$nb $mot';
    final textes = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FeuArtifice(),
            const SizedBox(height: 12),
            Text(
              'Toutes les cartes sont vérifiées',
              textAlign: TextAlign.center,
              style: textes.headlineSmall?.copyWith(color: CouleursStrata.marine),
            ),
            const SizedBox(height: 8),
            Text(
              '${n(avancement.total, 'carte')} : ${n(avancement.acceptees, 'acceptée')}, '
              '${n(avancement.rejetees, 'rejetée')}',
              textAlign: TextAlign.center,
              style: textes.bodyLarge,
            ),
            const SizedBox(height: 12),
            Text(
              avancement.apports
                  ? 'Les cartes acceptées entrent en révision dès maintenant.'
                  : avancement.acceptees == 0
                  ? 'Aucune carte acceptée : validé, le module portera la mention « sans carte » et ne bloquera pas '
                        'le suivant.'
                  : 'Valider le module rend les décisions définitives et fait entrer les cartes acceptées en révision.',
              textAlign: TextAlign.center,
              style: textes.bodyMedium?.copyWith(color: CouleursStrata.texte),
            ),
          ],
        ),
      ),
    );
  }
}

/// La carte décidée quitte l'écran du côté choisi, en s'inclinant, puis disparaît (essai du 27/11).
class _Depart extends StatelessWidget {
  const _Depart({required this.depart, required this.sens, required this.fin, required this.child});
  final double depart;
  final int sens;
  final VoidCallback fin;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final largeur = MediaQuery.sizeOf(context).width;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: depart, end: sens * largeur * 1.3),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeIn,
      onEnd: fin,
      builder: (_, x, carte) => Transform(
        alignment: const Alignment(0, 1.4),
        transform: Matrix4.translationValues(x, 0, 0)..rotateZ(x / largeur * 0.25),
        child: carte,
      ),
      child: ExcludeSemantics(child: child),
    );
  }
}

/// La carte suivante apparaît : un fondu et un léger grossissement, sans glisser (essai du 27/11).
class _Apparition extends StatelessWidget {
  const _Apparition({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      builder: (_, t, carte) => Opacity(
        opacity: t,
        child: Transform.scale(scale: .95 + .05 * t, child: carte),
      ),
      child: child,
    );
  }
}
