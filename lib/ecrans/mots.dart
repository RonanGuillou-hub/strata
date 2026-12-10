// US-50 : l'écran « Mots » d'un module d'un cours de langue. Maquette d'US-50, version 4 validée le 9/12/2026
// (écrans M1 à M7) : deux champs en haut (le mot, le sens voulu), les mots groupés par jour d'ajout dessous ;
// « Générer », seul bouton plein, quand le clavier est fermé.
import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../donnees/depot_mots.dart';
import '../regles/generateur.dart';
import '../regles/generation_mots.dart' show motsParDemande;
import '../theme/couleurs_strata.dart';
import '../theme/theme_strata.dart';
import 'composants_fiche.dart';
import 'fiche_module.dart' show dateEnClair;
import 'navigation.dart';
import 'signalement.dart';
import 'titre_barre.dart';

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

  /// Le mot qui vient d'être ajouté, en vert pâle avec « Ajouté » pendant 3 secondes (CA-3).
  int? _ajoute;
  Timer? _minuteur;

  @override
  void initState() {
    super.initState();
    _mot.addListener(() => setState(() {}));
    _charger();
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    _mot.dispose();
    _sens.dispose();
    _focusMot.dispose();
    _focusSens.dispose();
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

  /// Un mot tapé et pas encore ajouté (CA-8).
  bool get _motCommence => _mot.text.trim().isNotEmpty;

  Future<bool> _abandonner() => demanderAbandon(
    context,
    '« ${_mot.text.trim()} » n’est pas encore ajouté.',
    titre: _sujet ? 'Abandonner ce sujet ?' : 'Abandonner ce mot ?',
  );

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
              if (widget.saisie) Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), child: _saisie()),
              Expanded(
                child: _mots == null
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: _jours(_mots!)),
              ),
            ],
          ),
        ),
        // « Générer », seul bouton plein, quand le clavier est fermé et qu'un mot attend (CA-7).
        bottomNavigationBar: !clavierOuvert && _enAttente > 0 && generateur != null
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
      SegmentedButton<bool>(
        key: const ValueKey('choix-ajout'),
        segments: const [
          ButtonSegment(value: false, icon: Icon(Icons.translate), label: Text('Mot')),
          ButtonSegment(value: true, icon: Icon(Icons.rule), label: Text('Grammaire')),
        ],
        selected: {_sujet},
        showSelectedIcon: false,
        onSelectionChanged: (choix) {
          setState(() => (_sujet = choix.single, _erreur = null));
          _charger();
          _focusMot.requestFocus();
        },
      ),
      const SizedBox(height: 14),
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
          helperText: _sujet ? 'Dix phrases à compléter.' : null,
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
      else
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: _motCommence && !_occupe ? _ajouter : null,
            icon: const Icon(Icons.add),
            label: const Text('Ajouter'),
          ),
        ),
    ],
  );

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

/// « Générer les cartes ? » (US-51 CA-1) : le nombre de mots en attente du module et de cartes attendues ; confirmé,
/// la génération des mots est lancée. Rend vrai si elle l'est.
Future<bool> genererLesMots(BuildContext context, {required Generateur generateur, required int moduleId}) async {
  final attente = [...(await DepotMots(generateur.base).lister(moduleId)).where((m) => m.enAttente)];
  final n = attente.length;
  final parMot = await DepotMots(generateur.base).cartesParMot(moduleId); // US-57
  final prevues = attente.fold(0, (total, m) => total + m.prevues(parMot));
  if (n == 0 || !context.mounted) return false;
  final confirme = await showDialog<bool>(
    context: context,
    builder: (contexte) => AlertDialog(
      title: const Text('Générer les cartes ?'),
      content: Text(
        '${compterMots(attente)} · environ ${_cartes(prevues)} à vérifier · '
        '${n > motsParDemande || attente.where((m) => m.sujet).length > 1 ? 'quelques minutes' : 'moins d’une minute'}.',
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
  );
  if (confirme != true) return false;
  generateur.lancerMots(moduleId);
  return true;
}
