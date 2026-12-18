// Flammes (US-92, maquette « us-92-flammes », version 2) : la flamme et son nombre dans la barre du haut, la bulle
// d'annonce à l'ouverture, le volet qui explique la règle, et la pastille du gain sur la carte du jour.
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../regles/flammes.dart';
import '../theme/couleurs_strata.dart';
import 'volet.dart' show TeteVolet;

/// Combien de temps la bulle d'annonce reste ouverte (US-92 CA-7, « quelques secondes »).
const dureeAnnonce = Duration(seconds: 6);

String _nombre(int n) {
  final t = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < t.length; i++) {
    if (i > 0 && (t.length - i) % 3 == 0) b.write(' ');
    b.write(t[i]);
  }
  return b.toString();
}

String _flammes(int n) => '${_nombre(n)} ${n > 1 ? 'flammes' : 'flamme'}';

/// « 72 flammes gagnées », « 1 flamme gagnée », « 72 flammes à gagner » (lecteur d'écran).
String flammesDites(int n, {required bool aGagner}) =>
    aGagner ? '${_flammes(n)} à gagner' : (n > 1 ? '${_nombre(n)} flammes gagnées' : '$n flamme gagnée');

String _jours(int n) => '$n ${n > 1 ? 'jours' : 'jour'}';

/// Ce que lit le lecteur d'écran sur la flamme du haut (US-92 CA-11).
String libelleFlamme(Flammes f) => [
  _flammes(f.total),
  '${_jours(f.suite)} de suite',
  f.revisAujourdhui ? 'séance du jour faite' : 'séance du jour à faire',
  if (f.graceEnCours) 'jour de grâce pris',
].join(', ');

/// Combien de temps dure l'animation du gain (US-93 CA-1) : 2,5 secondes, après l'essai du 17/12 où 1,2 seconde
/// passait inaperçue.
const dureeGainFlammes = Duration(milliseconds: 2500);

/// L'attente avant l'animation : que l'écran de la séance ait fini de se fermer (essai du 17/12).
const delaiGainFlammes = Duration(milliseconds: 500);

/// La part de l'animation où le « +72 » vole de la carte de la séance à la flamme du haut ; le compteur part à
/// son arrivée (demande du 18/12 : comme un ajout dans un compteur).
const partVolGainFlammes = 0.4;

/// Le bouton « Révisions » du menu du bas : le départ du « +72 » qui vole vers la flamme du haut (demande du 18/12).
final departGainFlammes = GlobalKey(debugLabel: 'onglet Révisions');

/// La flamme du haut (US-92 CA-4) : l'icône et le nombre, sur les trois onglets ; fond rouge clair quand la flamme
/// est repartie de 0, « ! » ambre tant que le jour de grâce est pris. Un appui ouvre le volet (CA-8). À l'ouverture,
/// une bulle dessous annonce le jour de grâce ou le retour à 0, quelques secondes (CA-7). Au retour d'une séance qui
/// rapporte des flammes, le gain s'anime (US-93, variante B « avec éclat ») : la flamme grossit, le nombre compte de
/// l'ancien total au nouveau, « +72 » s'élève et s'efface, un halo ambre et des étincelles partent de la flamme.
class FlammeDuHaut extends StatefulWidget {
  const FlammeDuHaut({super.key, required this.flammes});
  final Flammes flammes;

  @override
  State<FlammeDuHaut> createState() => _EtatFlammeDuHaut();
}

class _EtatFlammeDuHaut extends State<FlammeDuHaut> with SingleTickerProviderStateMixin {
  final _bulle = OverlayPortalController();

  /// Le « +72 » qui s'envole, dessiné au-dessus de tout : il passe sur les icônes de droite (essai du 17/12 : vers
  /// le haut, il disparaissait sous la barre d'état d'Android).
  final _envol = OverlayPortalController();
  final _lien = LayerLink();
  Timer? _minuteur;
  Timer? _depart;
  late final _gain = AnimationController(vsync: this, duration: dureeGainFlammes)..addStatusListener(_finGain);

  /// La bulle ne s'ouvre qu'une fois par lancement de l'accueil.
  var _annoncee = false;

  /// Ce que dit la bulle ouverte.
  var _annonce = Annonce.jourDeGrace;

  /// Le total d'avant la séance, pendant l'animation ; null sinon.
  int? _depuis;

  /// Le gain qu'annonce le lecteur d'écran (US-93 CA-5), jusqu'à la fin de l'animation ; null sinon.
  int? _gainDit;

  /// Le vol du « +72 » (CA-1) : de la pastille de la carte de la séance au centre de la flamme, dans le repère de
  /// l'écran ; null quand aucune pastille n'est à l'écran (autre onglet) : il descend alors sous la flamme.
  (Offset, Offset)? _vol;

  @override
  void initState() {
    super.initState();
    _annoncer();
  }

  @override
  void didUpdateWidget(FlammeDuHaut ancien) {
    super.didUpdateWidget(ancien);
    final avant = ancien.flammes.total;
    final apres = widget.flammes.total;
    // Seul un total qui monte s'anime : rien pour une séance sans gain ni pour une flamme repartie de 0 (US-93 CA-2).
    if (apres > avant) _jouerGain(avant, apres - avant);
    _annoncer();
  }

  void _annoncer() {
    final annonce = widget.flammes.annonce;
    if (_annoncee || annonce == null) return;
    _annoncee = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _montrer(annonce));
  }

  void _montrer(Annonce annonce) {
    if (!mounted) return;
    _minuteur?.cancel();
    setState(() => _annonce = annonce);
    _bulle.show();
    _minuteur = Timer(dureeAnnonce, () {
      if (mounted && _bulle.isShowing) _bulle.hide();
    });
  }

  void _jouerGain(int depuis, int gain) {
    if (_bulle.isShowing) _bulle.hide();
    _gainDit = gain;
    // Android demande de supprimer les animations : le nombre change d'un coup (US-93 CA-4).
    if (MediaQuery.disableAnimationsOf(context)) {
      _depuis = null;
      _gain.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) => _finGain(AnimationStatus.completed));
      return;
    }
    // Le nombre reste à l'ancien total pendant que l'écran de la séance se ferme, puis l'animation part.
    _depuis = depuis;
    _gain.value = 0;
    _depart?.cancel();
    _depart = Timer(delaiGainFlammes, () {
      if (!mounted) return;
      setState(() => _vol = _trajet());
      _envol.show();
      _gain.forward(from: 0);
    });
  }

  /// Le trajet du « +72 », toujours vers la flamme : du bouton « Révisions » du menu du bas, sinon du bas de l'écran.
  (Offset, Offset)? _trajet() {
    final ecran = Overlay.of(context).context.findRenderObject() as RenderBox?;
    final ici = context.findRenderObject() as RenderBox?;
    if (ecran == null || ici == null || !ici.hasSize || !ecran.hasSize) return null;
    Offset centre(RenderBox b) => b.localToGlobal(b.size.center(Offset.zero), ancestor: ecran);
    final bouton = departGainFlammes.currentContext?.findRenderObject();
    final debut = bouton is RenderBox && bouton.attached && bouton.hasSize
        ? centre(bouton)
        : Offset(ecran.size.width / 2, ecran.size.height - 48);
    return (debut, centre(ici));
  }

  /// Le temps du compteur, de l'éclat et de la flamme qui grossit : après le vol, s'il y en a un.
  double get _kCompteur =>
      _vol == null ? _gain.value : ((_gain.value - partVolGainFlammes) / (1 - partVolGainFlammes)).clamp(0.0, 1.0);

  /// Après le gain, la bulle du multiplicateur atteint ce jour-là (US-93 CA-3).
  void _finGain(AnimationStatus etat) {
    if (etat != AnimationStatus.completed || !mounted) return;
    if (_envol.isShowing) _envol.hide();
    setState(() {
      _depuis = null;
      _gainDit = null;
      _vol = null;
    });
    final palier = widget.flammes.palierAtteint;
    if (palier != null) _montrer(palier);
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    _depart?.cancel();
    _gain.dispose();
    super.dispose();
  }

  void _ouvrirVolet() {
    if (_bulle.isShowing) _bulle.hide();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: CouleursStrata.fond,
      builder: (_) => VoletFlammes(flammes: widget.flammes),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.flammes;
    final perdue = f.flammePerdue && f.total == 0;
    final gainDit = _gainDit;
    final pastille = Semantics(
      button: true,
      // Pendant le gain, la flamme dit « 72 flammes gagnées, 720 au total », annoncé aussitôt (US-93 CA-5).
      label: gainDit == null
          ? libelleFlamme(f)
          : '${flammesDites(gainDit, aGagner: false)}, ${_nombre(f.total)} au total',
      liveRegion: gainDit != null,
      excludeSemantics: true,
      child: AnimatedBuilder(animation: _gain, builder: (context, _) => _dessiner(f, perdue)),
    );
    return CompositedTransformTarget(
      link: _lien,
      child: OverlayPortal(
        controller: _bulle,
        overlayChildBuilder: (_) => CompositedTransformFollower(
          link: _lien,
          targetAnchor: Alignment.bottomRight,
          followerAnchor: Alignment.topRight,
          offset: const Offset(24, 8),
          // La bulle n'arrête pas les appuis : elle s'en va seule, sans gêner l'écran dessous.
          child: IgnorePointer(
            child: Align(
              alignment: Alignment.topRight,
              child: BulleFlamme(annonce: _annonce, joursSansSeance: f.joursSansSeance),
            ),
          ),
        ),
        child: OverlayPortal(
          controller: _envol,
          overlayChildBuilder: (_) => _vol != null
              ? IgnorePointer(
                  child: AnimatedBuilder(animation: _gain, builder: (context, _) => _gainQuiVole(f)),
                )
              : CompositedTransformFollower(
                  link: _lien,
                  targetAnchor: Alignment.bottomCenter,
                  followerAnchor: Alignment.topCenter,
                  child: IgnorePointer(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: AnimatedBuilder(animation: _gain, builder: (context, _) => _gainQuiSEnvole(f)),
                    ),
                  ),
                ),
          child: pastille,
        ),
      ),
    );
  }

  /// « +72 » part du bouton « Révisions », monte en courbe jusqu'à la flamme en rapetissant, et s'y
  /// fond ; le compteur part à son arrivée (demande du 18/12).
  Widget _gainQuiVole(Flammes f) {
    final (depart, arrivee) = _vol!;
    final depuis = _depuis;
    final k = (_gain.value / partVolGainFlammes).clamp(0.0, 1.0);
    if (depuis == null || k >= 1) return const SizedBox.shrink();
    final t = Curves.easeInOutCubic.transform(k);
    // Une courbe : il s'écarte un peu vers la gauche avant de rejoindre la flamme.
    final ecart = 40 * 4 * t * (1 - t);
    final position = Offset.lerp(depart, arrivee, t)! + Offset(-ecart, 0);
    final visible = k > 0.85 ? (1 - k) / 0.15 : 1.0;
    return Stack(
      children: [
        Positioned(
          left: position.dx,
          top: position.dy,
          child: FractionalTranslation(
            translation: const Offset(-0.5, -0.5),
            child: Transform.scale(
              scale: 1 - 0.35 * t,
              child: Opacity(
                opacity: visible.clamp(0.0, 1.0),
                child: DecoratedBox(
                  decoration: BoxDecoration(color: CouleursStrata.barre, borderRadius: BorderRadius.circular(999)),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 2, 10, 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.local_fire_department, size: 16, color: CouleursStrata.ambre),
                        const SizedBox(width: 2),
                        Text(
                          '+${_nombre(f.total - depuis)}',
                          key: const ValueKey('gain-qui-s-envole'),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                            color: CouleursStrata.ambre,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// « +72 » apparaît sous la flamme et descend à 45° vers la gauche, sur le bandeau, puis s'efface (US-93 CA-1 ;
  /// essais du 17/12 : vers le haut il passait sous la barre d'état, vers la droite il se voyait mal).
  Widget _gainQuiSEnvole(Flammes f) {
    final depuis = _depuis;
    if (depuis == null) return const SizedBox.shrink();
    final k = _gain.value;
    double entre(double debut, double fin, [Curve courbe = Curves.linear]) =>
        courbe.transform(((k - debut) / (fin - debut)).clamp(0.0, 1.0));
    final apparait = entre(0, 0.12, Curves.easeOutBack);
    final descente = 56 * entre(0.05, 1, Curves.easeInOut);
    final visible = k < 0.08 ? k / 0.08 : (k > 0.75 ? (1 - k) / 0.25 : 1.0);
    return Transform.translate(
      offset: Offset(-descente, descente),
      child: Transform.scale(
        scale: 0.6 + 0.4 * apparait,
        child: Opacity(
          opacity: visible.clamp(0.0, 1.0),
          child: DecoratedBox(
            decoration: BoxDecoration(color: CouleursStrata.barre, borderRadius: BorderRadius.circular(999)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text(
                '+${_nombre(f.total - depuis)}',
                key: const ValueKey('gain-qui-s-envole'),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: CouleursStrata.ambre),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// La pastille, et pendant le gain l'éclat et la flamme qui grossit.
  Widget _dessiner(Flammes f, bool perdue) {
    final depuis = _depuis;
    final k = _kCompteur;
    // Pendant le vol, la flamme attend : ni éclat ni étincelles avant l'arrivée du « +72 ».
    final enGain = depuis != null && k > 0;
    double entre(double debut, double fin, [Curve courbe = Curves.linear]) =>
        courbe.transform(((k - debut) / (fin - debut)).clamp(0.0, 1.0));
    final nombre = depuis != null
        ? depuis + ((f.total - depuis) * entre(0.05, 0.6, Curves.easeOutCubic)).round()
        : f.total;
    // La flamme grossit d'une moitié puis reprend sa taille, dans la première moitié de l'animation.
    final gonfle = k < 0.12 ? 1 + 0.9 * (k / 0.12) : 1 + 0.9 * (1 - entre(0.12, 0.45, Curves.easeOut));
    final icone = Transform.scale(
      scale: enGain ? gonfle : 1,
      alignment: const Alignment(0, 0.6),
      child: Icon(Icons.local_fire_department, size: 24, color: perdue ? CouleursStrata.danger : CouleursStrata.ambre),
    );
    final pastille = Material(
      key: const ValueKey('flamme'),
      color: perdue ? CouleursStrata.alerteFond : const Color(0x1FFFFFFF),
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: _ouvrirVolet,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40, minWidth: 48),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 12, 0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                icone,
                const SizedBox(width: 4),
                Text(
                  _nombre(nombre),
                  key: const ValueKey('nombre-flammes'),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: perdue ? CouleursStrata.dangerFonce : CouleursStrata.blanc,
                  ),
                ),
                if (f.graceEnCours) ...[
                  const SizedBox(width: 6),
                  Container(
                    key: const ValueKey('grace-prise'),
                    width: 18,
                    height: 18,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(color: CouleursStrata.ambre, shape: BoxShape.circle),
                    child: Text(
                      '!',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: CouleursStrata.surAmbre),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    if (!enGain) return pastille;
    // Le halo s'élargit et s'efface ; huit étincelles partent du centre de la flamme (variante B).
    final halo = entre(0, 0.6, Curves.easeOut);
    final eclat = entre(0, 0.45, Curves.easeOut);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          key: const ValueKey('eclat-flamme'),
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: CouleursStrata.ambre.withValues(
                      alpha: 0.7 * (halo < 0.35 ? halo / 0.35 : (1 - halo) / 0.65),
                    ),
                    spreadRadius: 24 * halo,
                  ),
                ],
              ),
            ),
          ),
        ),
        pastille,
        for (var i = 0; i < 8; i++)
          Positioned(
            left: 16 + 46 * eclat * _cos[i],
            top: 16 + 46 * eclat * _sin[i],
            child: IgnorePointer(
              child: Opacity(
                opacity: 1 - eclat,
                child: const DecoratedBox(
                  decoration: BoxDecoration(color: CouleursStrata.ambre, shape: BoxShape.circle),
                  child: SizedBox(width: 8, height: 8),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Les directions des huit étincelles, tous les 45 degrés.
const _cos = [1.0, 0.7071, 0.0, -0.7071, -1.0, -0.7071, 0.0, 0.7071];
const _sin = [0.0, 0.7071, 1.0, 0.7071, 0.0, -0.7071, -1.0, -0.7071];

/// La bulle d'annonce, sous la flamme (US-92 CA-7, US-93 CA-3) : carte blanche, icône dans un rond, titre et phrase.
class BulleFlamme extends StatelessWidget {
  const BulleFlamme({super.key, required this.annonce, this.joursSansSeance = 0});
  final Annonce annonce;
  final int joursSansSeance;

  @override
  Widget build(BuildContext context) {
    final remise = annonce == Annonce.remiseAZero;
    final (titre, texte) = switch (annonce) {
      Annonce.remiseAZero => (
        'Flamme repartie de 0',
        '${joursSansSeance > 1 ? '$joursSansSeance jours sans séance' : 'Un jour sans séance, après le jour de grâce'}. '
            'Révisez aujourd’hui pour la rallumer.',
      ),
      Annonce.jourDeGrace => (
        'Jour de grâce utilisé',
        'Hier sans séance, votre suite continue. Prochain oubli : retour à 0.',
      ),
      // Le multiplicateur atteint après la séance du jour (US-93 CA-3).
      Annonce.doublement => ('7 jours de suite', 'Vos flammes comptent double.'),
      Annonce.triplement => ('30 jours de suite', 'Vos flammes comptent triple.'),
    };
    return Semantics(
      liveRegion: true,
      label: '$titre. $texte',
      excludeSemantics: true,
      child: Material(
        key: const ValueKey('bulle-flamme'),
        color: CouleursStrata.fond,
        elevation: 6,
        shadowColor: const Color(0x55000000),
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 268,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: remise ? CouleursStrata.alerteFond : CouleursStrata.etatAmbre,
                  ),
                  child: Icon(
                    Icons.local_fire_department,
                    color: remise ? CouleursStrata.danger : CouleursStrata.ambreFonce,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  // À sa hauteur : sans cela, la colonne prenait tout l'écran (essai du 17/12).
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titre,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: remise ? CouleursStrata.dangerFonce : CouleursStrata.texte,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(texte, style: TextStyle(fontSize: 14, height: 1.3, color: CouleursStrata.texte)),
                    ],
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

/// Le volet des flammes (US-92 CA-8) : le total et les jours de suite, la règle en trois lignes, le multiplicateur
/// d'aujourd'hui, les jours avant le suivant et le record.
class VoletFlammes extends StatelessWidget {
  const VoletFlammes({super.key, required this.flammes});
  final Flammes flammes;

  @override
  Widget build(BuildContext context) {
    final f = flammes;
    final theme = Theme.of(context);
    Widget regle(IconData icone, String texte) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, size: 22, color: CouleursStrata.marine),
          const SizedBox(width: 12),
          Expanded(
            child: Text(texte, style: TextStyle(fontSize: 15, height: 1.35, color: CouleursStrata.texte)),
          ),
        ],
      ),
    );
    Widget encadre(String libelle, String valeur) => Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: CouleursStrata.etatBleu, borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          Expanded(
            child: Text(libelle, style: TextStyle(fontSize: 15, color: CouleursStrata.marine)),
          ),
          Text(
            valeur,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
          ),
        ],
      ),
    );
    final suivant = f.joursAvantSuivant;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TeteVolet('Vos flammes'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: CouleursStrata.orange),
                        child: const Icon(Icons.local_fire_department, size: 30, color: CouleursStrata.blanc),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _flammes(f.total),
                              style: theme.textTheme.headlineSmall?.copyWith(color: CouleursStrata.marine),
                            ),
                            Text(
                              '${_jours(f.suite)} de suite',
                              style: TextStyle(fontSize: 14, color: CouleursStrata.texteSecondaire),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  regle(
                    Icons.signal_cellular_alt,
                    'Chaque carte révisée rapporte son palier : simple 1, intermédiaire 2, expert 3, juste ou fausse.',
                  ),
                  regle(Icons.trending_up, 'Le tout est doublé dès 7 jours de suite, triplé dès 30 jours.'),
                  regle(
                    Icons.restart_alt,
                    'Un jour sans séance interrompt la suite : la flamme repart de 0. Un seul oubli sur 7 jours est '
                    'pardonné.',
                  ),
                  const SizedBox(height: 4),
                  encadre('Séance d’aujourd’hui', '×${f.multiplicateurDuJour}'),
                  if (suivant != null)
                    encadre(f.multiplicateurDuJour == 1 ? 'Doublé dans' : 'Triplé dans', _jours(suivant)),
                  encadre('Record', _flammes(f.record)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// La pastille du gain, dans le coin haut droit d'une séance de la carte du jour (US-92 CA-5, CA-6) : « +72 ».
class GainFlammes extends StatelessWidget {
  const GainFlammes(this.gain, {super.key, required this.aGagner});
  final int gain;

  /// La séance est à faire : le gain est à gagner ; sinon il est gagné.
  final bool aGagner;

  @override
  Widget build(BuildContext context) => Semantics(
    label: flammesDites(gain, aGagner: aGagner),
    excludeSemantics: true,
    child: Container(
      key: const ValueKey('gain-flammes'),
      // Gagné : sans fond et un peu plus petit (essai du 16/12) ; à gagner : en pastille.
      padding: aGagner ? const EdgeInsets.fromLTRB(8, 4, 12, 4) : EdgeInsets.zero,
      decoration: aGagner
          ? BoxDecoration(color: const Color(0x29FFFFFF), borderRadius: BorderRadius.circular(999))
          : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.local_fire_department, size: aGagner ? 22 : 18, color: CouleursStrata.ambre),
          const SizedBox(width: 4),
          // Gagné : pas en gras (essai du 16/12) ; à gagner : en gras, c'est l'enjeu.
          Text(
            '+${_nombre(gain)}',
            style: TextStyle(
              fontSize: aGagner ? 18 : 15,
              fontWeight: aGagner ? FontWeight.w700 : FontWeight.w400,
              color: CouleursStrata.blanc,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Le gain sur fond clair (séance de plus, fil des séances) : flamme orange et « +72 ».
class GainFlammesClair extends StatelessWidget {
  const GainFlammesClair(this.gain, {super.key, this.taille = 14});
  final int gain;
  final double taille;

  @override
  Widget build(BuildContext context) => Row(
    key: const ValueKey('gain-flammes'),
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.local_fire_department, size: taille + 4, color: CouleursStrata.orange),
      const SizedBox(width: 2),
      Text(
        '+${_nombre(gain)}',
        style: TextStyle(fontSize: taille, color: CouleursStrata.marine),
      ),
    ],
  );
}
