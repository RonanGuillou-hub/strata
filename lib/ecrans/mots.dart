// US-50 : l'écran « Mots » d'un module d'un cours de langue. Maquette d'US-50, version 4 validée le 9/12/2026
// (écrans M1 à M7) : deux champs en haut (le mot, le sens voulu), les mots groupés par jour d'ajout dessous ;
// « Générer », seul bouton plein, quand le clavier est fermé.
import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../donnees/depot_mots.dart';
import '../donnees/service_ia.dart' show Annulation, GenerationArretee;
import '../donnees/depot_parametres.dart';
import '../regles/generateur.dart';
import '../regles/generation_mots.dart' show motsParDemande;
import '../regles/proposition_theme.dart';
import '../regles/traduction.dart';
import '../theme/couleurs_strata.dart';
import '../theme/theme_strata.dart';
import 'composants_fiche.dart';
import 'fiche_module.dart' show ChoixDiffere, dateEnClair;
import 'navigation.dart';
import 'notification.dart';
import 'signalement.dart';
import 'titre_barre.dart';
import 'volet.dart';

/// L'écran « Mots » du module [moduleId] (CA-3 à CA-9). [langue] : le nom de la langue apprise (« anglais »).
/// [generateur] : « Générer » (US-51) ; une fois la génération lancée, l'écran se ferme et [lance] est appelé avec
/// le module, pour la suivre sur sa fiche ; sans générateur, pas de bouton. La fenêtre de confirmation s'ouvre depuis
/// cet écran : l'assistant, qui l'a ouvert, n'est plus là (essai du 9/12 : « Générer » ne faisait rien). Sans
/// [saisie], l'écran montre seulement les mots, groupés par jour d'ajout : « Tous » de la fiche du module.
class EcranMots extends StatefulWidget {
  const EcranMots({
    super.key,
    required this.moduleId,
    required this.nomModule,
    required this.nomCours,
    required this.langue,
    required this.depot,
    this.generateur,
    this.lance,
    this.saisie = true,
  });

  final int moduleId;
  final String nomModule;
  final String nomCours;
  final String langue;
  final DepotMots depot;
  final Generateur? generateur;
  final void Function(int moduleId)? lance;
  final bool saisie;

  @override
  State<EcranMots> createState() => _EtatMots();
}

class _EtatMots extends State<EcranMots> {
  late int _moduleId = widget.moduleId;
  late String _nomModule = widget.nomModule;
  List<Mot>? _mots;
  final _mot = TextEditingController();
  final _sens = TextEditingController();
  final _focusMot = FocusNode();
  final _focusSens = FocusNode();
  String? _erreur;

  /// Où va le mot quand le module est plein (CA-6) ; null tant qu'il a de la place.
  Suivant? _plein;

  /// Les cartes prévues pour chaque mot en attente (US-57 CA-4).
  var _parMot = 0;
  var _occupe = false;

  /// Ajouter un sujet de grammaire plutôt qu'un mot (US-56 CA-1).
  var _sujet = false;

  /// Demander les mots d'un thème plutôt que taper un mot (US-75 CA-1), et combien.
  var _theme = false;
  final _sujetTheme = TextEditingController();
  final _focusTheme = FocusNode();
  var _nombre = nombreDeMotsDefaut;
  String? _erreurTheme;

  /// La liste à relire (CA-3) ; l'appel en cours, que « Arrêter » coupe.
  PropositionTheme? _proposition;
  Annulation? _annulation;

  /// La traduction en cours (US-77 CA-2), que « Arrêter » coupe.
  Annulation? _enTraduction;

  /// Le mot proposé dont on corrige le sens, et son champ (CA-3).
  MotPropose? _edition;
  final _sensEdite = TextEditingController();
  final _focusSensEdite = FocusNode();

  /// Le mot qui vient d'être ajouté, en vert pâle avec « Ajouté » pendant 3 secondes (CA-3).
  int? _ajoute;
  Timer? _minuteur;

  @override
  void initState() {
    super.initState();
    _mot.addListener(() => setState(() {}));
    _sujetTheme.addListener(() => setState(() {}));
    _charger();
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    _mot.dispose();
    _sens.dispose();
    _focusMot.dispose();
    _focusSens.dispose();
    _sujetTheme.dispose();
    _focusTheme.dispose();
    _sensEdite.dispose();
    _focusSensEdite.dispose();
    _annulation?.annuler();
    _enTraduction?.annuler();
    super.dispose();
  }

  Future<void> _charger() async {
    final mots = await widget.depot.lister(_moduleId);
    final plein = await widget.depot.aDeLaPlace(_moduleId, sujet: _sujet)
        ? null
        : await widget.depot.suivant(_moduleId, sujet: _sujet);
    final parMot = await widget.depot.cartesParMot(_moduleId);
    if (mounted) setState(() => (_mots = mots, _plein = plein, _parMot = parMot));
  }

  int get _enAttente => (_mots ?? const []).where((m) => m.enAttente).length;

  /// « Ajouter », ou la touche du clavier sur le sens voulu (CA-3).
  Future<void> _ajouter() async {
    if (_mot.text.trim().isEmpty || _occupe || _plein != null) return;
    setState(() => _occupe = true);
    try {
      final mot = await widget.depot.ajouter(_moduleId, _mot.text, sens: _sujet ? null : _sens.text, sujet: _sujet);
      _mot.clear();
      _sens.clear();
      _minuteur?.cancel();
      _minuteur = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _ajoute = null);
      });
      await _charger();
      if (!mounted) return;
      setState(() => (_ajoute = mot.id, _erreur = null));
      _focusMot.requestFocus();
      final n = _enAttente;
      SemanticsService.sendAnnouncement(View.of(context), '${mot.mot}, ajouté, $n en attente', TextDirection.ltr);
    } on MotDejaPresent catch (refus) {
      setState(() => _erreur = 'Déjà dans le cours, module ${refus.module}.');
      _focusMot.requestFocus();
    } on ModulePlein {
      await _charger();
    } finally {
      if (mounted) setState(() => _occupe = false);
    }
  }

  /// « Continuer dans » ou « Créer » (CA-6) : le mot tapé y va, et la saisie continue dans ce module.
  Future<void> _continuer() async {
    final plein = _plein;
    if (plein == null) return;
    final module = plein.module ?? await widget.depot.creerSuivant(_moduleId, sujet: _sujet);
    if (!mounted) return;
    setState(() {
      _moduleId = module.id;
      _nomModule = module.nom;
      _plein = null;
      _mots = null;
    });
    await _charger();
    if (_mot.text.trim().isNotEmpty) {
      await _ajouter();
    } else {
      _focusMot.requestFocus();
    }
  }

  Future<void> _retirer(Mot mot) async {
    final oui = await showDialog<bool>(
      context: context,
      builder: (contexte) => AlertDialog(
        title: Text('Retirer « ${mot.mot} » ?'),
        content: Text('${mot.sujet ? 'Le sujet' : 'Le mot'} sort du module ; il n’a pas encore de cartes.'),
        actions: [
          OutlinedButton.icon(
            onPressed: () => Navigator.of(contexte).pop(false),
            icon: const Icon(Icons.close),
            label: const Text('Garder'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(contexte).pop(true),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Retirer'),
          ),
        ],
      ),
    );
    if (oui != true) return;
    await widget.depot.retirer(mot.id);
    await _charger();
  }

  /// Un mot tapé et pas encore ajouté (CA-8), ou une liste proposée pas encore ajoutée (US-75).
  bool get _motCommence => _theme ? _proposition != null : _mot.text.trim().isNotEmpty;

  Future<bool> _abandonner() => _theme
      ? demanderAbandon(context, 'Les mots proposés ne sont pas encore ajoutés.', titre: 'Abandonner ces mots ?')
      : demanderAbandon(
          context,
          '« ${_mot.text.trim()} » n’est pas encore ajouté.',
          titre: _sujet ? 'Abandonner ce sujet ?' : 'Abandonner ce mot ?',
        );

  /// « Proposer » (US-75 CA-2) : un appel court ; le thème vague est dit sous le champ (CA-5), les autres erreurs
  /// dans une notification rouge.
  Future<void> _proposer() async {
    final generateur = widget.generateur;
    final theme = _sujetTheme.text.trim();
    if (generateur == null || theme.isEmpty || _annulation != null) return;
    FocusScope.of(context).unfocus();
    final annulation = Annulation();
    setState(() => (_annulation = annulation, _erreurTheme = null, _proposition = null, _edition = null));
    try {
      final proposition = await generateur.proposeurTheme.proposer(_moduleId, theme, _nombre, annulation: annulation);
      if (mounted && !annulation.annulee) setState(() => _proposition = proposition);
    } on ThemeImpossible catch (e) {
      if (!mounted || annulation.annulee) return;
      if (e.aPreciser) {
        setState(() => _erreurTheme = e.message);
        _focusTheme.requestFocus();
      } else {
        signaler(context, e.message, nature: NatureNotification.erreur);
      }
    } on GenerationArretee {
      // « Arrêter » : rien à dire.
    } finally {
      if (mounted && identical(_annulation, annulation)) setState(() => _annulation = null);
    }
  }

  /// « Traduire » (US-77) : un appel court, puis le volet des traductions ; celle choisie remplit le mot, le mot tapé
  /// devient le sens voulu (CA-3). Un mot inconnu est dit sous le champ (CA-4).
  Future<void> _traduire() async {
    final generateur = widget.generateur;
    final tape = _mot.text.trim();
    if (generateur == null || tape.isEmpty || _enTraduction != null) return;
    FocusScope.of(context).unfocus();
    final annulation = Annulation();
    setState(() => (_enTraduction = annulation, _erreur = null));
    try {
      final traductions = await generateur.traducteur.traduire(_moduleId, tape, annulation: annulation);
      if (!mounted || annulation.annulee) return;
      setState(() => _enTraduction = null);
      final choix = await ouvrirVoletChoix<String>(
        context,
        titre: 'Traduire « $tape »',
        actuel: '',
        choix: [
          for (final t in traductions)
            Choix(
              t.mot,
              t.mot,
              explication: switch ([if (t.nuance.isNotEmpty) t.nuance, if (t.dejaLa) 'Déjà dans le cours']) {
                [] => null,
                final l => l.join(' · '),
              },
            ),
        ],
      );
      if (choix == null || !mounted) return;
      setState(() {
        _mot.text = choix.valeur;
        _sens.text = tape;
      });
    } on TraductionImpossible catch (e) {
      if (!mounted || annulation.annulee) return;
      if (e.sousLeChamp) {
        setState(() => _erreur = e.message);
        _focusMot.requestFocus();
      } else {
        signaler(context, e.message, nature: NatureNotification.erreur);
      }
    } on GenerationArretee {
      // « Arrêter » : rien à dire.
    } finally {
      if (mounted && identical(_enTraduction, annulation)) setState(() => _enTraduction = null);
    }
  }

  void _arreterTraduction() {
    _enTraduction?.annuler();
    setState(() => _enTraduction = null);
  }

  void _arreter() {
    _annulation?.annuler();
    setState(() => _annulation = null);
  }

  /// « Ajouter » (US-75 CA-4) : les mots retenus deviennent des mots en attente, le module suivant prenant la suite.
  Future<void> _ajouterListe() async {
    final proposition = _proposition;
    if (proposition == null || _occupe) return;
    final retenus = [
      for (final m in proposition.mots)
        if (m.retenu) (mot: m.mot, sens: m.sens),
    ];
    if (retenus.isEmpty) return;
    setState(() => _occupe = true);
    try {
      final ajoutes = await widget.depot.ajouterListe(_moduleId, retenus);
      _sujetTheme.clear();
      setState(() => (_proposition = null, _edition = null));
      await _charger();
      if (mounted) signaler(context, annonceListe(ajoutes));
    } finally {
      if (mounted) setState(() => _occupe = false);
    }
  }

  /// Ouvre la correction du sens, le curseur dans son champ (second essai : « autofocus » ne suffit pas quand un autre
  /// élément a déjà le focus).
  void _editer(MotPropose mot) {
    _sensEdite.value = TextEditingValue(
      text: mot.sens,
      selection: TextSelection.collapsed(offset: mot.sens.length),
    );
    setState(() => _edition = mot);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusSensEdite.requestFocus();
    });
  }

  void _garderSens() {
    final mot = _edition;
    if (mot == null) return;
    setState(() => (mot.sens = _sensEdite.text.trim(), _edition = null));
  }

  @override
  Widget build(BuildContext context) {
    final clavierOuvert = MediaQuery.viewInsetsOf(context).bottom > 0;
    final generateur = widget.generateur;
    return PopScope<void>(
      canPop: !_motCommence,
      onPopInvokedWithResult: (sorti, _) async {
        if (sorti) return;
        if (await _abandonner() && mounted) {
          _mot.clear();
          if (mounted) Navigator.of(this.context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: CouleursStrata.grisClair,
        appBar: AppBar(
          leading: RetourEtAccueil(avantAccueil: () async => !_motCommence || await _abandonner()),
          leadingWidth: largeurRetourEtAccueil,
          title: TitreBarre(
            _nomModule,
            sousTitre: 'Mots · ${widget.nomCours}',
            lecture: '$_nomModule, mots du cours ${widget.nomCours}',
          ),
          actions: const [BoutonSignaler()],
        ),
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.saisie && !_theme)
                Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), child: _saisie()),
              Expanded(
                child: _mots == null
                    ? const Center(child: CircularProgressIndicator())
                    // Thème (US-75, maquette du 13/12, variante A) : la liste à relire sous le formulaire, qui défile
                    // avec elle.
                    : _theme
                    ? ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                        children: [
                          _saisie(),
                          const SizedBox(height: 16),
                          if (_proposition case final p?) ..._liste(p) else ..._jours(_mots!),
                        ],
                      )
                    : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: _jours(_mots!)),
              ),
            ],
          ),
        ),
        // « Générer », seul bouton plein, quand le clavier est fermé et qu'un mot attend (CA-7).
        bottomNavigationBar: !clavierOuvert && _theme && _proposition != null
            ? _barreListe(_proposition!)
            : !clavierOuvert && _enAttente > 0 && generateur != null
            ? BarreUneAction(
                bouton: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: () async {
                    final id = _moduleId;
                    if (await genererLesMots(this.context, generateur: generateur, moduleId: id)) {
                      if (mounted) Navigator.of(this.context).pop();
                      widget.lance?.call(id);
                    } else {
                      await _charger();
                    }
                  },
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Générer'),
                ),
              )
            : null,
      ),
    );
  }

  Widget _saisie() => BlocChamps(
    children: [
      ChoixMotGrammaire(
        sujet: _sujet,
        theme: _theme,
        choisir: (sujet) {
          setState(() => (_sujet = sujet, _theme = false, _erreur = null));
          _charger();
          _focusMot.requestFocus();
        },
        choisirTheme: widget.generateur == null
            ? null
            : () {
                setState(() => (_sujet = false, _theme = true, _erreur = null));
                _charger();
                _focusTheme.requestFocus();
              },
      ),
      const SizedBox(height: 14),
      if (_theme) ..._champsTheme() else ..._champsMot(),
    ],
  );

  List<Widget> _champsMot() => [
    TextField(
      key: const ValueKey('champ-mot'),
      controller: _mot,
      style: styleChamp,
      focusNode: _focusMot,
      autofocus: true,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: _sujet ? TextInputAction.done : TextInputAction.next,
      onChanged: (_) {
        if (_erreur != null) setState(() => _erreur = null);
      },
      onSubmitted: (_) => _sujet ? _ajouter() : _focusSens.requestFocus(),
      decoration: InputDecoration(
        labelText: _sujet ? 'Sujet de grammaire' : 'Mot ou expression en ${widget.langue.toLowerCase()}',
        hintText: _sujet ? 'present perfect ou past simple' : null,
        helperText: _sujet
            ? 'Dix phrases à compléter.'
            : widget.generateur == null
            ? null
            : 'Un mot dans votre langue ? « Traduire » le donne en ${widget.langue.toLowerCase()}.',
        helperMaxLines: 2,
        errorText: _erreur,
        errorMaxLines: 2,
      ),
    ),
    const SizedBox(height: 10),
    if (!_sujet)
      TextField(
        key: const ValueKey('champ-sens'),
        controller: _sens,
        style: styleChamp,
        focusNode: _focusSens,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _ajouter(),
        decoration: const InputDecoration(labelText: 'Sens voulu (facultatif)', hintText: 'la rive, pas la banque'),
      ),
    if (!_sujet) const SizedBox(height: 10),
    if (_plein case final plein?)
      _AlertePlein(nomModule: _nomModule, mot: _mot.text.trim(), sujet: _sujet, suivant: plein, continuer: _continuer)
    else if (_enTraduction != null)
      Row(
        children: [
          const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Strata traduit « ${_mot.text.trim()} »…',
              style: const TextStyle(fontSize: 15, color: CouleursStrata.texte),
            ),
          ),
          OutlinedButton.icon(
            onPressed: _arreterTraduction,
            icon: const Icon(Icons.close),
            label: const Text('Arrêter'),
          ),
        ],
      )
    else
      Wrap(
        alignment: WrapAlignment.end,
        spacing: 8,
        runSpacing: 8,
        children: [
          if (!_sujet && widget.generateur != null)
            OutlinedButton.icon(
              key: const ValueKey('traduire'),
              onPressed: _motCommence && !_occupe ? _traduire : null,
              icon: const Icon(Icons.language),
              label: const Text('Traduire'),
            ),
          FilledButton.icon(
            onPressed: _motCommence && !_occupe ? _ajouter : null,
            icon: const Icon(Icons.add),
            label: const Text('Ajouter'),
          ),
        ],
      ),
  ];

  /// Le thème, le nombre de mots et « Proposer » (US-75 CA-1, CA-2, CA-5).
  List<Widget> _champsTheme() {
    final i = nombresDeMots.indexOf(_nombre);
    final libre = _annulation == null;
    return [
      TextField(
        key: const ValueKey('champ-theme'),
        controller: _sujetTheme,
        focusNode: _focusTheme,
        style: styleChamp,
        enabled: libre,
        textInputAction: TextInputAction.done,
        onChanged: (_) {
          if (_erreurTheme != null) setState(() => _erreurTheme = null);
        },
        onSubmitted: (_) => _proposer(),
        decoration: InputDecoration(
          labelText: 'Thème',
          hintText: 'la cuisine, niveau B2',
          helperText: 'Le niveau du cours, sauf s’il est écrit dans le thème.',
          helperMaxLines: 2,
          errorText: _erreurTheme,
          errorMaxLines: 3,
        ),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Nombre de mots', style: TextStyle(fontSize: 16, color: CouleursStrata.texte)),
                Text('10, 20 ou 30', style: TextStyle(fontSize: 14, color: CouleursStrata.texteSecondaire)),
              ],
            ),
          ),
          IconButton.outlined(
            tooltip: 'Moins de mots',
            onPressed: libre && i > 0 ? () => setState(() => _nombre = nombresDeMots[i - 1]) : null,
            icon: const Icon(Icons.remove),
          ),
          SizedBox(
            width: 48,
            child: Text(
              '$_nombre',
              key: const ValueKey('nombre-mots'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
            ),
          ),
          IconButton.outlined(
            tooltip: 'Plus de mots',
            onPressed: libre && i < nombresDeMots.length - 1
                ? () => setState(() => _nombre = nombresDeMots[i + 1])
                : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      const SizedBox(height: 12),
      if (!libre)
        Row(
          children: [
            const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Strata cherche $_nombre mots…',
                style: const TextStyle(fontSize: 15, color: CouleursStrata.texte),
              ),
            ),
            OutlinedButton.icon(onPressed: _arreter, icon: const Icon(Icons.close), label: const Text('Arrêter')),
          ],
        )
      else
        Align(
          alignment: Alignment.centerRight,
          child: _proposition == null
              ? FilledButton.icon(
                  onPressed: _sujetTheme.text.trim().isEmpty ? null : _proposer,
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Proposer'),
                )
              : OutlinedButton.icon(
                  onPressed: _sujetTheme.text.trim().isEmpty ? null : _proposer,
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Proposer'),
                ),
        ),
    ];
  }

  /// La liste à relire (US-75 CA-3) : un interrupteur par mot, ouvert au départ ; toucher un mot corrige son sens.
  List<Widget> _liste(PropositionTheme p) {
    final retenus = p.mots.where((m) => m.retenu).length;
    return [
      Padding(
        padding: const EdgeInsets.only(left: 2, right: 2, bottom: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${p.mots.length} ${p.mots.length > 1 ? 'mots proposés' : 'mot proposé'} · ${p.niveau}',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
              ),
            ),
            Text(
              '$retenus ${retenus > 1 ? 'retenus' : 'retenu'}',
              style: const TextStyle(fontSize: 14, color: CouleursStrata.texteSecondaire),
            ),
          ],
        ),
      ),
      if (p.dejaLa.isNotEmpty)
        Container(
          key: const ValueKey('mots-deja-la'),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: CouleursStrata.etatBleu, borderRadius: BorderRadius.circular(10)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline, color: CouleursStrata.marine, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(dejaLaEnClair(p.dejaLa), style: const TextStyle(fontSize: 14, color: CouleursStrata.texte)),
              ),
            ],
          ),
        ),
      if (p.mots.isNotEmpty)
        CadreFiche(
          child: Column(
            children: [
              for (final (i, m) in p.mots.indexed) ...[
                if (i > 0) const Divider(height: 1, color: CouleursStrata.filetLeger),
                if (identical(m, _edition)) _ligneEditee(m) else _ligneProposee(m),
              ],
            ],
          ),
        ),
    ];
  }

  Widget _ligneProposee(MotPropose m) => Row(
    key: ValueKey('propose-${m.mot}'),
    children: [
      Expanded(
        child: InkWell(
          onTap: _occupe ? null : () => _editer(m),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
              child: Opacity(
                opacity: m.retenu ? 1 : 0.6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      m.mot,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
                    ),
                    if (m.sens.isNotEmpty)
                      Text(
                        m.sens,
                        style: const TextStyle(
                          fontSize: 14,
                          color: CouleursStrata.texteSecondaire,
                          decoration: TextDecoration.underline,
                          decorationStyle: TextDecorationStyle.dotted,
                          decorationColor: CouleursStrata.texteSecondaire,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      Semantics(
        label: 'Retenir ${m.mot}',
        child: Switch(value: m.retenu, onChanged: _occupe ? null : (v) => setState(() => m.retenu = v)),
      ),
      const SizedBox(width: 8),
    ],
  );

  /// La ligne en correction, sur fond bleu pâle et filet gris (essai d'US-75 : on ne voyait pas quelle ligne
  /// s'ouvrait) ; « Annuler » et « Garder » en icônes seules, avec leur info-bulle.
  Widget _ligneEditee(MotPropose m) => Container(
    key: ValueKey('edition-${m.mot}'),
    decoration: BoxDecoration(
      // Plus doux après le second essai (« un peu fort, sort de notre charte ») : bleu des bandeaux de filtres à moitié,
      // filet ordinaire.
      color: CouleursStrata.etatBleu.withValues(alpha: 0.5),
      border: Border.all(color: CouleursStrata.filet),
    ),
    padding: const EdgeInsets.fromLTRB(14, 10, 12, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          m.mot,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey('champ-sens-propose'),
          controller: _sensEdite,
          focusNode: _focusSensEdite,
          style: styleChamp,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _garderSens(),
          decoration: const InputDecoration(labelText: 'Sens voulu'),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            IconButton.outlined(
              tooltip: 'Annuler',
              onPressed: () => setState(() => _edition = null),
              icon: const Icon(Icons.close),
            ),
            const SizedBox(width: 8),
            IconButton.filled(tooltip: 'Garder', onPressed: _garderSens, icon: const Icon(Icons.check)),
          ],
        ),
      ],
    ),
  );

  /// « Annuler » écarte la liste ; « Ajouter 16 » ajoute les mots retenus (US-75 CA-4).
  Widget _barreListe(PropositionTheme p) {
    final n = p.mots.where((m) => m.retenu).length;
    return BarreUneAction(
      bouton: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: _occupe ? null : () => setState(() => (_proposition = null, _edition = null)),
              icon: const Icon(Icons.close),
              label: const Text('Annuler'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              key: const ValueKey('ajouter-liste'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: _occupe || n == 0 ? null : _ajouterListe,
              icon: const Icon(Icons.add),
              label: Text('Ajouter $n'),
            ),
          ),
        ],
      ),
    );
  }

  /// Les mots groupés par jour d'ajout, du plus récent au plus ancien (CA-4) ; « Aujourd'hui » toujours en tête.
  List<Widget> _jours(List<Mot> mots) {
    final maintenant = DateTime.now();
    final aujourdhui = DateTime(maintenant.year, maintenant.month, maintenant.day);
    final jours = <DateTime, List<Mot>>{aujourdhui: []};
    for (final m in mots) {
      (jours[DateTime(m.ajoute.year, m.ajoute.month, m.ajoute.day)] ??= []).add(m);
    }
    final ordre = jours.keys.toList()..sort((a, b) => b.compareTo(a));
    return [
      for (final jour in ordre) ...[
        _TeteJour(
          titre: jour == aujourdhui
              ? 'Aujourd’hui'
              : jour == aujourdhui.subtract(const Duration(days: 1))
              ? 'Hier'
              : dateEnClair(jour),
          mots: jours[jour]!,
        ),
        CadreFiche(
          child: jours[jour]!.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(Icons.translate, color: CouleursStrata.texteSecondaire),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Aucun mot aujourd’hui.',
                          style: TextStyle(fontSize: 15, color: CouleursStrata.texte),
                        ),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    for (final (i, m) in jours[jour]!.indexed) ...[
                      if (i > 0) const Divider(height: 1, color: CouleursStrata.filetLeger),
                      LigneMot(
                        mot: m,
                        neuf: m.id == _ajoute,
                        prevues: _parMot,
                        retirer: m.enAttente ? () => _retirer(m) : null,
                      ),
                    ],
                  ],
                ),
        ),
        const SizedBox(height: 16),
      ],
    ];
  }
}

/// La ligne des mots déjà dans le cours, retirés d'une liste sur un thème (US-75 CA-3).
String dejaLaEnClair(List<String> mots) => mots.length == 1
    ? '1 mot déjà dans le cours est retiré : ${mots.single}.'
    : '${mots.length} mots déjà dans le cours sont retirés : ${mots.join(', ')}.';

/// Le bandeau après l'ajout d'une liste (US-75 CA-4) : « 16 mots ajoutés », et le partage entre modules s'il y en a
/// plusieurs.
String annonceListe(Map<String, int> ajoutes) {
  final n = ajoutes.values.fold(0, (total, k) => total + k);
  if (n == 0) return 'Aucun mot ajouté : ils sont déjà dans le cours.';
  final mots = n == 1 ? '1 mot ajouté' : '$n mots ajoutés';
  if (ajoutes.length < 2) return mots;
  return '$mots : ${ajoutes.entries.map((e) => '${e.value} à ${e.key}').join(', ')}.';
}

/// « 2 mots », « 1 sujet », « 2 mots, 1 sujet » (US-56).
String compterMots(List<Mot> mots) {
  final s = mots.where((m) => m.sujet).length;
  final n = mots.length - s;
  return [
    if (n > 0 || s == 0) '$n ${n > 1 ? 'mots' : 'mot'}',
    if (s > 0) '$s ${s > 1 ? 'sujets' : 'sujet'}',
  ].join(', ');
}

String _cartes(int n) => n == 1 ? '1 carte' : '$n cartes';

/// L'en-tête d'un jour : le nombre de ses mots et de leurs cartes générées (remarque de l'utilisateur, 10/12), ou
/// « en attente » si aucun n'en a.
class _TeteJour extends StatelessWidget {
  const _TeteJour({required this.titre, required this.mots});
  final String titre;
  final List<Mot> mots;

  @override
  Widget build(BuildContext context) {
    final n = mots.length;
    final cartes = mots.fold(0, (total, m) => total + m.nbCartes);
    return Padding(
      padding: const EdgeInsets.only(left: 2, right: 2, bottom: 8),
      child: Row(
        children: [
          Expanded(child: TitreSection(titre)),
          if (n > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '${compterMots(mots)}${cartes == 0 ? ' en attente' : ' · ${_cartes(cartes)}'}',
                style: const TextStyle(fontSize: 13, color: CouleursStrata.texte),
              ),
            ),
        ],
      ),
    );
  }
}

/// La ligne d'un mot (CA-3, CA-4) : le mot et son sens voulu ; « Ajouté » juste après l'ajout, « 3 cartes prévues »
/// en ambre pour un mot sans cartes ([prevues]), sinon le nombre de ses cartes, en vert ; la poubelle d'un mot en attente. Partagée avec
/// l'encart « Mots » de la fiche du module (CA-2), sans poubelle.
class LigneMot extends StatelessWidget {
  const LigneMot({super.key, required this.mot, required this.prevues, this.neuf = false, this.retirer});
  final Mot mot;
  final int prevues;
  final bool neuf;
  final VoidCallback? retirer;

  @override
  Widget build(BuildContext context) {
    // Une ligne grise (US-63 CA-5) : l'ambre reste à la pastille du titre, « 4 mots en attente ».
    final n = mot.prevues(prevues);
    final texte = mot.enAttente ? '${_cartes(n)} ${n == 1 ? 'prévue' : 'prévues'}' : _cartes(mot.nbCartes);
    return AnimatedContainer(
      key: ValueKey('mot-${mot.mot}'),
      duration: const Duration(milliseconds: 300),
      color: neuf ? CouleursStrata.vertClair : CouleursStrata.blanc,
      constraints: const BoxConstraints(minHeight: 56),
      padding: EdgeInsets.only(left: 12, right: retirer == null ? 12 : 0, top: 6, bottom: 6),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(mot.sujet ? Icons.rule : Icons.translate, color: CouleursStrata.marine, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mot.mot,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
                ),
                if (mot.phrase case final p?)
                  Text(
                    p,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, color: CouleursStrata.texteSecondaire),
                  ),
                if (mot.sens case final s?)
                  Text(s, style: const TextStyle(fontSize: 14, color: CouleursStrata.texteSecondaire)),
              ],
            ),
          ),
          if (neuf)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: CouleursStrata.etatVert, borderRadius: BorderRadius.circular(12)),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check, size: 16, color: CouleursStrata.vertTexte),
                  SizedBox(width: 4),
                  Text(
                    'Ajouté',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: CouleursStrata.vertTexte),
                  ),
                ],
              ),
            )
          else
            Text(texte, style: const TextStyle(fontSize: 14, color: CouleursStrata.texteSecondaire)),
          if (retirer != null)
            IconButton(
              tooltip: 'Retirer ${mot.mot}',
              onPressed: retirer,
              icon: const Icon(Icons.delete_outline, color: CouleursStrata.marine),
            ),
        ],
      ),
    );
  }
}

/// L'alerte d'un module plein, à la place d'« Ajouter » (CA-6, maquette M5).
class _AlertePlein extends StatelessWidget {
  const _AlertePlein({
    required this.nomModule,
    required this.mot,
    required this.suivant,
    required this.continuer,
    this.sujet = false,
  });
  final String nomModule;
  final String mot;
  final bool sujet;
  final Suivant suivant;
  final VoidCallback continuer;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('module-plein'),
    padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
    decoration: BoxDecoration(
      color: CouleursStrata.dangerClair,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: CouleursStrata.etatRouge),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.block, color: CouleursStrata.dangerFonce),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$nomModule est plein',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CouleursStrata.dangerFonce),
              ),
              const SizedBox(height: 2),
              Text(
                mot.isEmpty
                    ? 'Il n’a plus la place des cartes d’un ${sujet ? 'sujet' : 'mot'}. Les suivants iront dans le module suivant.'
                    : 'Il n’a plus la place des cartes d’un ${sujet ? 'sujet' : 'mot'}. « $mot » peut aller dans le module suivant.',
                style: const TextStyle(fontSize: 14, color: CouleursStrata.dangerFonce),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: continuer,
                  icon: Icon(suivant.module == null ? Icons.add : Icons.arrow_forward),
                  label: Text(suivant.module == null ? 'Créer ${suivant.nom}' : 'Continuer dans ${suivant.nom}'),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// « Générer les cartes ? » (US-51 CA-1) : le nombre de mots en attente du module et de cartes attendues, et
/// « Maintenant » ou « En différé », le dernier choix retenu (US-87 CA-1) ; confirmé, la génération des mots est
/// lancée. Rend vrai si elle l'est.
Future<bool> genererLesMots(BuildContext context, {required Generateur generateur, required int moduleId}) async {
  // Une génération en différé attend déjà son lot : les mots ajoutés depuis attendent la suivante (US-87 CA-5).
  if (generateur.suivre(moduleId).value is GenerationEnAttente) {
    signaler(context, 'Une génération en différé est en cours : ces mots attendront la suivante.');
    return false;
  }
  final attente = [...(await DepotMots(generateur.base).lister(moduleId)).where((m) => m.enAttente)];
  final n = attente.length;
  final parMot = await DepotMots(generateur.base).cartesParMot(moduleId); // US-57
  final prevues = attente.fold(0, (total, m) => total + m.prevues(parMot));
  final parametres = DepotParametres(generateur.base);
  var differee = generateur.differePropose && await parametres.generationDifferee();
  if (n == 0 || !context.mounted) return false;
  final direct = n > motsParDemande || attente.where((m) => m.sujet).length > 1
      ? 'quelques minutes'
      : 'moins d’une minute';
  final confirme = await showDialog<bool>(
    context: context,
    builder: (contexte) => StatefulBuilder(
      builder: (contexte, changer) => AlertDialog(
        title: const Text('Générer les cartes ?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (generateur.differePropose) ...[
              ChoixDiffere(differee: differee, choisir: (choix) => changer(() => differee = choix)),
              const SizedBox(height: 12),
            ],
            Text(
              '${compterMots(attente)} · environ ${_cartes(prevues)} à vérifier · '
              '${differee ? ChoixDiffere.delai(true) : '$direct.'}',
            ),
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
            icon: const Icon(Icons.auto_awesome),
            label: const Text('Générer'),
          ),
        ],
      ),
    ),
  );
  if (confirme != true) return false;
  if (generateur.differePropose) await parametres.reglerGenerationDifferee(differee: differee);
  if (differee) {
    generateur.lancerMotsEnDiffere(moduleId);
  } else {
    generateur.lancerMots(moduleId);
  }
  return true;
}
