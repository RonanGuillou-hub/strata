// « Ajouter un mot » : un texte partagé par une autre application (US-55, maquette validée le 10/12/2026, variante A).
import 'package:material_ui/material_ui.dart';

import '../donnees/depot_cours.dart';
import '../donnees/depot_modules.dart';
import '../donnees/depot_mots.dart';
import '../regles/partage.dart';
import '../theme/couleurs_strata.dart';
import '../theme/theme_strata.dart';
import 'composants_fiche.dart';
import 'titre_barre.dart';
import 'volet.dart';

/// Ajoute à un module un mot du [texte] partagé. L'écran se ferme en rendant le message à montrer (« wander » ajouté à
/// Semaine 2), ou null si rien n'est ajouté ; [ouvrirCours] mène aux cours, quand aucun n'est un cours de langue.
/// Ouvert depuis une carte (US-76), [texte] est le mot sélectionné, [phrase] celle d'où il vient, et [coursId] le cours
/// de la séance, choisi avec son module courant.
class EcranPartage extends StatefulWidget {
  const EcranPartage({
    super.key,
    required this.texte,
    required this.depotCours,
    required this.depotModules,
    required this.ouvrirCours,
    this.phrase,
    this.coursId,
  });
  final String texte;
  final String? phrase;
  final int? coursId;

  /// Ouvert depuis une carte de Strata (US-76), et non depuis une autre application.
  bool get depuisUneCarte => coursId != null;
  final DepotCours depotCours;
  final DepotModules depotModules;
  final VoidCallback ouvrirCours;

  @override
  State<EcranPartage> createState() => _EtatPartage();
}

class _EtatPartage extends State<EcranPartage> {
  late final String _texte = nettoyerPartage(widget.texte);
  late final bool _unMot = widget.depuisUneCarte || _texte.isEmpty || estUnMot(_texte);
  late final List<String> _mots = _unMot ? const [] : _texte.split(' ');

  /// Le texte ressemble à un sujet de grammaire (« seem vs look ») : « Grammaire » est choisi d'avance (CA-6).
  late final bool _ressembleASujet = !widget.depuisUneCarte && estUnSujet(_texte);

  /// Ajouter un sujet de grammaire plutôt qu'un mot (CA-6).
  late bool _sujet = _ressembleASujet;
  late final _mot = TextEditingController(text: _unMot || _sujet ? _texte : '');
  late final _depot = DepotMots(widget.depotModules.base);
  Choisis? _choisis;

  /// Les cours de langue ; null pendant la lecture.
  List<Cours>? _cours;
  Cours? _choisi;

  /// Les modules du cours qui peuvent recevoir un mot, et celui choisi ; null : un nouveau module, [_nouveau].
  var _modules = const <Module>[];
  Module? _module;
  var _nouveau = '';
  String? _erreur;
  var _occupe = false;

  @override
  void initState() {
    super.initState();
    _mot.addListener(() => setState(() => _erreur = null));
    _charger();
  }

  @override
  void dispose() {
    _mot.dispose();
    super.dispose();
  }

  Future<void> _charger() async {
    final cours = [
      for (final c in await widget.depotCours.lister())
        if (c.deLangue) c,
    ];
    final dernier = await _depot.dernierAjout();
    if (cours.where((c) => c.id == widget.coursId).firstOrNull case final seance?) {
      await _prendre(seance);
    } else if (cours.isNotEmpty) {
      await _prendre(cours.where((c) => c.id == dernier?.coursId).firstOrNull ?? cours.first, dernier?.moduleId);
    }
    if (mounted) setState(() => _cours = cours);
  }

  /// Le cours choisi, avec le module [moduleId] s'il peut encore recevoir un mot, sinon son module courant.
  Future<void> _prendre(Cours cours, [int? moduleId]) async {
    final modules = await _depot.modulesOuverts(cours.id, sujet: _sujet);
    final nouveau = await _depot.nomNouveauModule(cours.id);
    if (!mounted) return;
    setState(() {
      _choisi = cours;
      _modules = modules;
      _nouveau = nouveau;
      _module = modules.where((m) => m.id == moduleId).firstOrNull ?? modules.firstOrNull;
      _erreur = null;
    });
  }

  /// « Mot » ou « Grammaire » (CA-6) : les modules qui ont la place changent ; un sujet reconnu remplit le champ.
  Future<void> _choisirType(bool sujet) async {
    setState(() => (_sujet = sujet, _choisis = null));
    if (_ressembleASujet && !_unMot) {
      if (sujet && _mot.text.isEmpty) _mot.text = _texte;
      if (!sujet && _mot.text == _texte) _mot.clear();
    }
    await _prendre(_choisi!, _module?.id);
  }

  Future<void> _choisirCours() async {
    final c = await ouvrirVoletChoix<int>(
      context,
      titre: 'Cours',
      actuel: _choisi!.id,
      choix: [for (final c in _cours!) Choix(c.id, c.nom)],
    );
    if (c != null) await _prendre(_cours!.firstWhere((x) => x.id == c.valeur));
  }

  Future<void> _choisirModule() async {
    final c = await ouvrirVoletChoix<int?>(
      context,
      titre: 'Module',
      actuel: _module?.id,
      choix: [
        for (final m in _modules) Choix(m.id, m.nom),
        Choix(null, _nouveau, explication: 'Nouveau module.'),
      ],
    );
    if (c == null || !mounted) return;
    setState(() {
      _module = _modules.where((m) => m.id == c.valeur).firstOrNull;
      _erreur = null;
    });
  }

  void _toucher(int i) {
    final c = toucherMot(_choisis, i);
    _mot.text = c == null ? '' : expression(_mots, c);
    setState(() => _choisis = c);
  }

  Future<void> _ajouter() async {
    final cours = _choisi;
    if (cours == null || _occupe || _mot.text.trim().isEmpty) return;
    setState(() => _occupe = true);
    try {
      final module = _module ?? await widget.depotModules.creer(coursId: cours.id, nom: _nouveau);
      _module = module;
      final mot = await _depot.ajouter(
        module.id,
        _mot.text,
        sujet: _sujet,
        phrase: widget.depuisUneCarte
            ? widget.phrase
            : _unMot || _sujet
            ? null
            : phraseAutour(_mots, _choisis?.debut ?? 0),
      );
      if (mounted) Navigator.of(context).pop('« ${mot.mot} » ajouté à ${module.nom}');
    } on MotDejaPresent catch (refus) {
      setState(() => _erreur = 'Déjà dans le cours, module ${refus.module}.');
    } on ModulePlein {
      setState(() => _erreur = '${_module!.nom} est plein : choisissez un autre module.');
    } on ModuleFige {
      setState(
        () => _erreur = 'Les cartes de ${_module!.nom} attendent d’être vérifiées : choisissez un autre module.',
      );
    } finally {
      if (mounted) setState(() => _occupe = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: CouleursStrata.grisClair,
    appBar: AppBar(
      leading: CloseButton(onPressed: () => Navigator.of(context).pop()),
      title: TitreBarre(
        _sujet ? 'Ajouter un sujet' : 'Ajouter un mot',
        sousTitre: widget.depuisUneCarte ? 'Depuis une carte' : 'Depuis une autre application',
        lecture:
            'Ajouter ${_sujet ? 'un sujet' : 'un mot'}, '
            '${widget.depuisUneCarte ? 'depuis une carte' : 'depuis une autre application'}',
      ),
    ),
    body: SafeArea(
      bottom: false,
      child: switch (_cours) {
        null => const Center(child: CircularProgressIndicator()),
        [] => _sansCours(),
        _ => ListView(padding: const EdgeInsets.all(16), children: _champs()),
      },
    ),
    bottomNavigationBar: (_cours ?? const []).isEmpty
        ? null
        // Au-dessus du clavier, quand on corrige le mot.
        : Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: BarreUneAction(
              bouton: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: _mot.text.trim().isEmpty || _occupe ? null : _ajouter,
                icon: const Icon(Icons.add),
                label: const Text('Ajouter'),
              ),
            ),
          ),
  );

  List<Widget> _champs() => [
    BlocChamps(
      children: [ChoixMotGrammaire(sujet: _sujet, choisir: _choisirType)],
    ),
    const SizedBox(height: 14),
    if (_mots.isNotEmpty && !(_sujet && _ressembleASujet)) ...[
      CadreFiche(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(padding: EdgeInsets.only(left: 6), child: TitreSection('La phrase')),
              Wrap(
                children: [
                  for (final (i, m) in _mots.indexed)
                    _MotATouche(mot: m, choisi: _estChoisi(i), toucher: () => _toucher(i)),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 14),
    ],
    BlocChamps(
      children: [
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey('champ-mot'),
          controller: _mot,
          style: styleChamp,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: _sujet ? 'Sujet de grammaire' : 'Mot ou expression',
            hintText: _sujet
                ? 'present perfect ou past simple'
                : _mots.isEmpty
                ? null
                : 'Touchez un mot dans la phrase',
            helperText: _sujet ? 'Dix phrases à compléter.' : null,
            floatingLabelBehavior: FloatingLabelBehavior.always,
            errorText: _erreur,
            errorMaxLines: 3,
          ),
        ),
      ],
    ),
    const SizedBox(height: 14),
    CadreFiche(
      child: Column(
        children: [
          LigneReglage(libelle: 'Cours', valeur: _choisi!.nom, appui: _cours!.length > 1 ? _choisirCours : null),
          const Divider(height: 1, color: CouleursStrata.filetLeger),
          LigneReglage(libelle: 'Module', valeur: _module?.nom ?? _nouveau, appui: _choisirModule),
        ],
      ),
    ),
  ];

  bool _estChoisi(int i) => switch (_choisis) {
    final c? => i >= c.debut && i <= c.fin,
    null => false,
  };

  Widget _sansCours() => Padding(
    padding: const EdgeInsets.all(16),
    child: Align(
      alignment: Alignment.topCenter,
      child: CadreFiche(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 28, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.translate, size: 36, color: CouleursStrata.marine),
              const SizedBox(height: 10),
              const Text(
                'Aucun cours de langue',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
              ),
              const SizedBox(height: 4),
              const Text(
                'Pour y ajouter des mots, choisissez la langue apprise d’un de vos cours.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: CouleursStrata.texte),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: widget.ouvrirCours,
                icon: const Icon(Icons.school_outlined),
                label: const Text('Cours'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Un mot de la phrase, à toucher : en gras sur marine une fois choisi.
class _MotATouche extends StatelessWidget {
  const _MotATouche({required this.mot, required this.choisi, required this.toucher});
  final String mot;
  final bool choisi;
  final VoidCallback toucher;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: choisi,
    label: mot,
    excludeSemantics: true,
    onTap: toucher,
    child: InkWell(
      onTap: toucher,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(color: choisi ? CouleursStrata.marine : null, borderRadius: BorderRadius.circular(8)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              mot,
              style: TextStyle(
                fontSize: 18,
                fontWeight: choisi ? FontWeight.w700 : FontWeight.w400,
                color: choisi ? CouleursStrata.blanc : CouleursStrata.texte,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
