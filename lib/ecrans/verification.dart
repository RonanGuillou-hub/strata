import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../donnees/depot_verification.dart';
import '../theme/couleurs_strata.dart';
import 'notification.dart';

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
  });

  final int moduleId;
  final String nomModule;
  final DepotVerification depot;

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

  Future<void> _charger() async {
    final depot = widget.depot;
    final (carte, avancement, motifs) = await (
      depot.prochaine(widget.moduleId),
      depot.avancement(widget.moduleId),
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
      backgroundColor: CouleursStrata.blanc,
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
      backgroundColor: CouleursStrata.blanc,
      builder: (_) => _VoletPaliers(carte: carte),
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
      await widget.depot.annulerDerniere(widget.moduleId);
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
            Text(cartes, style: const TextStyle(fontSize: 14, color: CouleursStrata.texte)),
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
        leading: assistant == null
            ? null
            : IconButton(
                tooltip: 'Fermer l’assistant',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
        title: Text(widget.nomModule, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          // Grisée tant qu'aucune carte n'est décidée ; disponible aussi sur l'écran de fin, avant de valider.
          IconButton(
            key: const ValueKey('annuler-derniere'),
            tooltip: 'Annuler la dernière décision',
            icon: const Icon(Icons.undo),
            onPressed: (avancement?.verifiees ?? 0) > 0 && !(avancement?.moduleValide ?? true) && !_occupe
                ? _annuler
                : null,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (assistant != null) JaugeAssistant(etape: assistant, titre: 'Vérification des cartes'),
          if (avancement != null) _Compteur(avancement: avancement),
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
                                  corriger: _occupe ? null : _corrigerPalier,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _VueSection(
                            key: _cleSection,
                            section: c.section,
                            ouverte: _sectionOuverte,
                            basculer: _basculerSection,
                          ),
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
                        child: _VueCarte(carte: carte, corriger: null),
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
    decoration: const BoxDecoration(
      color: CouleursStrata.blanc,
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
      color: CouleursStrata.marine,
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

/// Avancement de la vérification (CA-4), annoncé au lecteur d'écran quand il change.
class _Compteur extends StatelessWidget {
  const _Compteur({required this.avancement});
  final Avancement avancement;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: CouleursStrata.blanc,
      border: Border(bottom: BorderSide(color: CouleursStrata.filet)),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(liveRegion: true, child: Text(avancement.texte, style: Theme.of(context).textTheme.bodyLarge)),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: avancement.total == 0 ? 0 : avancement.verifiees / avancement.total,
              minHeight: 6,
              color: CouleursStrata.marine,
              backgroundColor: CouleursStrata.grisClair,
            ),
          ),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------------------------------------- carte

const _paliers = {
  'simple': (Icons.signal_cellular_alt_1_bar, 'Simple', 'Une définition, un fait à retenir.'),
  'intermediaire': (
    Icons.signal_cellular_alt_2_bar,
    'Intermédiaire',
    'Relier deux notions, savoir quand les appliquer.',
  ),
  'expert': (Icons.signal_cellular_alt, 'Expert', 'Raisonner sur un cas, repérer un piège.'),
};

/// La carte en entier (CA-1) : type, palier et « Corriger » (crayon), question, réponse ou propositions, éclaircissement.
class _VueCarte extends StatelessWidget {
  const _VueCarte({super.key, required this.carte, required this.corriger});
  final CarteAVerifier carte;
  final VoidCallback? corriger;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final (iconePalier, palier, _) = _paliers[carte.palierAffiche]!;
    return Material(
      color: CouleursStrata.blanc,
      elevation: 1,
      shadowColor: CouleursStrata.marine.withValues(alpha: .3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: CouleursStrata.filet),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // « Corriger » : icône seule, fixée à droite (essai du 27/11 : le bouton avec son libellé passait à la
            // ligne) ; exception à la charte des boutons, comme les cadres de réglages.
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _Etiquette(
                        icone: carte.qcm ? Icons.checklist : Icons.short_text,
                        libelle: carte.qcm ? 'QCM' : 'Question ouverte',
                        fond: CouleursStrata.etatGris,
                      ),
                      Semantics(
                        label: 'Palier : $palier${carte.palierCorrige != null ? ', corrigé' : ''}',
                        excludeSemantics: true,
                        child: _Etiquette(
                          icone: iconePalier,
                          libelle: palier,
                          fond: CouleursStrata.etatBleu,
                          note: carte.palierCorrige != null ? 'corrigé' : null,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  key: const ValueKey('corriger'),
                  tooltip: 'Corriger le palier',
                  style: IconButton.styleFrom(
                    backgroundColor: CouleursStrata.marine,
                    foregroundColor: CouleursStrata.blanc,
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: corriger,
                  icon: const Icon(Icons.edit),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              carte.question,
              style: textes.titleLarge?.copyWith(fontSize: 21, height: 1.3, color: CouleursStrata.marine),
            ),
            const SizedBox(height: 14),
            if (carte.qcm) ...[
              const _Rubrique('Propositions'),
              for (final p in carte.propositions) _Proposition(texte: p, juste: p == carte.reponse),
            ] else ...[
              const _Rubrique('Réponse'),
              Text(carte.reponse, style: textes.bodyLarge),
            ],
            const SizedBox(height: 14),
            const _Rubrique('En savoir plus'),
            _TexteAvecCode(eclaircissement(carte.eclaircissement)),
          ],
        ),
      ),
    );
  }
}

/// L'éclaircissement sans le libellé « En savoir plus : » qui l'ouvre souvent : la rubrique le porte déjà.
String eclaircissement(String texte) {
  final sans = texte.replaceFirst(RegExp(r'^\s*En savoir plus\s*:\s*', caseSensitive: false), '');
  return sans.isEmpty ? sans : sans[0].toUpperCase() + sans.substring(1);
}

class _Rubrique extends StatelessWidget {
  const _Rubrique(this.titre);
  final String titre;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      titre.toUpperCase(),
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: CouleursStrata.texte),
    ),
  );
}

/// Étiquette d'information (type, palier) : coins presque carrés et fond pâle, comme les étiquettes d'état.
class _Etiquette extends StatelessWidget {
  const _Etiquette({required this.icone, required this.libelle, required this.fond, this.note});
  final IconData icone;
  final String libelle;
  final Color fond;
  final String? note;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(4)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icone, size: 17, color: CouleursStrata.marine),
        const SizedBox(width: 6),
        Text(
          libelle,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: CouleursStrata.marine),
        ),
        if (note != null) ...[
          const Text(' · ', style: TextStyle(fontSize: 13, color: CouleursStrata.marine)),
          Text(note!, style: const TextStyle(fontSize: 13, color: CouleursStrata.marine)),
        ],
      ],
    ),
  );
}

/// Une proposition d'un QCM ; la bonne est marquée par une icône et la mention « Bonne réponse » (CA-12).
class _Proposition extends StatelessWidget {
  const _Proposition({required this.texte, required this.juste});
  final String texte;
  final bool juste;

  @override
  Widget build(BuildContext context) => Container(
    key: juste ? const ValueKey('juste') : null,
    margin: const EdgeInsets.only(bottom: 6),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
    decoration: BoxDecoration(
      color: juste ? CouleursStrata.vertClair : null,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: juste ? CouleursStrata.vertFonce : CouleursStrata.filet, width: juste ? 1.5 : 1),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          juste ? Icons.check_circle : Icons.radio_button_unchecked,
          size: 20,
          color: juste ? CouleursStrata.vertFonce : CouleursStrata.grisMoyen,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(texte, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15)),
              if (juste)
                const Text(
                  'Bonne réponse',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: CouleursStrata.vertTexte),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Un texte qui peut contenir des extraits de code entre ``` : chaque extrait va dans un bloc à chasse fixe,
/// qui passe à la ligne au lieu de défiler de côté (remarque d'US-07).
class _TexteAvecCode extends StatelessWidget {
  const _TexteAvecCode(this.texte);
  final String texte;

  @override
  Widget build(BuildContext context) {
    final morceaux = <Widget>[];
    var debut = 0;
    for (final m in RegExp(r'```[\w+-]*\n?([\s\S]*?)```').allMatches(texte)) {
      _ajouterTexte(context, morceaux, texte.substring(debut, m.start));
      morceaux.add(_BlocCode(m.group(1)!.trimRight()));
      debut = m.end;
    }
    _ajouterTexte(context, morceaux, texte.substring(debut));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: morceaux);
  }

  void _ajouterTexte(BuildContext context, List<Widget> morceaux, String bout) {
    final propre = bout.trim();
    if (propre.isEmpty) return;
    morceaux.add(Text(propre, style: Theme.of(context).textTheme.bodyLarge));
  }
}

class _BlocCode extends StatelessWidget {
  const _BlocCode(this.code);
  final String code;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: CouleursStrata.codeFond,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: CouleursStrata.codeFilet),
    ),
    child: Text(
      code,
      style: const TextStyle(fontFamily: 'monospace', fontSize: 13, height: 1.45, color: CouleursStrata.codeTexte),
    ),
  );
}

// -------------------------------------------------------------------------------------------- section

/// La section d'origine, repliée sous la carte ; elle se déplie sur place (CA-12, EF-06).
class _VueSection extends StatelessWidget {
  const _VueSection({super.key, required this.section, required this.ouverte, required this.basculer});
  final SectionOrigine section;
  final bool ouverte;
  final VoidCallback basculer;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return Material(
      color: CouleursStrata.blanc,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: CouleursStrata.filet),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: basculer,
            child: Semantics(
              button: true,
              expanded: ouverte,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 64),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: CouleursStrata.grisClair,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          section.typeRessource == 'notebook' ? Icons.data_object : Icons.picture_as_pdf_outlined,
                          color: CouleursStrata.marine,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Section d’origine', style: textes.bodySmall?.copyWith(color: CouleursStrata.texte)),
                            Text(
                              section.titre ?? section.fichier,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: textes.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              section.fichier,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textes.bodySmall?.copyWith(color: CouleursStrata.texte),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: Icon(ouverte ? Icons.expand_less : Icons.expand_more, color: CouleursStrata.marine),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (ouverte)
            DecoratedBox(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: CouleursStrata.filet)),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: _TexteAvecCode(section.contenu),
              ),
            ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------------------------------------- volets

class _TeteVolet extends StatelessWidget {
  const _TeteVolet(this.titre);
  final String titre;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 8, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(titre, style: Theme.of(context).textTheme.titleLarge?.copyWith(color: CouleursStrata.marine)),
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

/// Une ligne de choix d'un volet : icône, libellé et explication ; un seul appui suffit.
class _Choix extends StatelessWidget {
  const _Choix({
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
  final VoidCallback choisir;
  final Widget? fin;
  final bool actuel;

  @override
  Widget build(BuildContext context) => Material(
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
              Icon(icone, color: CouleursStrata.marine),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      libelle,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
                    ),
                    Text(explication, style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              ),
              ?fin,
            ],
          ),
        ),
      ),
    ),
  );
}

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
          const _TeteVolet('Pourquoi la rejeter ?'),
          for (final m in motifs)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: _Choix(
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
class _VoletPaliers extends StatelessWidget {
  const _VoletPaliers({required this.carte});
  final CarteAVerifier carte;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _TeteVolet('Corriger le palier'),
          for (final MapEntry(key: code, value: (icone, libelle, explication)) in _paliers.entries)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: _Choix(
                icone: icone,
                libelle: libelle,
                explication: explication,
                actuel: code == carte.palierAffiche,
                choisir: () => Navigator.of(context).pop(code),
                fin: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (code == carte.palier)
                      Container(
                        margin: const EdgeInsets.only(left: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          border: Border.all(color: CouleursStrata.marine),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'Proposé',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
                        ),
                      ),
                    if (code == carte.palierAffiche)
                      const Padding(
                        padding: EdgeInsets.only(left: 8),
                        child: Icon(Icons.check, color: CouleursStrata.marine, semanticLabel: 'palier actuel'),
                      ),
                  ],
                ),
              ),
            ),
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
              color: CouleursStrata.blanc.withValues(alpha: .92),
              shape: BoxShape.circle,
              border: Border.all(color: couleur, width: 4),
              boxShadow: [BoxShadow(color: CouleursStrata.marine.withValues(alpha: .25), blurRadius: 16)],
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
  const _BarreValider({required this.valider});
  final VoidCallback? valider;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    key: const ValueKey('barre-valider'),
    decoration: const BoxDecoration(
      color: CouleursStrata.blanc,
      border: Border(top: BorderSide(color: CouleursStrata.filet)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: valider,
          icon: const Icon(Icons.verified),
          label: const Text('Valider'),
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
              avancement.acceptees == 0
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

/// Un feu d'artifice simple, joué une fois (1,6 s) : trois gerbes aux couleurs de Strata. Si le téléphone demande
/// de réduire les animations, seule l'icône de fête est montrée (accessibilité).
class FeuArtifice extends StatefulWidget {
  const FeuArtifice({super.key});

  @override
  State<FeuArtifice> createState() => _EtatFeuArtifice();
}

class _EtatFeuArtifice extends State<FeuArtifice> with SingleTickerProviderStateMixin {
  late final _temps = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && !_temps.isAnimating && _temps.value == 0) _temps.forward();
  }

  @override
  void dispose() {
    _temps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return const Icon(Icons.celebration, key: ValueKey('feu-fixe'), size: 56, color: CouleursStrata.ambre);
    }
    return ExcludeSemantics(
      child: SizedBox(
        key: const ValueKey('feu-artifice'),
        width: 200,
        height: 130,
        child: AnimatedBuilder(
          animation: _temps,
          // Les gerbes, puis l'icône de fête qui reste une fois le feu éteint.
          builder: (_, _) => CustomPaint(
            painter: _Gerbes(_temps.value),
            child: Center(
              child: Opacity(
                opacity: ((_temps.value - .55) / .45).clamp(0.0, 1.0),
                child: const Icon(Icons.celebration, size: 56, color: CouleursStrata.ambre),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Gerbes extends CustomPainter {
  _Gerbes(this.t);

  /// Avancement de l'animation, de 0 à 1.
  final double t;

  /// (centre relatif, départ, couleur) de chaque gerbe.
  static const _gerbes = [
    (Offset(.5, .42), 0.0, CouleursStrata.ambre),
    (Offset(.24, .55), .18, CouleursStrata.vertVif),
    (Offset(.76, .5), .32, CouleursStrata.orange),
  ];
  static const _eclats = 16;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (centre, depart, couleur) in _gerbes) {
      // Chaque gerbe dure 60 % de l'animation, à partir de son départ.
      final u = ((t - depart) / .6).clamp(0.0, 1.0);
      if (u == 0 || u == 1) continue;
      final origine = Offset(centre.dx * size.width, centre.dy * size.height);
      final rayon = size.height * .42 * Curves.easeOut.transform(u);
      final peinture = Paint()
        ..color = couleur.withValues(alpha: 1 - u)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3;
      for (var i = 0; i < _eclats; i++) {
        final angle = 2 * math.pi * i / _eclats;
        final direction = Offset(math.cos(angle), math.sin(angle));
        // La gravité fait retomber les éclats en fin de course.
        final chute = Offset(0, 18 * u * u);
        final bout = origine + direction * rayon + chute;
        final queue = origine + direction * rayon * .7 + chute * .7;
        canvas.drawLine(queue, bout, peinture);
      }
    }
  }

  @override
  bool shouldRepaint(_Gerbes ancien) => ancien.t != t;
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
