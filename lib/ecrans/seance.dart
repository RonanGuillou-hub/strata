import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../donnees/depot_cours.dart';
import '../donnees/depot_parametres.dart' show ReglageVoix;
import '../donnees/depot_seances.dart';
import '../donnees/ecoute.dart';
import '../donnees/langues.dart' show nomLangue;
import '../donnees/voix.dart';
import '../regles/approfondisseur.dart';
import '../regles/ecoute.dart';
import '../regles/exercices_mot.dart' show ordreJuste, reponseJuste;
import '../regles/lecture.dart' show comparerLecture, etoilesReussite;
import '../regles/partage.dart' show motSelectionne, phraseDeLaSelection;
import '../regles/serie_du_jour.dart' show debutDuJour, ordreDePassage;
import '../theme/couleurs_strata.dart';
import 'barre_seance.dart';
import 'changements.dart';
import 'composants_carte.dart';
import 'feu_artifice.dart';
import 'entrainement_lecture.dart';
import 'lecture.dart';
import 'notification.dart';
import 'phrase_a_reconstruire.dart';
import 'signalement.dart';
import 'reponse_tapee.dart';
import 'selection_mot.dart';

export 'selection_mot.dart' show AjouterMot;

/// Écran 5, Séance (maquette de la séance, validée le 29/11/2026). En haut, le bandeau marine : nom du cours,
/// « Carte N sur M » et la barre de la séance (un segment par carte, dans l'ordre : juste en vert, fausse en ambre). Au milieu, la carte, avec les
/// composants de la vérification (US-12 CA-6). En bas, la barre fixe : « Pause » et le geste suivant.
/// US-12 : répondre à un QCM. US-13 : la question ouverte, floutée jusqu'à « Révéler », puis notée de ★ à ★★★★.
/// US-15 : la feuille « Faire une pause ? », la reprise de la même séance et sa fin, à la dernière carte notée. La série est composée au lancement et ne change plus (RG-26).
/// Ouvre « Ajouter un mot » (US-76) avec le [mot] lu dans une carte et la [phrase] d'où il vient ; rend le message à
/// montrer (« « wander » ajouté à Semaine 2 »), ou null si rien n'est ajouté.

class EcranSeance extends StatefulWidget {
  const EcranSeance({
    super.key,
    required this.cours,
    required this.depot,
    required this.seance,
    this.hasard,
    this.melange,
    this.approfondisseur,
    this.ajouterMot,
  });

  final Cours cours;

  /// « Ajouter aux mots » d'un texte de carte (US-76) ; sert seulement dans un cours de langue.
  final AjouterMot? ajouterMot;
  final DepotSeances depot;

  /// La séance du jour, créée à l'appui sur « Réviser », ou reprise après une pause (US-15 CA-6) : sa série,
  /// enregistrée au lancement, et les cartes déjà notées.
  final SeanceOuverte seance;

  /// Le hasard qui mélange les propositions des QCM à chaque affichage (US-12 CA-10) ; les tests le fixent.
  final Random? hasard;

  /// Le hasard qui mélange l'ordre de passage des cartes (US-73) ; null : l'ordre de la série, que les tests suivent.
  final Random? melange;

  /// Demande au service d'IA l'approfondissement d'une carte (US-48) ; null : pas de bouton « Approfondir ».
  final Approfondisseur? approfondisseur;

  @override
  State<EcranSeance> createState() => _EtatSeance();
}

class _EtatSeance extends State<EcranSeance> {
  List<CarteDeSeance>? _cartes;
  var _index = 0;

  /// Le résultat de chaque carte notée, dans l'ordre de la séance : juste (true) ou fausse (false). Une séance
  /// reprise repart de ce qui était déjà noté (US-15 CA-6).
  late final _resultats = [...widget.seance.resultats];

  /// La proposition choisie, ou la réponse tapée (US-53), pour la carte affichée ; null tant qu'on n'a pas répondu.
  String? _choix;

  /// Le texte en cours de frappe d'un exercice, son jugement, et le temps qu'il a pris (US-53) ; [_rattrapable] : la
  /// réponse fausse peut encore être comptée juste (CA-4).
  final _texte = TextEditingController();
  final _foyer = FocusNode();

  /// Les étiquettes d'une phrase à reconstruire montées dans la réponse, dans l'ordre (US-54).
  final _placees = <int>[];

  /// « Pause » attend la fermeture du clavier : un second appui n'ouvre pas une autre feuille.
  var _pauseDemandee = false;
  var _juste = false;
  var _rattrapable = false;
  var _dureeReponse = Duration.zero;

  /// Les dictées déjà lues seules, à leur arrivée : une fois chacune (US-53 CA-2).
  final _lues = <int>{};

  /// La réponse de la question ouverte affichée est-elle révélée (US-13 CA-6) ?
  var _revelee = false;
  var _enregistrement = false;
  var _sectionOuverte = false;
  late DateTime _debutCarte;

  /// L'ouverture du volet « Signaler » : son temps ne compte pas dans la durée de la carte (US-72 CA-3).
  DateTime? _signalementOuvert;
  final _cleSection = GlobalKey();

  /// Le nombre de feux d'artifice tirés dans la séance : chacun a sa clé, pour rejouer l'animation (US-20 CA-4).
  var _feux = 0;

  /// Les progrès que le feu salue, dits par son médaillon (US-20 CA-7).
  var _progres = const <ChangementEtat>[];

  /// Les approfondissements reçus pendant la séance, par carte, et les demandes qui attendent leur réponse (US-48).
  final _approfondis = <int, String>{};
  final _demandes = <int>{};

  /// Les explications d'erreurs reçues pendant la séance, par carte, et celles qu'on attend (US-68).
  final _explications = <int, String>{};
  final _aExpliquer = <int>{};

  /// La carte affichée a reçu une réponse fausse, que l'IA peut expliquer (US-68 CA-1).
  bool get _fausse =>
      !_carte.ouverte && !_carte.aVoixHaute && _choix != null && _resultats.length > _index && !_resultats[_index];

  /// Le téléphone a une voix pour la langue apprise : « Écouter » apparaît (US-52 CA-1, CA-3).
  static const _voix = Voix();
  var _voixPresente = false;

  /// La voix et la vitesse de Paramètres (US-69).
  var _reglageVoix = const ReglageVoix();

  // ---------------------------------------------------------------------------- lecture à voix haute (US-65)

  final _lecture = ControleurLecture();

  /// S'entraîner à lire à voix haute à côté des haut-parleurs (US-96) ; seulement dans un cours de langue.
  late final _entrainement = widget.cours.langueApprise == null
      ? null
      : EntrainementLecture(langue: widget.cours.langueApprise!);

  /// « Lire » ou « Relire » : dès quatre étoiles, la carte est juste ; après le troisième essai, fausse (CA-3).
  Future<void> _lire() async {
    if (_enregistrement) return;
    if (_voixPresente) _voix.arreter();
    final carte = _carte;
    final essai = await _lecture.lire(carte.reponse, langue: widget.cours.langueApprise ?? '');
    if (!mounted || carte.id != _cartes!.elementAtOrNull(_index)?.id) return;
    if (_lecture.echec case EchecEcoute.micro || EchecEcoute.langue) {
      final micro = _lecture.echec == EchecEcoute.micro;
      await _passerLectures();
      if (!mounted) return;
      signaler(
        context,
        micro
            ? 'Sans micro, pas de lecture à voix haute.'
            : 'Votre téléphone ne reconnaît pas cette langue : pas de lecture à voix haute.',
        nature: NatureNotification.avertissement,
        icone: Icons.mic_off_outlined,
      );
      return;
    }
    if (essai == null || _choix != null) return;
    if (_lecture.reussi || _lecture.fini) await _noterLecture();
  }

  Future<void> _noterLecture({bool rattrapable = true}) async {
    final (:texte, :resultat, son: _) = _lecture.meilleur!;
    final juste = resultat.etoiles >= etoilesReussite;
    _dureeReponse = widget.depot.maintenant.difference(_debutCarte);
    setState(() {
      _choix = texte;
      _juste = juste;
      _rattrapable = !juste && rattrapable;
      _enregistrement = true;
    });
    final verdict = await widget.depot.repondreSaisie(
      seanceId: widget.seance.id,
      carte: _carte,
      saisie: texte,
      juste: juste,
      duree: _dureeReponse,
    );
    await _terminerSiDerniere();
    if (!mounted) return;
    setState(() {
      _enregistrement = false;
      _resultats.add(verdict.juste);
    });
    final n = resultat.etoiles;
    _annoncer(verdict, '$n ${n > 1 ? 'étoiles' : 'étoile'}');
  }

  /// « Suivante » sans avoir réussi : la carte est fausse.
  Future<void> _abandonnerLecture() async {
    if (_enregistrement || _choix != null) return;
    await _noterLecture(rattrapable: false);
    if (mounted) _passer();
  }

  /// « Passer » (CA-6) : ni cette carte, ni les autres à lire à voix haute de la séance ne sont notées.
  Future<void> _passerLectures() async {
    if (_enregistrement) return;
    final cartes = [
      for (final (i, c) in _cartes!.indexed)
        if (i < _index || !c.aVoixHaute) c,
    ];
    setState(() => _enregistrement = true);
    await widget.depot.reduire(widget.seance.id, [for (final c in cartes) c.id]);
    if (cartes.isNotEmpty && _index >= cartes.length) await widget.depot.terminer(widget.seance.id);
    if (!mounted) return;
    _enregistrement = false;
    if (_index >= cartes.length) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _cartes = cartes;
      _nouvelleCarte();
    });
    _lireDictee();
  }

  Future<void> _rejouer(String son) async {
    if (_voixPresente) _voix.arreter();
    final lit = await const Ecoute().rejouer(son);
    if (!lit && mounted) signaler(context, 'Lecture impossible.', nature: NatureNotification.erreur);
  }

  @override
  void initState() {
    super.initState();
    _lecture.addListener(() => mounted ? setState(() {}) : null);
    if (widget.cours.langueApprise case final langue?) {
      _voix.disponible(langue).then((oui) async {
        _reglageVoix = await widget.depot.reglageVoix();
        if (!mounted) return;
        setState(() => _voixPresente = oui ?? false);
        _lireDictee();
      });
    }
    _debutCarte = widget.depot.maintenant;
    _index = widget.seance.resultats.length;
    final melange = widget.melange;
    final ordre = melange == null
        ? widget.seance.serie
        : ordreDePassage(widget.seance.serie, widget.seance.restantes.ids, melange);
    widget.depot.cartes(ordre).then((cartes) {
      final hasard = widget.hasard ?? Random();
      if (!mounted) return;
      setState(() => _cartes = [for (final c in cartes) c.melangee(hasard)]);
      _lireDictee();
    });
  }

  @override
  void dispose() {
    if (_voixPresente) _voix.arreter();
    _lecture.dispose();
    _entrainement?.dispose();
    _texte.dispose();
    _foyer.dispose();
    super.dispose();
  }

  CarteDeSeance get _carte => _cartes![_index];

  Future<void> _ecouter(String texte) async {
    final lit = await _voix.lire(
      texte,
      langue: widget.cours.langueApprise!,
      voix: _reglageVoix.parLangue[widget.cours.langueApprise],
      lente: _reglageVoix.lente,
    );
    if (!lit && mounted) signaler(context, 'Lecture impossible.', nature: NatureNotification.erreur);
  }

  /// Une dictée se lit seule à son arrivée, une fois (US-53 CA-2, maquette).
  void _lireDictee() {
    if (!_voixPresente || _cartes == null || _index >= _cartes!.length) return;
    if (_carte.dictee && _lues.add(_carte.id)) _ecouter(_carte.reponse);
  }

  /// Une étiquette touchée monte à la suite de la réponse ; touchée dans la réponse, elle redescend (US-54 CA-2).
  void _toucherEtiquette(int i) {
    if (_choix != null || _enregistrement) return;
    setState(() => _placees.contains(i) ? _placees.remove(i) : _placees.add(i));
  }

  /// « Vérifier » une réponse tapée (US-53 CA-3, CA-5) ou une phrase reconstruite (US-54 CA-3, CA-5), jugée par
  /// l'application, notée comme un QCM.
  Future<void> _verifier() async {
    if (_choix != null || _enregistrement) return;
    final bool juste;
    final String saisie;
    if (_carte.aReconstruire) {
      final mots = [for (final i in _placees) _carte.propositions[i]];
      if (mots.length < _carte.propositions.length) return;
      saisie = mots.join(' ');
      juste = ordreJuste(mots, _carte.reponse);
    } else {
      saisie = _texte.text.trim();
      if (saisie.isEmpty) return;
      FocusManager.instance.primaryFocus?.unfocus();
      juste = reponseJuste(
        saisie,
        _carte.reponse,
        langue: widget.cours.langueApprise ?? '',
        autres: _carte.autresReponses,
      );
    }
    _dureeReponse = widget.depot.maintenant.difference(_debutCarte);
    setState(() {
      _choix = saisie;
      _juste = juste;
      _rattrapable = !juste;
      _enregistrement = true;
    });
    final verdict = await widget.depot.repondreSaisie(
      seanceId: widget.seance.id,
      carte: _carte,
      saisie: saisie,
      juste: juste,
      duree: _dureeReponse,
    );
    await _terminerSiDerniere();
    if (!mounted) return;
    setState(() {
      _enregistrement = false;
      _resultats.add(verdict.juste);
    });
    _annoncer(verdict, verdict.juste ? 'Juste' : 'Fausse');
  }

  /// « Compter juste » (US-53 CA-4) : la réponse refusée devient juste, une seule fois.
  Future<void> _compterJuste() async {
    if (!_rattrapable || _enregistrement) return;
    setState(() => _rattrapable = false);
    final verdict = await widget.depot.compterJuste(
      seanceId: widget.seance.id,
      carte: _carte,
      saisie: _choix!,
      duree: _dureeReponse,
    );
    if (verdict == null) return;
    await _terminerSiDerniere();
    if (!mounted) return;
    setState(() => _resultats.last = true);
    _annoncer(verdict, 'Comptée juste');
  }

  /// Un seul appui répond, sans « Valider » (US-12 CA-6) ; la révision est enregistrée aussitôt (CA-2, CA-3).
  Future<void> _repondre(String proposition) async {
    if (_choix != null || _enregistrement) return;
    setState(() {
      _choix = proposition;
      _enregistrement = true;
    });
    final verdict = await widget.depot.repondreQcm(
      seanceId: widget.seance.id,
      carte: _carte,
      choix: proposition,
      duree: widget.depot.maintenant.difference(_debutCarte),
    );
    await _terminerSiDerniere();
    if (!mounted) return;
    setState(() {
      _enregistrement = false;
      _resultats.add(verdict.juste);
    });
    // Le verdict passe dans la notification habituelle de l'application (maquette de la séance, version 5).
    _annoncer(verdict, verdict.juste ? 'Juste' : 'Fausse');
  }

  void _reveler() => setState(() => _revelee = true);

  /// « Approfondir » (US-48 CA-2) : la séance reste utilisable pendant l'attente ; la réponse est enregistrée avec
  /// la carte même si elle a quitté l'écran. Un refus s'annonce en rouge, rien n'est enregistré (CA-5).
  Future<void> _approfondir() async {
    final id = _carte.id;
    setState(() => _demandes.add(id));
    try {
      final texte = await widget.approfondisseur!.approfondir(id);
      if (mounted) setState(() => _approfondis[id] = texte);
    } on ApprofondissementImpossible catch (e) {
      if (mounted) signaler(context, e.message, nature: NatureNotification.erreur);
    } finally {
      if (mounted) setState(() => _demandes.remove(id));
    }
  }

  /// « Ajouter aux mots » (US-76 CA-3) : la feuille d'US-55 s'ouvre, remplie ; le temps qu'on y passe ne compte pas
  /// dans la durée de la carte (comme le signalement, US-72 CA-3).
  Future<void> _ajouterAuxMots(String selection, String texte) async {
    final mot = motSelectionne(selection);
    if (mot.isEmpty) return;
    final ouvert = widget.depot.maintenant;
    final message = await widget.ajouterMot!(context, mot, phraseDeLaSelection(texte, selection));
    _debutCarte = _debutCarte.add(widget.depot.maintenant.difference(ouvert));
    if (message != null && mounted) signaler(context, message);
  }

  /// « Expliquer » (US-68 CA-2) : comme « Approfondir », la séance continue pendant l'attente.
  Future<void> _expliquer() async {
    final id = _carte.id;
    setState(() => _aExpliquer.add(id));
    try {
      final texte = await widget.approfondisseur!.expliquer(carteId: id, seanceId: widget.seance.id);
      if (mounted) setState(() => _explications[id] = texte);
    } on ApprofondissementImpossible catch (e) {
      if (mounted) signaler(context, e.message, nature: NatureNotification.erreur);
    } finally {
      if (mounted) setState(() => _aExpliquer.remove(id));
    }
  }

  /// La dernière carte de la série notée termine la séance : sa fin et sa durée sont enregistrées (US-15 CA-4).
  Future<void> _terminerSiDerniere() async {
    if (_index + 1 >= _cartes!.length) await widget.depot.terminer(widget.seance.id);
  }

  /// Un appui sur un niveau enregistre la note et passe à la carte suivante (US-13 CA-3) ; le verdict s'affiche
  /// dans la notification, par-dessus la carte suivante (CA-7).
  Future<void> _noter(int etoiles) async {
    if (_enregistrement) return;
    setState(() => _enregistrement = true);
    final verdict = await widget.depot.repondreOuverte(
      seanceId: widget.seance.id,
      carte: _carte,
      etoiles: etoiles,
      duree: widget.depot.maintenant.difference(_debutCarte),
    );
    await _terminerSiDerniere();
    if (!mounted) return;
    setState(() {
      _enregistrement = false;
      _resultats.add(verdict.juste);
    });
    _annoncer(verdict, niveaux[etoiles - 1].$1);
    _passer();
  }

  /// Le verdict passe dans la notification habituelle de l'application (maquette de la séance, version 5) : verte
  /// quand la carte est juste, ambre quand elle est à revoir.
  /// Un module débloqué, maîtrisé ou à consolider s'annonce sur une deuxième ligne de la même notification (US-20
  /// CA-1, CA-2) ; un progrès fait éclater le feu d'artifice (CA-4).
  void _annoncer(Verdict verdict, String libelle) {
    signaler(
      context,
      verdict.juste
          ? '$libelle : elle reviendra ${_quand(verdict.echeance)}.'
          : '$libelle : elle reviendra à la prochaine séance.',
      nature: verdict.juste ? NatureNotification.confirmation : NatureNotification.avertissement,
      icone: verdict.juste ? null : Icons.replay,
      complements: [for (final c in verdict.changements) (iconeEtat(c.etat), c.phrase)],
    );
    final progres = [
      for (final c in verdict.changements)
        if (c.progres) c,
    ];
    if (progres.isNotEmpty) {
      setState(() {
        _feux++;
        _progres = progres;
      });
    }
  }

  /// « demain », « dans 4 jours » : une carte révisée aujourd'hui revient au plus tôt demain (décision du 29/11).
  String _quand(DateTime echeance) {
    final jours = debutDuJour(echeance).difference(debutDuJour(widget.depot.maintenant)).inDays;
    return jours <= 1 ? 'demain' : 'dans $jours jours';
  }

  void _suivante() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    _passer();
  }

  /// La carte suivante, ou l'accueil à la fin de la série.
  void _passer() {
    if (_voixPresente) _voix.arreter();
    if (_index + 1 >= _cartes!.length) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _index++;
      _nouvelleCarte();
    });
    _lireDictee();
  }

  void _nouvelleCarte() {
    _choix = null;
    _texte.clear();
    _placees.clear();
    _lecture.vider();
    _entrainement?.vider();
    _rattrapable = false;
    _revelee = false;
    _sectionOuverte = false;
    _debutCarte = widget.depot.maintenant;
  }

  /// « Pause » ou le retour d'Android : la feuille « Faire une pause ? » (US-15 CA-3, maquette de la séance, cas S6).
  /// Les cartes notées sont déjà enregistrées ; « Reprendre », sur la carte du jour, continuera la séance.
  Future<void> _pause() async {
    // Le clavier se ferme d'abord, et le champ lâche la main : sinon il la reprendrait en fermant la feuille, rouvrirait
    // le clavier, et la place de celui-ci resterait prise sur l'accueil (essai d'US-53).
    if (_pauseDemandee) return;
    _pauseDemandee = true;
    _lecture.annuler();
    _foyer.unfocus();
    for (var i = 0; i < 10 && View.of(context).viewInsets.bottom > 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (!mounted) return;
    }
    _pauseDemandee = false;
    final pause = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: CouleursStrata.fond,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (feuille) => SafeArea(
        // Au-dessus des boutons d'Android, même si le clavier finit de se fermer.
        maintainBottomViewPadding: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Faire une pause ?',
                style: Theme.of(feuille).textTheme.titleLarge?.copyWith(fontSize: 21, color: CouleursStrata.marine),
              ),
              const SizedBox(height: 8),
              Text(
                'Les cartes déjà révisées sont enregistrées. Les autres vous attendent sur l’accueil : « Reprendre » '
                'continuera la séance où vous l’avez laissée.',
                style: TextStyle(fontSize: 15, height: 1.4, color: CouleursStrata.texte),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                      onPressed: () => Navigator.of(feuille).pop(false),
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Continuer'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                      onPressed: () => Navigator.of(feuille).pop(true),
                      icon: const Icon(Icons.pause),
                      label: const Text('Pause'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (pause != true) {
      if (_cartes != null && _carte.saisie && _choix == null) _foyer.requestFocus();
      return;
    }
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).pop();
  }

  /// Déplier la section la fait venir en haut de l'écran, comme à la vérification (US-07 CA-12).
  void _basculerSection() {
    setState(() => _sectionOuverte = !_sectionOuverte);
    if (!_sectionOuverte) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final contexte = _cleSection.currentContext;
      if (contexte != null && contexte.mounted) {
        Scrollable.ensureVisible(contexte, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cartes = _cartes;
    // La correction (QCM) ou la réponse révélée (question ouverte) : « En savoir plus » et la section la suivent.
    final repondu = cartes != null && (_carte.ouverte ? _revelee : _choix != null && !_enregistrement);
    // Le retour d'Android ouvre la feuille de pause, même pendant le choix du niveau (US-15 CA-3).
    final page = PopScope(
      canPop: false,
      onPopInvokedWithResult: (sorti, _) {
        if (!sorti) _pause();
      },
      child: Scaffold(
        backgroundColor: CouleursStrata.grisClair,
        body: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Bandeau(
                  nomCours: widget.cours.nom,
                  signaler: BoutonSignaler(
                    couleur: CouleursStrata.blanc,
                    avant: () => _signalementOuvert = widget.depot.maintenant,
                    apres: () {
                      final ouvert = _signalementOuvert;
                      if (ouvert != null) _debutCarte = _debutCarte.add(widget.depot.maintenant.difference(ouvert));
                      _signalementOuvert = null;
                    },
                  ),
                  numero: _index + 1,
                  total: cartes?.length ?? widget.seance.serie.length,
                  resultats: _resultats,
                ),
                Expanded(
                  child: cartes == null
                      ? const Center(child: CircularProgressIndicator())
                      : SingleChildScrollView(
                          key: ValueKey('defilement-${_carte.id}'),
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              VueCarteSeance(
                                langue: switch (widget.cours.langueApprise) {
                                  final code? => nomLangue(code),
                                  null => null,
                                },
                                carte: _carte,
                                choix: _choix,
                                repondu: repondu,
                                repondre: _repondre,
                                reveler: _reveler,
                                approfondissement: _approfondis[_carte.id],
                                approfondir: widget.approfondisseur == null || _fausse ? null : _approfondir,
                                explication: _fausse ? _explications[_carte.id] : null,
                                expliquer: widget.approfondisseur != null && _fausse ? _expliquer : null,
                                explicationAttendue: _aExpliquer.contains(_carte.id),
                                enAttente: _demandes.contains(_carte.id),
                                ecouter: _voixPresente ? _ecouter : null,
                                ajouterAuxMots: widget.ajouterMot == null || widget.cours.langueApprise == null
                                    ? null
                                    : _ajouterAuxMots,
                                juste: _juste,
                                placees: [..._placees],
                                toucherEtiquette: _toucherEtiquette,
                                controleur: _texte,
                                foyer: _foyer,
                                verifier: _verifier,
                                compterJuste: _rattrapable ? _compterJuste : null,
                                lecture: _lecture,
                                rejouer: _rejouer,
                                lire: _choix == null && !_enregistrement && !_lecture.fini ? _lire : null,
                                relire: _choix != null && !_enregistrement && !_lecture.fini ? _lire : null,
                              ),
                              if (repondu && _carte.section != null) ...[
                                const SizedBox(height: 10),
                                VueSection(
                                  key: _cleSection,
                                  section: _carte.section!,
                                  ouverte: _sectionOuverte,
                                  basculer: _basculerSection,
                                ),
                              ],
                            ],
                          ),
                        ),
                ),
              ],
            ),
            // Le feu d'artifice d'un module débloqué ou maîtrisé, par-dessus la carte ; il ne capte aucun appui. Le
            // médaillon, juste sous le feu, dit lequel, puis descend vers la notification (US-20 CA-7).
            if (_feux > 0)
              Positioned(
                top: 150,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Center(
                    child: SizedBox(
                      width: 300,
                      height: 195,
                      child: FittedBox(child: FeuArtifice(key: ValueKey('feu-$_feux'), ephemere: true)),
                    ),
                  ),
                ),
              ),
            if (_feux > 0)
              Positioned.fill(
                child: MedaillonChangement(key: ValueKey('medaillon-$_feux'), changements: _progres),
              ),
          ],
        ),
        bottomNavigationBar: DecoratedBox(
          key: const ValueKey('barre-seance'),
          decoration: BoxDecoration(
            color: CouleursStrata.fond,
            border: Border(top: BorderSide(color: CouleursStrata.filet)),
          ),
          child: Padding(
            // Au-dessus du clavier (US-53 CA-6) : la barre du bas d'un Scaffold resterait dessous.
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: SafeArea(
              top: false,
              // Pendant le choix du niveau, « Pause » s'efface : la barre ne porte que la question et les niveaux
              // (maquette, cas S5) ; sinon elle garde la hauteur de celle de la vérification.
              child: cartes != null && _carte.ouverte && _revelee
                  ? _Niveaux(noter: _enregistrement ? null : _noter)
                  : SizedBox(
                      height: 76,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                              onPressed: _pause,
                              icon: const Icon(Icons.pause),
                              label: const Text('Pause'),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: _geste(cartes, repondu)),
                          ],
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
    final e = _entrainement;
    return e == null ? page : PorteeEntrainement(entrainement: e, child: page);
  }

  /// Le geste suivant, dans la barre du bas : « Révéler » une question ouverte, « Suivante » après la correction
  /// d'un QCM (« Terminer » sur la dernière carte), sinon l'invitation à toucher une proposition.
  Widget _geste(List<CarteDeSeance>? cartes, bool repondu) {
    if (cartes != null && _carte.ouverte) {
      return FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
        onPressed: _reveler,
        icon: const Icon(Icons.visibility),
        label: const Text('Révéler'),
      );
    }
    if (cartes != null && _carte.aVoixHaute && (!repondu || _lecture.etape != EtapeLecture.attente)) {
      // « Lire » est dans la carte ; ici, « Passer » avant la première lecture, « Suivante » ensuite.
      final aPasser = _lecture.essais.isEmpty;
      return OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
        onPressed: _enregistrement || _lecture.etape != EtapeLecture.attente
            ? null
            : aPasser
            ? _passerLectures
            : _abandonnerLecture,
        icon: Icon(aPasser ? Icons.skip_next : Icons.arrow_forward),
        label: Text(aPasser ? 'Passer' : 'Suivante'),
      );
    }
    if (repondu) {
      // La dernière carte : « Terminer » termine la séance et ramène à l'accueil (US-15 CA-11, essai du 1/12).
      final derniere = cartes != null && _index + 1 >= cartes.length;
      return FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
        onPressed: _suivante,
        icon: Icon(derniere ? Icons.check : Icons.arrow_forward),
        label: Text(derniere ? 'Terminer' : 'Suivante'),
      );
    }
    if (cartes != null && _carte.aReconstruire) {
      final complete = _placees.length == _carte.propositions.length;
      return FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
        onPressed: complete && !_enregistrement ? _verifier : null,
        icon: const Icon(Icons.check),
        label: const Text('Vérifier'),
      );
    }
    if (cartes != null && _carte.saisie) {
      return ValueListenableBuilder(
        valueListenable: _texte,
        builder: (context, texte, _) => FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
          onPressed: texte.text.trim().isEmpty || _enregistrement ? null : _verifier,
          icon: const Icon(Icons.check),
          label: const Text('Vérifier'),
        ),
      );
    }
    return Text(
      'Touchez une proposition.',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 14, color: CouleursStrata.texteSecondaire),
    );
  }
}

/// Les quatre niveaux d'une question ouverte, du moins sûr au plus sûr : nom et définition courte (RG-28). Le texte
/// complet des définitions reste dans l'aide.
const niveaux = [
  ('Non acquis', 'Je ne savais pas, ou je me suis trompé.'),
  ('Hésitant', 'Retrouvée avec effort, ou en partie.'),
  ('Acquis', 'Je saurais l’expliquer sans regarder.'),
  ('Évident', 'Venue tout de suite, sans effort.'),
];

/// « Vous la connaissiez ? » et les quatre niveaux, fixés en bas, sous le pouce (US-13 CA-2 et CA-5).
class _Niveaux extends StatelessWidget {
  const _Niveaux({required this.noter});
  final ValueChanged<int>? noter;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Vous la connaissiez ?',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 18, color: CouleursStrata.marine),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < niveaux.length; i++) ...[
            if (i > 0) const SizedBox(height: 5),
            LigneNiveau(etoiles: i + 1, nom: niveaux[i].$1, definition: niveaux[i].$2, noter: noter),
          ],
        ],
      ),
    );
  }
}

/// Un niveau d'une question ouverte : étoiles, nom et définition. Dans la séance revue (US-31 CA-4), seul le niveau
/// [choisi] est montré, sur ambre pâle pour « Non acquis » (compté faux), sur vert pâle sinon.
class LigneNiveau extends StatelessWidget {
  const LigneNiveau({
    super.key,
    required this.etoiles,
    required this.nom,
    required this.definition,
    this.noter,
    this.choisi = false,
  });
  final int etoiles;
  final String nom;
  final String definition;
  final ValueChanged<int>? noter;
  final bool choisi;

  @override
  Widget build(BuildContext context) {
    final toucher = noter == null ? null : () => noter!(etoiles);
    return Semantics(
      label: '$etoiles ${etoiles > 1 ? 'étoiles' : 'étoile'}, $nom : $definition',
      button: noter != null,
      onTap: toucher,
      excludeSemantics: true,
      child: Material(
        key: ValueKey('niveau-$etoiles'),
        color: !choisi
            ? CouleursStrata.fond
            : etoiles == 1
            ? CouleursStrata.etatAmbre
            : CouleursStrata.vertClair,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: !choisi
                ? CouleursStrata.filet
                : etoiles == 1
                ? CouleursStrata.ambre
                : CouleursStrata.vertFonce,
            width: 1.5,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: toucher,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 78,
                    child: Row(
                      children: [
                        for (var i = 1; i <= 4; i++)
                          Icon(i <= etoiles ? Icons.star : Icons.star_border, size: 19, color: CouleursStrata.marine),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nom,
                          style: TextStyle(
                            fontSize: 14,
                            height: 18 / 14,
                            fontWeight: FontWeight.w700,
                            color: CouleursStrata.marine,
                          ),
                        ),
                        Text(
                          definition,
                          style: TextStyle(fontSize: 12, height: 16 / 12, color: CouleursStrata.texteSecondaire),
                        ),
                      ],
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

/// La réponse d'une question ouverte, à sa place mais floutée tant qu'on ne l'a pas révélée : on voit sa longueur
/// sans pouvoir la lire (US-13 CA-1). Si les effets sont coupés sur le téléphone, un cache uni remplace le flou.
class _ReponseMasquee extends StatelessWidget {
  const _ReponseMasquee({required this.texte, required this.reveler});
  final String texte;
  final VoidCallback reveler;

  @override
  Widget build(BuildContext context) {
    final dessous = MediaQuery.disableAnimationsOf(context)
        ? DecoratedBox(
            key: const ValueKey('cache-reponse'),
            decoration: BoxDecoration(color: CouleursStrata.grisClair, borderRadius: BorderRadius.circular(10)),
            child: Visibility.maintain(visible: false, child: TexteAvecCode(texte)),
          )
        : ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 5, sigmaY: 5), child: TexteAvecCode(texte));
    return Semantics(
      label: 'Réponse masquée, touchez pour révéler',
      button: true,
      onTap: reveler,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: reveler,
        behavior: HitTestBehavior.opaque,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Stack(
              children: [
                Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: dessous),
                Positioned.fill(
                  child: ColoredBox(
                    color: CouleursStrata.fond.withValues(alpha: .35),
                    child: Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: CouleursStrata.fond,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: CouleursStrata.marine, width: 1.5),
                          boxShadow: [BoxShadow(color: CouleursStrata.ombre.withValues(alpha: .15), blurRadius: 8)],
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.visibility, size: 18, color: CouleursStrata.marine),
                              SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Touchez pour révéler',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: CouleursStrata.marine,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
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

/// Bandeau marine de la séance : nom du cours, avancement et barre de la séance (US-15 CA-1, maquette).
class _Bandeau extends StatelessWidget {
  const _Bandeau({
    required this.nomCours,
    required this.numero,
    required this.total,
    required this.resultats,
    required this.signaler,
  });
  final String nomCours;

  /// Le drapeau « Signaler », tout à droite de la ligne du nom (US-72 CA-1).
  final Widget signaler;
  final int numero;
  final int total;
  final List<bool> resultats;

  @override
  Widget build(BuildContext context) {
    final justes = resultats.where((r) => r).length;
    final fausses = resultats.length - justes;
    return BandeauAvancement(
      tete: Row(
        children: [
          const Icon(Icons.school, size: 22, color: CouleursStrata.ambre),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              nomCours,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22, color: CouleursStrata.blanc),
            ),
          ),
          signaler,
        ],
      ),
      grand: 'Carte $numero',
      petit: 'sur $total',
      lecture: 'Carte $numero sur $total',
      decompte: justes + fausses == 0
          ? null
          : '$justes ${justes > 1 ? 'justes' : 'juste'} · $fausses ${fausses > 1 ? 'fausses' : 'fausse'}',
      barre: BarreSeance(resultats: resultats, total: total),
    );
  }
}

/// La carte de la séance, avec les composants de la vérification : étiquettes de type et de palier, question,
/// propositions ; après la réponse, la correction et « En savoir plus » (US-12 CA-6 à CA-8, US-23 CA-1 à CA-3).
/// Reprise en lecture par la séance revue (US-31 CA-4) : le [verdict] en haut à droite, et le [niveau] donné à une
/// question ouverte sous sa réponse.
class VueCarteSeance extends StatelessWidget {
  const VueCarteSeance({
    super.key,
    required this.carte,
    required this.choix,
    required this.repondu,
    this.repondre,
    this.reveler,
    this.verdict,
    this.niveau,
    this.approfondissement,
    this.approfondir,
    this.enAttente = false,
    this.explication,
    this.expliquer,
    this.explicationAttendue = false,
    this.ecouter,
    this.ajouterAuxMots,
    this.toutSelectionnable = false,
    this.juste = false,
    this.placees = const [],
    this.toucherEtiquette,
    this.controleur,
    this.foyer,
    this.verifier,
    this.compterJuste,
    this.lecture,
    this.rejouer,
    this.lire,
    this.relire,
    this.langue,
  });
  final CarteDeSeance carte;

  /// Le nom de la langue apprise, pour la consigne d'une carte de mot (« Comment le dit-on en anglais ? ») ; null
  /// s'il n'est pas connu.
  final String? langue;

  /// La lecture à voix haute de la carte (US-65), et ses gestes ; null dans la séance revue.
  final ControleurLecture? lecture;
  final ValueChanged<String>? rejouer;
  final VoidCallback? lire;
  final VoidCallback? relire;

  /// La proposition choisie, ou la réponse tapée (US-53).
  final String? choix;

  /// La réponse tapée est juste ; son champ, « Vérifier » et « Compter juste » (US-53).
  final bool juste;
  final TextEditingController? controleur;
  final FocusNode? foyer;
  final VoidCallback? verifier;
  final VoidCallback? compterJuste;

  /// Les étiquettes placées d'une phrase à reconstruire, et l'appui sur l'une d'elles (US-54) ; null en lecture.
  final List<int> placees;
  final ValueChanged<int>? toucherEtiquette;

  /// La correction est affichée (QCM) ou la réponse révélée (question ouverte).
  final bool repondu;

  /// Toucher une proposition, révéler la réponse : null en lecture (US-31).
  final ValueChanged<String>? repondre;
  final VoidCallback? reveler;

  /// L'étiquette du verdict, en haut à droite (US-31).
  final Widget? verdict;

  /// Le niveau donné à la question ouverte, de 1 à 4 (US-31) ; null en séance.
  final int? niveau;

  /// L'approfondissement reçu pendant la séance, à la place de celui lu avec la carte (US-48 CA-3).
  final String? approfondissement;

  /// « Approfondir » (US-48 CA-1) ; null en lecture (séance revue) : pas de bouton.
  final VoidCallback? approfondir;

  /// La demande d'approfondissement attend sa réponse (US-48 CA-2).
  final bool enAttente;

  /// L'explication de la réponse fausse ; « Expliquer » qui la demande, à la place d'« Approfondir », null si la réponse
  /// est juste ou en lecture ; la demande attend sa réponse (US-68).
  final String? explication;
  final VoidCallback? expliquer;
  final bool explicationAttendue;

  /// « Écouter » un texte dans la langue apprise (US-52) ; null sans voix, hors d'un cours de langue, ou en lecture.
  final ValueChanged<String>? ecouter;

  /// « Ajouter aux mots » d'un mot sélectionné dans la réponse ou « En savoir plus » (US-76) ; null hors d'un cours
  /// de langue, ou en lecture : rien ne se sélectionne. La question et les propositions ne le sont jamais (CA-4).
  final void Function(String selection, String texte)? ajouterAuxMots;

  /// Hors séance (revoir une séance, US-79 CA-1) : la question et les propositions se sélectionnent aussi ; en séance,
  /// elles gardent leur rôle (US-76 CA-4).
  final bool toutSelectionnable;

  @override
  Widget build(BuildContext context) {
    final ecoute = texteAEcouter(
      type: carte.type,
      question: carte.question,
      reponse: carte.reponse,
      deDocument: carte.deDocument,
    );
    final (iconePalier, palier, _) = paliersCarte[carte.palier]!;
    final approfondi = approfondissement ?? carte.approfondissement;
    // Séance revue : la langue n'est pas connue ici ; l'anglais ajoute seulement ses contractions et ses nombres.
    final motsLus = !carte.aVoixHaute
        ? null
        : lecture != null
        ? lecture!.essais.lastOrNull?.resultat
        : choix == null
        ? null
        : comparerLecture(carte.reponse, choix!, langue: 'en');
    return Material(
      key: const ValueKey('carte-seance'),
      color: CouleursStrata.fond,
      elevation: 1,
      shadowColor: CouleursStrata.ombre.withValues(alpha: .3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: CouleursStrata.filet),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      EtiquetteCarte(
                        icone: typeDeCarte(
                          carte.type,
                          qcm: carte.qcm,
                          question: carte.question,
                          deDocument: carte.deDocument,
                        ).$1,
                        libelle: typeDeCarte(
                          carte.type,
                          qcm: carte.qcm,
                          question: carte.question,
                          deDocument: carte.deDocument,
                        ).$2,
                        fond: CouleursStrata.etatGris,
                      ),
                      Semantics(
                        label: 'Palier : $palier',
                        excludeSemantics: true,
                        child: EtiquetteCarte(icone: iconePalier, libelle: palier, fond: CouleursStrata.etatBleu),
                      ),
                    ],
                  ),
                ),
                if (verdict case final v?) ...[const SizedBox(width: 8), v],
              ],
            ),
            const SizedBox(height: 10),
            // Le titre d'une section (« Verbs followed by -ing ») donnerait la réponse (US-97).
            LigneContexte(module: carte.module, section: carte.deDocument && !repondu ? null : carte.section),
            const SizedBox(height: 6),
            if (consigneCarte(carte.type, carte.question, langue, indice: carte.indice != null) case final consigne?)
              RubriqueCarte(consigne),
            // La traduction d'une dictée ne se donne qu'après la réponse.
            if (carte.aVoixHaute)
              PhraseALire(
                carte: carte,
                mots: motsLus?.attendue,
                ecouter: ecouter == null || (lecture != null && lecture!.etape != EtapeLecture.attente)
                    ? null
                    : () => ecouter!(carte.reponse),
              )
            // L'indice à la place de la question, comme la traduction d'une phrase à trous d'un mot (US-97, version A).
            else if (carte.indice case final indice?)
              _selectionnable(indice, QuestionCarte(indice))
            // Sans sujet, la consigne d'une phrase à compléter suffit.
            // Ni la phrase à reconstruire d'une carte sans traduction : sa question donnerait la réponse (US-97).
            else if (carte.aCompleter ? _enTete(carte.sujet) != null : !(carte.aReconstruire && carte.sansTraduction))
              _avecEcoute(
                _selectionnable(
                  questionAffichee(carte.type, carte.question),
                  QuestionCarte(
                    carte.dictee
                        ? 'Écrivez ce que vous entendez.'
                        : carte.aCompleter
                        ? _enTete(carte.sujet)!
                        : questionAffichee(carte.type, carte.question),
                  ),
                ),
                ecoute.question,
              ),
            const SizedBox(height: 12),
            if (carte.qcm) ...[
              // Jamais avant la réponse : le son la donnerait (US-52 CA-2).
              _avecEcoute(const RubriqueCarte('Propositions'), repondu ? ecoute.reponse : null),
              if (toutSelectionnable && repondu)
                _selectionnable(
                  carte.propositions.join('\n'),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (final p in carte.propositions) _proposition(p)],
                  ),
                )
              else
                for (final p in carte.propositions) _proposition(p),
            ] else if (carte.aVoixHaute) ...[
              if (lecture case final l?)
                ZoneLecture(
                  controleur: l,
                  rejouer: rejouer ?? (_) {},
                  lire: lire,
                  relire: relire,
                  compterJuste: compterJuste,
                )
              else if (motsLus case final m?) ...[
                RubriqueCarte('Compris : ${m.compris} ${m.compris > 1 ? 'mots' : 'mot'} sur ${m.total}'),
                EtoilesLecture(m.etoiles),
                const SizedBox(height: 4),
                Text.rich(motsMarques(m.comprise), style: const TextStyle(fontSize: 16, height: 1.5)),
              ],
            ] else if (carte.aReconstruire)
              _correctionSelectionnable(
                ZonePhraseAReconstruire(
                  carte: carte,
                  saisie: repondu ? choix ?? '' : null,
                  juste: juste,
                  placees: placees,
                  toucher: toucherEtiquette,
                  ecouter: ecouter,
                  compterJuste: compterJuste,
                ),
              )
            else if (carte.saisie)
              _correctionSelectionnable(
                ZoneReponseTapee(
                  carte: carte,
                  saisie: repondu ? choix ?? '' : null,
                  juste: juste,
                  controleur: controleur,
                  foyer: foyer,
                  verifier: verifier,
                  ecouter: ecouter,
                  compterJuste: compterJuste,
                ),
              )
            else ...[
              const RubriqueCarte('Réponse'),
              if (repondu)
                _avecEcoute(
                  ZoneSelectionnable(
                    texte: carte.reponse,
                    ajouter: ajouterAuxMots,
                    child: TexteAvecCode(carte.reponse),
                  ),
                  ecoute.reponse,
                )
              else
                _ReponseMasquee(texte: carte.reponse, reveler: reveler ?? () {}),
              if (niveau case final n?) ...[
                const SizedBox(height: 12),
                const RubriqueCarte('Votre niveau'),
                LigneNiveau(etoiles: n, nom: niveaux[n - 1].$1, definition: niveaux[n - 1].$2, choisi: true),
              ],
            ],
            // « En savoir plus » : l'éclaircissement, puis l'approfondissement ou « Approfondir » (US-48 CA-1, CA-3) ;
            // une carte écrite à la main sans éclaircissement garde la rubrique pour le bouton (CA-4).
            // Après une réponse fausse, l'explication de l'erreur ou « Expliquer » (US-68 CA-1, CA-3).
            if (repondu &&
                (carte.eclaircissement.isNotEmpty ||
                    approfondi != null ||
                    approfondir != null ||
                    explication != null ||
                    expliquer != null)) ...[
              const SizedBox(height: 12),
              const RubriqueCarte('En savoir plus'),
              ZoneSelectionnable(
                texte: [
                  if (carte.eclaircissement.isNotEmpty) eclaircissement(carte.eclaircissement),
                  ?approfondi,
                  ?explication,
                ].join('\n'),
                ajouter: ajouterAuxMots,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (carte.eclaircissement.isNotEmpty) TexteAvecCode(eclaircissement(carte.eclaircissement)),
                    if (approfondi case final texte?) ...[
                      if (carte.eclaircissement.isNotEmpty) const SizedBox(height: 12),
                      BlocApprofondissement(texte: texte, sansCours: carte.section == null),
                    ] else if (approfondir case final demander?) ...[
                      if (carte.eclaircissement.isNotEmpty) const SizedBox(height: 10),
                      BoutonApprofondir(approfondir: demander, enAttente: enAttente),
                    ],
                    if (explication case final texte?) ...[
                      const SizedBox(height: 12),
                      BlocApprofondissement.erreur(texte: texte),
                    ] else if (expliquer case final demander?) ...[
                      if (carte.eclaircissement.isNotEmpty || approfondi != null) const SizedBox(height: 10),
                      BoutonApprofondir(erreur: true, approfondir: demander, enAttente: explicationAttendue),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Le sujet d'une phrase à compléter, en tête de la carte (essai d'US-56).
  String? _enTete(String? sujet) => sujet == null || sujet.isEmpty ? null : sujet[0].toUpperCase() + sujet.substring(1);

  /// [contenu] avec, à sa droite, le haut-parleur qui lit [texte] : sans libellé, un bouton entier prenait trop de
  /// place (essai du 10/12). Le lecteur d'écran lit « Écouter » (US-52 CA-4).
  Widget _avecEcoute(Widget contenu, String? texte) {
    final (dire, aLire) = (ecouter, texte);
    if (dire == null || aLire == null) return contenu;
    // La lecture d'entraînement de ce texte, juste dessous (US-96 CA-2).
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: contenu),
            const SizedBox(width: 8),
            HautParleur(ecouter: () => dire(aLire), texte: aLire),
          ],
        ),
        ResultatEntrainement(texte: aLire),
      ],
    );
  }

  /// La correction d'un exercice (phrase à trous, dictée, phrase à reconstruire), sélectionnable une fois la réponse
  /// jugée, comme la réponse d'une autre carte (US-76 CA-1 ; oubli relevé par l'utilisateur le 16/12) ; jamais avant,
  /// où le champ et les étiquettes attendent la réponse.
  Widget _correctionSelectionnable(Widget zone) =>
      repondu ? ZoneSelectionnable(texte: carte.texteComplet, ajouter: ajouterAuxMots, child: zone) : zone;

  /// La question ou les propositions, sélectionnables hors séance une fois la réponse donnée (US-79 CA-1).
  Widget _selectionnable(String texte, Widget child) =>
      toutSelectionnable && repondu ? ZoneSelectionnable(texte: texte, ajouter: ajouterAuxMots, child: child) : child;

  Widget _proposition(String p) {
    if (choix == null) return PropositionQcm(texte: p, toucher: repondre == null ? null : () => repondre!(p));
    if (p == carte.reponse) {
      return PropositionQcm(
        texte: p,
        etat: EtatProposition.juste,
        mention: p == choix ? 'Bonne réponse · votre réponse' : 'Bonne réponse',
      );
    }
    return PropositionQcm(texte: p, etat: p == choix ? EtatProposition.fausse : EtatProposition.neutre);
  }
}
