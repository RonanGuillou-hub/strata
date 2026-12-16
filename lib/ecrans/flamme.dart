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

/// La flamme du haut (US-92 CA-4) : l'icône et le nombre, sur les trois onglets ; fond rouge clair quand la flamme
/// est repartie de 0, « ! » ambre tant que le jour de grâce est pris. Un appui ouvre le volet (CA-8). À l'ouverture,
/// une bulle dessous annonce le jour de grâce ou le retour à 0, quelques secondes (CA-7).
class FlammeDuHaut extends StatefulWidget {
  const FlammeDuHaut({super.key, required this.flammes});
  final Flammes flammes;

  @override
  State<FlammeDuHaut> createState() => _EtatFlammeDuHaut();
}

class _EtatFlammeDuHaut extends State<FlammeDuHaut> {
  final _bulle = OverlayPortalController();
  final _lien = LayerLink();
  Timer? _minuteur;

  /// La bulle ne s'ouvre qu'une fois par lancement de l'accueil.
  var _annoncee = false;

  @override
  void initState() {
    super.initState();
    _annoncer();
  }

  @override
  void didUpdateWidget(FlammeDuHaut ancien) {
    super.didUpdateWidget(ancien);
    _annoncer();
  }

  void _annoncer() {
    if (_annoncee || widget.flammes.annonce == null) return;
    _annoncee = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _bulle.show();
      _minuteur = Timer(dureeAnnonce, () {
        if (mounted && _bulle.isShowing) _bulle.hide();
      });
    });
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    super.dispose();
  }

  void _ouvrirVolet() {
    if (_bulle.isShowing) _bulle.hide();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => VoletFlammes(flammes: widget.flammes),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.flammes;
    final perdue = f.flammePerdue && f.total == 0;
    final pastille = Semantics(
      button: true,
      label: libelleFlamme(f),
      excludeSemantics: true,
      child: Material(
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
                  Icon(
                    Icons.local_fire_department,
                    size: 24,
                    color: perdue ? CouleursStrata.danger : CouleursStrata.ambre,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _nombre(f.total),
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
                      child: const Text(
                        '!',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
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
              child: BulleFlamme(annonce: f.annonce ?? Annonce.jourDeGrace, joursSansSeance: f.joursSansSeance),
            ),
          ),
        ),
        child: pastille,
      ),
    );
  }
}

/// La bulle d'annonce, sous la flamme (US-92 CA-7) : carte blanche, icône dans un rond, titre et phrase.
class BulleFlamme extends StatelessWidget {
  const BulleFlamme({super.key, required this.annonce, this.joursSansSeance = 0});
  final Annonce annonce;
  final int joursSansSeance;

  @override
  Widget build(BuildContext context) {
    final remise = annonce == Annonce.remiseAZero;
    final titre = remise ? 'Flamme repartie de 0' : 'Jour de grâce utilisé';
    final texte = remise
        ? '${joursSansSeance > 1 ? '$joursSansSeance jours sans séance' : 'Un jour sans séance, après le jour de grâce'}. '
              'Révisez aujourd’hui pour la rallumer.'
        : 'Hier sans séance, votre suite continue. Prochain oubli : retour à 0.';
    return Semantics(
      liveRegion: true,
      label: '$titre. $texte',
      excludeSemantics: true,
      child: Material(
        key: const ValueKey('bulle-flamme'),
        color: CouleursStrata.blanc,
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
                  child: Column(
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
                      Text(texte, style: const TextStyle(fontSize: 14, height: 1.3, color: CouleursStrata.texte)),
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
            child: Text(texte, style: const TextStyle(fontSize: 15, height: 1.35, color: CouleursStrata.texte)),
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
            child: Text(libelle, style: const TextStyle(fontSize: 15, color: CouleursStrata.marine)),
          ),
          Text(
            valeur,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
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
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: CouleursStrata.orange),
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
                              style: const TextStyle(fontSize: 14, color: CouleursStrata.texteSecondaire),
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
