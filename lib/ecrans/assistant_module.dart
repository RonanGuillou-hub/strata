part of 'fiche_module.dart';

/// Assistant de création d'un module (US-24 ; maquette de l'écran Module, variante B, états B1 à B7) : la première
/// préparation d'un module, une question par écran, en quatre étapes : 1 nom, 2 ressources, 3 génération,
/// 4 vérification. Il reprend les composants de la fiche (encart des ressources, avancement et erreur de la
/// génération, barre d'action fixée en bas). Rouvrir un module ouvre toujours sa fiche (CA-7).
///
/// Fermer (croix) : à l'étape 1, rien n'est créé (CA-10) ; à l'étape 2, retour à la liste ; ensuite, la fiche du
/// module (CA-6). Le retour d'Android revient à l'étape précédente (CA-8) ; pendant la génération et à l'étape 4,
/// il n'y a plus d'étape précédente utile (les ressources sont figées) : il mène à la fiche, comme la croix.
class EcranAssistantModule extends StatefulWidget {
  const EcranAssistantModule({
    super.key,
    required this.coursId,
    required this.depotModules,
    required this.depotRessources,
    this.choisir = choisirAvecAndroid,
    this.lire = lireEnArrierePlan,
    this.generateur,
    this.parametres,
  });

  final int coursId;
  final DepotModules depotModules;
  final DepotRessources depotRessources;
  final ChoisirFichier choisir;
  final LireFichier lire;
  final Generateur? generateur;

  /// Ouvre Paramètres ; se termine au retour à l'assistant (US-40 CA-3).
  final Future<void> Function()? parametres;

  @override
  State<EcranAssistantModule> createState() => _EtatAssistant();
}

/// Ce que rend l'assistant quand il se ferme sur la fiche du module : le module, et le bandeau à y montrer.
typedef SortieAssistant = ({Module module, String? annonce});

const _titresEtapes = ['Nom du module', 'Ajout des documents', 'Génération des cartes', 'Vérification des cartes'];

class _EtatAssistant extends State<EcranAssistantModule> with _GestionRessources {
  int _etape = 1;

  /// Le module, créé par « Suivant » à l'étape 1 (CA-9) ; null avant.
  Module? _module;
  final _nom = TextEditingController();
  String? _erreurNom;
  bool _enCours = false;
  int _plafond = 0;

  /// Le cours du module, lu à l'ouverture : dans un cours de langue, l'étape 1 demande aussi le contenu (US-97 CA-1).
  Cours? _cours;
  var _contenu = ContenuModule.mots;

  /// « En différé » choisi à l'étape 3 (US-84 CA-1), le dernier choix retenu au départ.
  bool _differee = false;

  EtatGeneration? _generation;
  ValueListenable<EtatGeneration?>? _suivi;
  bool get _enGeneration => _generation is GenerationEnCours;

  @override
  int get _idModule => _module!.id;
  @override
  String get _nomModule => _module!.nom;
  @override
  Generateur? get _generateurPhotos => widget.generateur;
  @override
  Future<void> Function()? get _versParametres => widget.parametres;
  @override
  DepotRessources get _depotRessources => widget.depotRessources;
  @override
  ChoisirFichier get _choisir => widget.choisir;
  @override
  LireFichier get _lire => widget.lire;
  @override
  bool get _modifiable => _etape == 2 && !_enGeneration;

  @override
  Future<void> _charger() async {
    if (_module == null) return;
    final modules = await widget.depotModules.lister(widget.coursId);
    await _chargerRessources();
    if (mounted) setState(() => _module = modules.firstWhere((m) => m.id == _module!.id));
  }

  /// Une clé d'accès est-elle enregistrée ? null tant que ce n'est pas lu ; sans clé, l'étape 3 la demande (US-40).
  bool? _cle;

  @override
  void initState() {
    super.initState();
    _lireCle();
    DepotCours(widget.depotModules.base).lire(widget.coursId).then((c) {
      if (mounted) setState(() => _cours = c);
    });
  }

  Future<void> _lireCle() async {
    final cle = await widget.generateur?.aUneCle();
    if (mounted) setState(() => _cle = cle);
  }

  /// « Saisir » : Paramètres, puis, au retour, la clé relue ; l'assistant reste à l'étape 3 (US-40 CA-3).
  Future<void> _saisirCle() async {
    await widget.parametres?.call();
    await _lireCle();
  }

  @override
  void dispose() {
    _suivi?.removeListener(_surGeneration);
    _nom.dispose();
    super.dispose();
  }

  // ----------------------------------------------------------------------------------------------- étapes

  /// Étape 1 : « Suivant » crée le module à la fin du cours, en préparation (CA-9) ; revenu à cette étape, il le
  /// renomme si le nom a changé, sans en créer un second.
  Future<void> _validerNom() async {
    if (_enCours) return;
    final nom = _nom.text.trim();
    if (nom.isEmpty) {
      setState(() => _erreurNom = 'Le nom du module est obligatoire.');
      return;
    }
    setState(() => _enCours = true);
    try {
      final module = _module;
      final cours = await DepotCours(widget.depotModules.base).lire(widget.coursId);
      final documents = cours.deLangue && _contenu == ContenuModule.documents;
      if (module == null) {
        _module = await widget.depotModules.creer(coursId: widget.coursId, nom: nom, documents: documents);
        _suivi = widget.generateur?.suivre(_module!.id)?..addListener(_surGeneration);
      } else if (nom != module.nom) {
        await widget.depotModules.renommer(module.id, nom);
      }
      if (module != null && module.contenuModifiable && module.documents != documents) {
        await widget.depotModules.reglerContenu(module.id, documents: documents);
      }
      await _charger();
      // Un module de mots d'un cours de langue : l'étape 2 est l'écran « Mots » (US-50 CA-2, US-49 CA-7), qui remplace l'assistant ;
      // son « Générer » lance la génération des mots (US-51), suivie sur la ligne du module.
      if (_module!.deMots && mounted) {
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => EcranMots(
              moduleId: _module!.id,
              nomModule: _module!.nom,
              nomCours: cours.nom,
              langue: nomLangue(cours.langueApprise!),
              depot: DepotMots(widget.depotModules.base),
              generateur: widget.generateur,
            ),
          ),
        );
        return;
      }
      if (mounted) setState(() => _etape = 2);
    } on NomDejaPris catch (refus) {
      if (mounted) {
        setState(
          () => _erreurNom = refus.archive
              ? 'Un module archivé porte déjà ce nom : réactivez-le.'
              : 'Un module porte déjà ce nom dans ce cours.',
        );
      }
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  Future<void> _versGeneration() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    _plafond = await plafondDuModule(widget.depotModules.base, _module!.id); // celui du cours (US-61 CA-6)
    final generateur = widget.generateur;
    _differee =
        generateur != null &&
        generateur.differePropose &&
        await DepotParametres(widget.depotModules.base).generationDifferee();
    if (mounted) setState(() => _etape = 3);
  }

  /// Fin de la génération (CA-4) : étape 4, avec le bandeau du résultat ; arrêtée : retour à l'étape 2 (RG-53).
  void _surGeneration() {
    if (!mounted) return;
    final etat = _suivi!.value;
    setState(() => _generation = etat);
    switch (etat) {
      case GenerationTerminee(:final annonce):
        widget.generateur!.oublier(_module!.id);
        _charger().then((_) {
          if (!mounted) return;
          setState(() => _etape = 4);
          signaler(context, annonce);
        });
      case GenerationArreteeEtat():
        widget.generateur!.oublier(_module!.id);
        setState(() => _etape = 2);
        signaler(context, 'Génération arrêtée');
      default:
    }
  }

  Future<void> _generer() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final generateur = widget.generateur!;
    if (generateur.differePropose) {
      await DepotParametres(widget.depotModules.base).reglerGenerationDifferee(differee: _differee);
    }
    if (!_differee) {
      generateur.lancer(_module!.id);
      return;
    }
    // En différé (US-84) : une fois le lot envoyé, la fiche du module montre l'attente et « Annuler » ; un envoi
    // refusé reste ici, avec son erreur.
    await generateur.lancerEnDiffere(_module!.id);
    if (mounted && generateur.suivre(_module!.id).value is GenerationEnAttente) _versFiche();
  }

  /// « Commencer » (CA-4) : la vérification, avec la jauge « Étape 4 sur 4 » ; une fois le module validé (US-10),
  /// l'assistant se ferme sur la fiche du module (CA-5).
  Future<void> _verifier() async {
    final module = _module!;
    final cours = await DepotCours(widget.depotModules.base).lire(widget.coursId);
    if (!mounted) return;
    final actives = await Navigator.of(context).push(
      MaterialPageRoute<int>(
        builder: (_) => EcranVerification(
          moduleId: module.id,
          nomModule: module.nom,
          depot: DepotVerification(widget.depotModules.base),
          etapeAssistant: 4,
          nomCours: cours.nom,
          ajouterMot: ajouterMotDuCours(cours, widget.depotModules),
        ),
      ),
    );
    if (!mounted) return;
    if (actives != null) {
      _versFiche(
        annonce: actives == 0
            ? 'Module validé, sans carte'
            : 'Module validé : $actives ${actives > 1 ? 'cartes actives' : 'carte active'}',
      );
    } else {
      await _charger();
    }
  }

  /// Ferme l'assistant (croix, « Plus tard ») : rien de créé à l'étape 1, la liste à l'étape 2, la fiche ensuite.
  void _fermer() {
    if (_etape <= 2 || _module == null) {
      Navigator.of(context).pop();
    } else {
      _versFiche();
    }
  }

  /// Ferme l'assistant en passant la main à la fiche du module, que la liste ouvre aussitôt (CA-5, CA-6).
  void _versFiche({String? annonce}) {
    // La fiche prend le relais de la génération en cours (CA-6) : l'assistant cesse de la suivre tout de suite,
    // sans attendre la fin de la transition, pour ne pas lui en voler la fin.
    _suivi?.removeListener(_surGeneration);
    _suivi = null;
    Navigator.of(context).pop((module: _module!, annonce: annonce));
  }

  /// Retour d'Android (CA-8) : l'étape précédente, ou la sortie à l'étape 1.
  void _retour() {
    if (_etape == 1) {
      Navigator.of(context).pop();
    } else if (_etape == 4 || _enGeneration) {
      _versFiche();
    } else {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      setState(() {
        if (_etape == 2) _nom.text = _module!.nom;
        _etape--;
      });
    }
  }

  // ------------------------------------------------------------------------------------------------ écran

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (sorti, _) {
      if (!sorti) _retour();
    },
    child: Scaffold(
      backgroundColor: CouleursStrata.grisClair,
      appBar: AppBar(
        leading: IconButton(tooltip: 'Fermer l’assistant', icon: const Icon(Icons.close), onPressed: _fermer),
        title: const Text('Préparer le module'),
        actions: const [BoutonSignaler()],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          JaugeAssistant(etape: _etape, titre: _titresEtapes[_etape - 1]),
          Expanded(
            child: ListView(
              key: ValueKey('etape-$_etape'),
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
              children: switch (_etape) {
                1 => _etapeNom(),
                2 => _etapeRessources(),
                3 => _etapeGeneration(),
                _ => _etapeVerification(),
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: _barre(),
    ),
  );

  Widget _question(String texte, {String? aide}) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(texte, style: Theme.of(context).textTheme.titleLarge?.copyWith(color: CouleursStrata.marine)),
        if (aide != null) ...[
          const SizedBox(height: 6),
          Text(aide, style: TextStyle(fontSize: 15, color: CouleursStrata.texte)),
        ],
      ],
    ),
  );

  /// B1 : le nom, curseur dans le champ, clavier ouvert ; sa touche passe à l'étape 2 (CA-1, CA-9). Dans un cours de
  /// langue, le contenu dessous (US-97 CA-1).
  List<Widget> _etapeNom() => [
    _question('Comment s’appelle ce module ?', aide: 'Par exemple le titre du chapitre du cours.'),
    BlocChamps(
      children: [
        TextField(
          key: const ValueKey('nom-module'),
          controller: _nom,
          style: styleChamp,
          autofocus: true,
          enabled: !_enCours,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          onSubmitted: (_) => _validerNom(),
          onChanged: (_) => setState(() => _erreurNom = null),
          decoration: InputDecoration(labelText: 'Nom du module', errorText: _erreurNom, errorMaxLines: 2),
        ),
      ],
    ),
    if (_cours?.deLangue ?? false) ...[
      const SizedBox(height: 20),
      const TitreSection('Que contient-il ?'),
      CadresContenu(
        choisi: _contenu,
        choisir: _enCours || _contenuFixe
            ? null
            : (c) {
                FocusScope.of(context).unfocus(); // le clavier fermé, « Suivant » se voit
                setState(() => _contenu = c);
              },
      ),
      if (_contenuFixe)
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
          child: Text(
            'Fixé : le module a déjà un document.',
            style: TextStyle(fontSize: 15, color: CouleursStrata.texte),
          ),
        ),
    ],
  ];

  /// Revenu à l'étape 1 avec un document : le contenu ne change plus (US-97 CA-1).
  bool get _contenuFixe => _module != null && (_ressources?.isNotEmpty ?? false);

  /// B2 et B3 : l'encart des ressources de la fiche (CA-2).
  List<Widget> _etapeRessources() => [
    _question('Quels documents pour ce module ?', aide: 'Le cours à réviser : Strata en tire les cartes.'),
    const TitreSection('Documents'),
    _listeRessources(),
  ];

  /// B4 à B6 : la page sert de confirmation (pas de fenêtre en plus), puis l'avancement, ou l'erreur (CA-3).
  List<Widget> _etapeGeneration() {
    final ressources = _ressources ?? const <Ressource>[];
    final nbRessources = ressources.length == 1 ? '1 document' : '${ressources.length} documents';
    if (_generation case final GenerationEnCours etat) {
      return [
        _Avancement(
          etat: etat,
          sections: _nbSections,
          ecoule: () => widget.generateur?.ecoule(_idModule) ?? Duration.zero,
          aide: _Avancement.aideAssistant,
        ),
      ];
    }
    return [
      if (_generation case final GenerationEchoueeEtat erreur) ...[
        _ErreurGeneration(
          message: erreur.message,
          parametres: erreur.versParametres ? widget.parametres : null,
          fermer: () => widget.generateur!.oublier(_module!.id),
        ),
        const SizedBox(height: 20),
      ],
      _question('Générer les cartes ?'),
      if (_cle == false) ...[
        _CadreCle(saisir: widget.parametres == null ? null : _saisirCle),
        const SizedBox(height: 16),
      ],
      CadreFiche(
        child: Padding(
          key: const ValueKey('recapitulatif'),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lock_outline, color: CouleursStrata.marine),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Après la génération, les documents de ce module ne pourront plus changer.',
                      style: TextStyle(fontSize: 15, color: CouleursStrata.texte),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (widget.generateur?.differePropose ?? false) ...[
                ChoixDiffere(differee: _differee, choisir: (choix) => setState(() => _differee = choix)),
                const SizedBox(height: 12),
              ],
              Text(
                '$nbRessources, ${_sections(_nbSections)} · $_plafond cartes au plus · ${ChoixDiffere.delai(_differee)}',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
              ),
            ],
          ),
        ),
      ),
    ];
  }

  /// B7 : le nombre de cartes à vérifier, puis « Commencer » (CA-4).
  List<Widget> _etapeVerification() {
    final n = _module?.nbCartes ?? 0;
    return [
      _question(
        n == 1 ? '1 carte à vérifier' : '$n cartes à vérifier',
        aide:
            'Lisez chaque carte et acceptez-la ou rejetez-la : seules les cartes acceptées entreront en révision. '
            'Vous validerez le module à la fin.',
      ),
    ];
  }

  Widget? _barre() {
    Widget plein(String libelle, IconData icone, VoidCallback? action) => FilledButton.icon(
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
      onPressed: action,
      icon: Icon(icone),
      label: Text(libelle),
    );
    Widget contour(String libelle, IconData icone, VoidCallback? action) => OutlinedButton.icon(
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
      onPressed: action,
      icon: Icon(icone),
      label: Text(libelle),
    );
    Widget deux(Widget gauche, Widget droite) => DecoratedBox(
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
              Expanded(child: gauche),
              const SizedBox(width: 12),
              Expanded(child: droite),
            ],
          ),
        ),
      ),
    );
    return switch (_etape) {
      1 => BarreUneAction(bouton: plein('Suivant', Icons.arrow_forward, _enCours ? null : _validerNom)),
      2 => deux(
        contour('Plus tard', Icons.schedule, _fermer),
        plein(
          'Suivant',
          Icons.arrow_forward,
          (_ressources?.isNotEmpty ?? false) && _enLecture == null ? _versGeneration : null,
        ),
      ),
      3 when _enGeneration => BarreUneAction(
        bouton: contour('Arrêter', Icons.stop_circle_outlined, () => widget.generateur!.arreter(_module!.id)),
      ),
      3 => deux(
        contour('Retour', Icons.arrow_back, _retour),
        plein('Générer', Icons.auto_awesome, widget.generateur == null || _cle != true ? null : _generer),
      ),
      _ => deux(
        contour('Plus tard', Icons.schedule, _fermer),
        plein('Commencer', Icons.fact_check_outlined, _verifier),
      ),
    };
  }
}

/// Sans clé d'accès, à l'étape 3 : ce qu'il faut, et « Saisir », qui ouvre Paramètres (US-40 CA-2). Ambre plein et
/// texte marine : une chose à faire.
class _CadreCle extends StatelessWidget {
  const _CadreCle({required this.saisir});
  final VoidCallback? saisir;

  @override
  Widget build(BuildContext context) => CadreFiche(
    key: const ValueKey('cadre-cle-assistant'),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(color: CouleursStrata.ambre, shape: BoxShape.circle),
                child: Icon(Icons.key, size: 20, color: CouleursStrata.surAmbre),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Il faut une clé d’accès pour générer les cartes.',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Saisissez-la dans Paramètres, puis revenez ici : vos documents restent en place.',
                      style: TextStyle(fontSize: 15, color: CouleursStrata.texte),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (saisir != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(onPressed: saisir, icon: const Icon(Icons.key), label: const Text('Saisir')),
            ),
          ],
        ],
      ),
    ),
  );
}
