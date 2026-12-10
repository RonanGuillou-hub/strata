import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../donnees/base_strata.dart' show BasePlusRecente;
import '../theme/couleurs_strata.dart';

/// Écran de lancement (T-10, maquette validée le 26/11, variante A « Continuité ») : il succède à l'écran de
/// démarrage d'Android pendant l'ouverture de la base, puis laisse la place à l'accueil par un fondu.
///
/// Il reste au moins [dureeMinimale] (CA-2), montre une barre de progression si l'ouverture dépasse
/// [delaiProgression] (CA-5) et propose « Réessayer » si elle échoue, sans jamais effacer la base (CA-4). Une base
/// venue d'une version plus récente de Strata demande plutôt d'installer la dernière (T-18 CA-3).
class EcranLancement extends StatefulWidget {
  const EcranLancement({
    super.key,
    required this.ouvrir,
    required this.suite,
    this.dureeMinimale = const Duration(milliseconds: 500),
    this.delaiProgression = const Duration(milliseconds: 1500),
  });

  /// Ouvre la base (la crée ou la met à jour si besoin, T-04).
  final Future<Database> Function() ouvrir;

  /// L'écran qui suit, une fois la base ouverte : l'accueil.
  final Widget Function(Database base) suite;

  final Duration dureeMinimale;
  final Duration delaiProgression;

  @override
  State<EcranLancement> createState() => _EtatLancement();
}

class _EtatLancement extends State<EcranLancement> {
  Database? _base;
  Object? _erreur;
  bool _progression = false;
  Timer? _minuterie;

  @override
  void initState() {
    super.initState();
    _ouvrir();
  }

  @override
  void dispose() {
    _minuterie?.cancel();
    super.dispose();
  }

  Future<void> _ouvrir() async {
    _minuterie?.cancel();
    _minuterie = Timer(widget.delaiProgression, () {
      if (mounted) setState(() => _progression = true);
    });
    final minimum = Future<void>.delayed(widget.dureeMinimale);
    try {
      final base = await widget.ouvrir();
      await minimum;
      _minuterie?.cancel();
      if (mounted) setState(() => _base = base);
    } catch (erreur, pile) {
      _minuterie?.cancel();
      debugPrint('T-10 ouverture de la base impossible : $erreur\n$pile');
      if (mounted) setState(() => _erreur = erreur);
    }
  }

  void _reessayer() {
    setState(() {
      _erreur = null;
      _progression = false;
    });
    _ouvrir();
  }

  @override
  Widget build(BuildContext context) {
    final base = _base;
    final sansAnimation = MediaQuery.disableAnimationsOf(context);
    // Seul l'accueil apparaît en fondu, par-dessus l'écran de lancement qui reste opaque : en fondant les deux
    // à la fois, l'écran se grisait à mi-chemin (essai sur le téléphone, 26/11).
    return AnimatedSwitcher(
      duration: sansAnimation ? Duration.zero : const Duration(milliseconds: 250),
      transitionBuilder: (enfant, animation) =>
          enfant.key == const ValueKey('suite') ? FadeTransition(opacity: animation, child: enfant) : enfant,
      child: base != null
          ? KeyedSubtree(key: const ValueKey('suite'), child: widget.suite(base))
          : _VueLancement(
              key: const ValueKey('ecran-lancement'),
              erreur: _erreur != null,
              plusRecente: _erreur is BasePlusRecente,
              progression: _progression,
              reessayer: _reessayer,
            ),
    );
  }
}

class _VueLancement extends StatelessWidget {
  const _VueLancement({
    super.key,
    required this.erreur,
    required this.plusRecente,
    required this.progression,
    required this.reessayer,
  });

  final bool erreur;

  /// La base vient d'une version plus récente : réessayer n'y changerait rien (T-18 CA-3).
  final bool plusRecente;
  final bool progression;
  final VoidCallback reessayer;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: CouleursStrata.blanc,
      body: Stack(
        children: [
          Positioned.fill(
            child: erreur
                ? MarqueStrata(
                    remonter: 89,
                    devise: false,
                    apparition: false,
                    dessous: Semantics(
                      liveRegion: true,
                      container: true,
                      child: Column(
                        children: [
                          const Icon(Icons.error_outline, size: 32, color: CouleursStrata.danger),
                          const SizedBox(height: 10),
                          Text(
                            'Impossible d’ouvrir vos cours',
                            textAlign: TextAlign.center,
                            style: textes.titleLarge!.copyWith(color: CouleursStrata.texte),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            plusRecente
                                ? 'Vos données viennent d’une version plus récente de Strata. Installez la dernière '
                                      'version depuis App Tester.'
                                : 'Vos cours ne sont pas effacés. Réessayez ; si l’erreur revient, redémarrez le '
                                      'téléphone.',
                            textAlign: TextAlign.center,
                            style: textes.bodyLarge!.copyWith(color: CouleursStrata.texte),
                          ),
                        ],
                      ),
                    ),
                  )
                : MarqueStrata(
                    dessous: progression
                        ? const SizedBox(
                            width: 160,
                            child: LinearProgressIndicator(
                              semanticsLabel: 'Ouverture de vos cours',
                              minHeight: 4,
                              borderRadius: BorderRadius.all(Radius.circular(2)),
                              color: CouleursStrata.marine,
                              backgroundColor: CouleursStrata.etatBleu,
                            ),
                          )
                        : null,
                  ),
          ),
        ],
      ),
      // « Réessayer » dans la barre fixée en bas, au pouce (design system : barre d'action fixée en bas).
      bottomNavigationBar: erreur && !plusRecente
          ? DecoratedBox(
              decoration: const BoxDecoration(
                color: CouleursStrata.blanc,
                border: Border(top: BorderSide(color: CouleursStrata.filet)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Align(
                    alignment: Alignment.centerRight,
                    heightFactor: 1,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                      onPressed: reessayer,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Réessayer'),
                    ),
                  ),
                ),
              ),
            )
          : null,
    );
  }
}

/// Le logo de Strata posé comme sur l'écran de démarrage d'Android : la toque au centre de l'écran, à la taille
/// de l'icône de démarrage (`drawable-xxxhdpi/strata_demarrage.png`), le nom 24 dp dessous, puis la devise.
/// Partagé par l'écran de lancement et l'accueil vide (T-10 CA-6), pour que rien ne bouge de l'un à l'autre.
///
/// À poser sur toute la hauteur de l'écran, sans `SafeArea` : la position est mesurée depuis le haut de l'écran.
class MarqueStrata extends StatelessWidget {
  const MarqueStrata({
    super.key,
    this.dessous,
    this.ecart = 24,
    this.devise = true,
    this.remonter = 0,
    this.apparition = true,
  });

  /// Largeur de la toque, en dp : 114 dp dans la boîte de 288 dp de l'icône de démarrage d'Android.
  static const largeurToque = 114.0;

  /// Hauteur de la toque (proportions de l'image `strata-toque.png`, 731 × 685 px).
  static const hauteurToque = largeurToque * 685 / 731;

  static const largeurNom = 135.0;

  /// Hauteur du nom (proportions de l'image `strata-nom.png`, 355 × 115 px), soit 44 dp environ.
  static const hauteurNom = largeurNom * 115 / 355;

  /// Ce qui vient sous la devise (24 dp plus bas) ou sous le nom si la devise est cachée (40 dp plus bas) :
  /// barre de progression, message d'erreur, invitation de l'accueil.
  final Widget? dessous;

  final bool devise;

  /// Décalage vers le haut de tout le bloc, en dp (message d'erreur, T-10 CA-4).
  final double remonter;

  /// Le nom et la devise apparaissent en 150 ms (écran de lancement) ; sur l'accueil, ils sont déjà là.
  final bool apparition;

  /// Espace entre la devise et [dessous] ; l'accueil vide le resserre à 16 dp.
  final double ecart;

  /// Milieu de l'écran, mesuré depuis le haut de la vue Flutter (qui commence en haut de l'écran).
  /// La vue peut s'arrêter au-dessus de la barre de navigation d'Android : on prend alors la hauteur de l'écran,
  /// celle où Android centre son icône de démarrage.
  ///
  /// La taille de la vue est lue par `MediaQuery` : au tout premier lancement, Android peut la donner à zéro pour
  /// la première image, et seul `MediaQuery` fait redessiner l'écran quand elle arrive (essai du 26/11).
  static double milieuEcran(BuildContext context) {
    final vue = View.of(context);
    final hauteurVue = MediaQuery.sizeOf(context).height;
    double hauteurEcran;
    try {
      hauteurEcran = vue.display.size.height / vue.display.devicePixelRatio;
    } catch (_) {
      hauteurEcran = hauteurVue;
    }
    final ecart = hauteurEcran - hauteurVue;
    return (ecart >= 0 && ecart < 100 ? hauteurEcran : hauteurVue) / 2;
  }

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final sansAnimation = MediaQuery.disableAnimationsOf(context);
    final haut = milieuEcran(context) - hauteurToque / 2 - remonter;

    Widget texte = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 24),
        Image.asset('assets/images/strata-nom.png', width: largeurNom, height: hauteurNom, excludeFromSemantics: true),
        if (devise) ...[
          const SizedBox(height: 20),
          Text(
            'Apprendre par étapes',
            textAlign: TextAlign.center,
            style: textes.titleLarge!.copyWith(color: CouleursStrata.texte, height: 28 / 22),
          ),
        ],
      ],
    );
    if (apparition && !sansAnimation) {
      texte = TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 150),
        builder: (_, valeur, enfant) => Opacity(opacity: valeur, child: enfant),
        child: texte,
      );
    }

    return Stack(
      children: [
        Positioned(
          top: haut,
          left: 24,
          right: 24,
          child: Column(
            children: [
              Semantics(
                container: true,
                label: devise ? 'Strata. Apprendre par étapes.' : 'Strata',
                excludeSemantics: true,
                child: Column(
                  children: [
                    Image.asset(
                      'assets/images/strata-toque.png',
                      width: largeurToque,
                      height: hauteurToque,
                      excludeFromSemantics: true,
                    ),
                    texte,
                  ],
                ),
              ),
              if (dessous != null) ...[SizedBox(height: devise ? ecart : 40), dessous!],
            ],
          ),
        ),
      ],
    );
  }
}
