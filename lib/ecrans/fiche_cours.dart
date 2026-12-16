// Modifier un cours (US-25) : le volet du cours, ouvert par « ⋮ » sur l'onglet Cours, et la fiche du cours.
// Maquette de la fiche du cours, version 5 validée le 1/12/2026. Créer un cours sur la même fiche, puis enchaîner sur
// l'assistant d'ajout de module (US-38 ; maquette version 2 « A guidée », validée le 3/12/2026). Section « Langue »
// d'un cours de langue (US-49 ; maquette d'US-50 version 4, validée le 9/12/2026, écrans E2, E3, R1, R2).
import 'navigation.dart';

import 'package:material_ui/material_ui.dart';

import '../configuration.dart'
    show
        cartesParJourMax,
        cartesParJourMin,
        cartesParJourPas,
        cartesPourFiabilite,
        motsParJourMax,
        motsParJourMin,
        plafondCartesMax,
        plafondCartesMin;
import '../donnees/cle_acces.dart' show Fournisseur;
import '../donnees/depot_cours.dart';
import '../donnees/depot_modules.dart';
import '../donnees/langues.dart';
import '../donnees/voix.dart';
import '../donnees/echelle_mot.dart' show RythmeMots;
import '../donnees/modeles_ia.dart';
import '../regles/charge_prevue.dart';
import '../donnees/valeurs_depart.dart' show typesDeDepart;
import 'archivage.dart';
import 'composants_fiche.dart';
import 'fiche_module.dart' show dateEnClair;
import 'notification.dart';
import '../theme/couleurs_strata.dart';
import '../theme/theme_strata.dart';
import 'types_cartes.dart';
import 'volet.dart';
import 'signalement.dart';

/// Le volet du cours (US-25 CA-1) : le nom du cours en titre, « Modifier » et « Archiver » (US-36 CA-1, grisé
/// « Bientôt » sans [archiver]) ; pour un cours [archive], « Réactiver » seul (US-36 CA-3). Un cours de langue
/// commence par « Ajouter des mots », [ajouterMots] disant dans quel module ils iront (US-50 CA-1).
Future<ActionVolet?> ouvrirVoletCours(
  BuildContext context,
  Cours cours, {
  bool archiver = true,
  bool archive = false,
  bool partager = false,
  String? ajouterMots,
}) => showModalBottomSheet<ActionVolet>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  backgroundColor: Colors.white,
  builder: (contexte) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TeteVolet(cours.nom),
          if (archive)
            choixReactiver(contexte, 'Le remettre dans l’onglet Cours, avec ses modules et ses cartes.')
          else ...[
            // En tête du volet (US-86 CA-1, maquette).
            if (partager)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ChoixVolet(
                  icone: Icons.share_outlined,
                  libelle: 'Partager le cours',
                  explication:
                      'Un fichier à envoyer à un autre Strata : les modules et leurs cartes vérifiées, sans le '
                      'texte des cours.',
                  choisir: () => Navigator.of(contexte).pop(ActionVolet.partager),
                ),
              ),
            if (ajouterMots != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ChoixVolet(
                  icone: Icons.translate,
                  libelle: 'Ajouter des mots',
                  explication: ajouterMots,
                  choisir: () => Navigator.of(contexte).pop(ActionVolet.ajouterMots),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: ChoixVolet(
                icone: Icons.edit_outlined,
                libelle: 'Modifier',
                explication: 'Le nom, la description et l’origine du cours.',
                choisir: () => Navigator.of(contexte).pop(ActionVolet.modifier),
              ),
            ),
            if (archiver)
              choixArchiver(contexte, 'Le ranger, sans perdre ses cartes ni ses séances.')
            else
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: ChoixVolet(
                  icone: Icons.inventory_2_outlined,
                  libelle: 'Archiver',
                  explication: 'Le ranger, sans perdre ses cartes ni ses séances.',
                  choisir: null,
                  fin: MentionBientot(),
                ),
              ),
          ],
        ],
      ),
    ),
  ),
);

/// La fiche du cours (US-25 CA-2 à CA-6) : nom, description et origine directement modifiables ; le bloc
/// « Informations » ; en bas, le nombre de modules (US-38 CA-6) ou « Ajouter module » (CA-4), ou « Annuler » et
/// « Enregistrer » dès qu'un champ change. Sans [cours], c'est « Nouveau cours » (US-38 CA-1) : enregistré, le cours
/// est créé et la fiche reste ouverte, devenue la sienne (CA-3). Elle se ferme en renvoyant true si le cours a été
/// créé ou modifié.
class EcranFicheCours extends StatefulWidget {
  const EcranFicheCours({
    super.key,
    this.cours,
    required this.depotCours,
    required this.depotModules,
    this.ouvrirModules,
    this.ajouterModule,
    this.fournisseur,
  });

  /// Le cours à modifier ; null pour un nouveau cours.
  final Cours? cours;
  final DepotCours depotCours;
  final DepotModules depotModules;

  /// « Modules » : la liste des modules du cours (US-29), qui existe déjà. Absent quand la fiche s'ouvre depuis
  /// la fiche d'un module (US-25 CA-7) : pas de bouton, le retour ramène au module.
  final Future<void> Function(Cours)? ouvrirModules;

  /// « Ajouter module » d'un cours sans module : l'assistant d'ajout de module (US-38 CA-4) ; absent, comme
  /// [ouvrirModules], quand la fiche s'ouvre depuis un module.
  final Future<void> Function(Cours)? ajouterModule;

  /// Le fournisseur de la clé d'accès, pour nommer les modèles du volet « Modèle » (US-49 CA-4) ; sans lui, ou
  /// sans clé, le volet ne dit que les gammes.
  final Future<Fournisseur?> Function()? fournisseur;

  @override
  State<EcranFicheCours> createState() => _EtatFicheCours();
}

class _EtatFicheCours extends State<EcranFicheCours> {
  /// Le cours enregistré ; null tant qu'un nouveau cours ne l'est pas.
  late Cours? _cours = widget.cours;
  List<Module>? _modules;
  late final _nom = TextEditingController(text: _cours?.nom ?? '');
  late final _description = TextEditingController(text: _cours?.description ?? '');
  late final _origine = TextEditingController(text: _cours?.origine ?? '');
  String? _erreurNom;
  var _enregistrement = false;
  var _modifieUneFois = false;

  @override
  void initState() {
    super.initState();
    for (final c in [_nom, _description, _origine]) {
      c.addListener(() => setState(() {}));
    }
    _charger();
    widget.depotCours.plafondParametres().then((p) {
      if (mounted) setState(() => _plafondParametres = p);
    });
    widget.depotCours.rythmeParametres().then((r) {
      if (mounted) setState(() => _rythmeParametres = r);
    });
  }

  /// Le plafond de Paramètres, valeur de départ des cartes par module d'un cours de ressources (US-61 CA-5).
  int? _plafondParametres;

  /// Le rythme des mots de Paramètres, nommé dans le volet du rythme (US-59 CA-2).
  var _rythmeParametres = RythmeMots.normal;

  @override
  void dispose() {
    _nom.dispose();
    _description.dispose();
    _origine.dispose();
    super.dispose();
  }

  Fournisseur? _fournisseur;

  Future<void> _charger() async {
    if (_cours == null) return;
    final cours = await widget.depotCours.lire(_cours!.id);
    final modules = await widget.depotModules.lister(cours.id);
    final fournisseur = await widget.fournisseur?.call();
    if (mounted) {
      setState(() {
        _cours = cours;
        _modules = modules;
        _fournisseur = fournisseur;
      });
      await _verifierVoix();
    }
  }

  /// Les langues dont le téléphone n'a pas la voix : « Écouter » y est absent, la fiche le dit (US-52 CA-3).
  final _sansVoix = <String>{};

  Future<void> _verifierVoix() async {
    final langue = _reglages.langueApprise;
    if (langue == null) return;
    final absente = await const Voix().disponible(langue) == false;
    if (mounted && absente != _sansVoix.contains(langue)) {
      setState(() => absente ? _sansVoix.add(langue) : _sansVoix.remove(langue));
    }
  }

  // ------------------------------------------------------------------------------- type et langue (US-49)

  /// Les réglages d'un nouveau cours, gardés jusqu'à sa création (CA-6).
  var _brouillon = const Cours(id: 0, nom: '');

  /// Les réglages affichés : ceux du cours, ou ceux du nouveau cours.
  Cours get _reglages => _cours ?? _brouillon;

  /// Applique un réglage choisi dans un volet (CA-6, règle des champs) : enregistré aussitôt et dit par la
  /// notification avec « Annuler », qui remet les réglages d'avant ; sur un nouveau cours, gardé pour sa création.
  Future<void> _regler(Cours suivant, String? message) async {
    final avant = _cours;
    if (avant == null) {
      setState(() => _brouillon = suivant);
      await _verifierVoix();
      return;
    }
    final cours = await widget.depotCours.enregistrerReglages(avant.id, suivant);
    if (!mounted) return;
    setState(() {
      _cours = cours;
      _modifieUneFois = true;
    });
    if (suivant.langueApprise != avant.langueApprise) _verifierVoix();
    // Un nombre (« − N + ») est enregistré à chaque appui, sans notification (règle des champs).
    if (message == null) return;
    _signalerAvecAnnuler(message, avant);
  }

  /// La notification d'un réglage, avec « Annuler », qui remet les réglages [avant].
  void _signalerAvecAnnuler(String message, Cours avant) {
    signaler(
      context,
      message,
      action: ActionNotification(
        libelle: 'Annuler',
        icone: Icons.undo,
        faire: () async {
          final remis = await widget.depotCours.enregistrerReglages(avant.id, avant);
          if (mounted) setState(() => _cours = remis);
        },
      ),
    );
  }

  /// Le type ne change plus dès que le cours a un module (CA-2).
  bool get _typeFixe => (_modules ?? const []).isNotEmpty;

  Future<void> _choisirType() async {
    final r = _reglages;
    final c = await ouvrirVoletChoix<bool>(
      context,
      titre: 'Type de cours',
      actuel: r.deLangue,
      choix: const [
        Choix(false, 'Ressources', explication: 'Vos documents deviennent des cartes.'),
        Choix(true, 'Langue', explication: 'Vos mots deviennent des cartes.'),
      ],
    );
    if (c == null || c.valeur == r.deLangue) return;
    await _regler(r.avecLangueApprise(c.valeur ? languesApprises.first.code : null), 'Type : ${c.libelle}.');
  }

  Future<void> _choisirLangueApprise() async {
    final r = _reglages;
    final c = await ouvrirVoletChoix<String?>(
      context,
      titre: 'Langue apprise',
      actuel: r.langueApprise,
      choix: [for (final l in languesApprises) Choix(l.code, l.nom)],
    );
    if (c == null || c.valeur == r.langueApprise) return;
    await _regler(r.avecLangueApprise(c.valeur), 'Langue apprise : ${c.libelle}.');
  }

  Future<void> _choisirLangueApprenant() async {
    final r = _reglages;
    final c = await ouvrirVoletChoix<String>(
      context,
      titre: 'Votre langue',
      actuel: r.langueApprenant,
      choix: [for (final l in languesApprenant(apprise: r.langueApprise)) Choix(l.code, l.nom)],
    );
    if (c == null || c.valeur == r.langueApprenant) return;
    await _regler(r.copie(langueApprenant: c.valeur), 'Votre langue : ${c.libelle}, pour les prochaines cartes.');
  }

  Future<void> _choisirNiveau() async {
    final r = _reglages;
    final c = await ouvrirVoletChoix<String>(
      context,
      titre: 'Niveau',
      actuel: r.niveau,
      choix: [for (final n in niveaux) Choix(n.code, n.code, explication: n.description)],
    );
    if (c == null || c.valeur == r.niveau) return;
    await _regler(r.copie(niveau: c.valeur), 'Niveau : ${c.valeur}, pour les prochaines cartes.');
  }

  Future<void> _choisirModele() async {
    final r = _reglages;
    final modeles = _fournisseur == null ? null : modelesProposes[_fournisseur]!;
    final c = await ouvrirVoletChoix<GammeModele?>(
      context,
      titre: 'Qualité',
      actuel: r.modele,
      choix: [
        const Choix(null, 'Comme dans Paramètres', explication: 'Le modèle choisi dans Paramètres.'),
        for (final g in GammeModele.values)
          Choix(
            g,
            g.libelle,
            explication: [
              ?modeles?[g.index].nom,
              // Un cours de langue : le modèle équilibré est conseillé (CA-5).
              if (g == GammeModele.equilibre && r.deLangue) 'Suffit pour des mots',
            ].join(' · ').emptyToNull,
          ),
      ],
    );
    if (c == null || c.valeur == r.modele) return;
    await _regler(
      r.copie(modele: () => c.valeur),
      'Qualité : ${_texteModele(c.valeur)}, pour les prochaines générations.',
    );
  }

  // ------------------------------------------------------------------------ déblocage et taille (US-61)

  static String _texteSeuil(int seuil) => seuil == 0 ? 'Dès les cartes acceptées' : 'À $seuil %';

  Future<void> _choisirSeuil() async {
    final r = _reglages;
    final c = await ouvrirVoletChoix<int>(
      context,
      titre: 'Passer au module suivant',
      actuel: r.seuilDeblocageDuCours,
      choix: const [
        Choix(0, 'Dès les cartes acceptées', explication: 'Le module suivant s’ouvre sans attendre.'),
        Choix(30, 'À 30 % retenu', explication: 'Pour avancer vite.'),
        Choix(50, 'À 50 % retenu', explication: 'Le réglage habituel.'),
        Choix(70, 'À 70 % retenu', explication: 'Pour bien retenir avant d’avancer.'),
      ],
    );
    if (c == null || c.valeur == r.seuilDeblocageDuCours) return;
    await _regler(
      r.copie(seuilChoisi: () => c.valeur),
      'Module suivant : ${c.valeur == 0 ? 'dès les cartes acceptées' : 'à ${c.valeur} % retenu'}.',
    );
  }

  /// « Rythme des mots » d'un cours de langue (US-59 CA-2) : celui des Paramètres, ou le sien, comme le modèle.
  Future<void> _choisirRythme() async {
    final r = _reglages;
    final c = await ouvrirVoletChoix<RythmeMots?>(
      context,
      titre: 'Passer à la carte suivante d’un mot',
      actuel: r.rythmeMots,
      choix: [
        Choix(null, 'Comme dans Paramètres', explication: '${_rythmeParametres.libelle} en ce moment.'),
        for (final rythme in RythmeMots.values) Choix(rythme, rythme.libelle, explication: rythme.explication),
      ],
    );
    if (c == null || c.valeur == r.rythmeMots) return;
    await _regler(r.copie(rythmeMots: () => c.valeur), 'Rythme des mots : ${_texteRythme(c.valeur)}.');
  }

  String _texteRythme(RythmeMots? rythme) => rythme == null ? 'Comme dans Paramètres' : rythme.libelle;

  // ------------------------------------------------------------------------------- types de cartes (US-57)

  /// « Types de cartes » (US-57 CA-1) : un volet à cases, chaque case enregistrée aussitôt, la notification donnée à
  /// la fermeture du volet, avec « Annuler » qui remet les types d'avant (règle des champs).
  Future<void> _choisirTypes() async {
    final avant = _reglages;
    await ouvrirVoletTypes(
      context,
      coches: avant.typesCarte,
      auChangement: (codes) =>
          _regler(_reglages.copie(typesChoisis: () => codes.join() == typesDeDepart.join() ? null : codes), null),
      alternes: avant.alternerTypes,
      auAlterner: (oui) => _regler(_reglages.copie(alternerTypes: oui), null),
    );
    if (!mounted || _cours == null) return;
    final apres = _reglages;
    if (apres.typesCarte.join() == avant.typesCarte.join() && apres.alternerTypes == avant.alternerTypes) return;
    _signalerAvecAnnuler('Types de cartes : ${_texteTypes(apres)}, pour les prochaines cartes.', avant);
  }

  String _texteTypes(Cours r) => '${texteTypes(r.typesCarte)}${r.alternerTypes ? ', alternés' : ''}';

  String _texteModele(GammeModele? gamme) => gamme == null ? 'Comme dans Paramètres' : gamme.libelle;

  /// La ligne « Type », dans sa section sous les champs à taper, comme « Langue » (CA-1, CA-2) : entre le nom et la
  /// description, une ligne verrouillée se lisait mal (remarque de l'utilisateur, 9/12).
  Widget _ligneType() => CadreReglages(
    key: const ValueKey('type'),
    lignes: [
      LigneReglage(
        libelle: 'Type',
        valeur: _reglages.deLangue ? 'Langue' : 'Ressources',
        appui: _typeFixe ? null : _choisirType,
        aide: _typeFixe ? 'Fixé : le cours a déjà des modules.' : null,
      ),
    ],
  );

  List<Widget> _lignesLangue(Cours r) => [
    LigneReglage(
      libelle: 'Langue apprise',
      valeur: nomLangue(r.langueApprise!),
      appui: _choisirLangueApprise,
      aide: _sansVoix.contains(r.langueApprise)
          ? 'Pas de voix pour cette langue sur ce téléphone : « Écouter » n’apparaît pas. Pour l’installer : Paramètres '
                'd’Android, cherchez « synthèse vocale ».'
          : null,
    ),
    LigneReglage(libelle: 'Votre langue', valeur: nomLangue(r.langueApprenant), appui: _choisirLangueApprenant),
    LigneReglage(libelle: 'Niveau', valeur: r.niveau, appui: _choisirNiveau),
  ];

  /// Comment on avance dans le cours : le rythme des mots (US-59) et le passage au module suivant (US-61).
  List<Widget> _lignesApprentissage(Cours r) => [
    if (r.deLangue) ...[
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LigneNombre(
            libelle: 'Cartes par jour',
            aide: 'La taille habituelle de la série du jour.',
            valeur: r.cartesParJour,
            min: cartesParJourMin,
            max: cartesParJourMax,
            pas: cartesParJourPas,
            auChangement: (n) => _regler(r.copie(cartesChoisies: n), null),
          ),
          LigneNombre(
            libelle: 'Mots nouveaux par jour, au moins',
            aide: 'Même quand les cartes à revoir sont nombreuses.',
            valeur: r.motsParJour,
            min: motsParJourMin,
            max: motsParJourMax,
            auChangement: (n) => _regler(r.copie(motsChoisis: n), null),
          ),
          _EncadreCharge(ChargePrevue(cartesParJour: r.cartesParJour, motsParJour: r.motsParJour)),
        ],
      ),
      LigneReglage(libelle: 'Rythme des mots', valeur: _texteRythme(r.rythmeMots), appui: _choisirRythme),
    ],
    LigneReglage(
      libelle: 'Passer au module suivant',
      valeur: _texteSeuil(r.seuilDeblocageDuCours),
      appui: _choisirSeuil,
    ),
  ];

  /// La création des cartes par l'IA : types (US-57), modèle (US-39) et nombre de cartes (US-61).
  List<Widget> _lignesCreation(Cours r) => [
    if (r.deLangue) LigneReglage(libelle: 'Types de cartes', valeur: _texteTypes(r), appui: _choisirTypes),
    LigneReglage(libelle: 'Qualité', valeur: _texteModele(r.modele), appui: _choisirModele),
    if (_plafondParametres case final p?)
      LigneNombre(
        libelle: 'Cartes au plus par module',
        valeur: r.plafondCartes(p),
        min: plafondCartesMin,
        max: plafondCartesMax,
        pas: 5,
        auChangement: (n) => _regler(r.copie(plafondChoisi: () => n), null),
      ),
  ];

  List<Widget> _champs() => [
    TextField(
      controller: _nom,
      style: styleChamp,
      // Nouveau cours : curseur dans le nom, clavier ouvert (US-38 CA-1) ; pas en modification (US-25 CA-2).
      autofocus: _nouveau,
      enabled: !_enregistrement,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.next,
      onChanged: (_) => setState(() => _erreurNom = null),
      decoration: InputDecoration(labelText: 'Nom du cours', errorText: _erreurNom, errorMaxLines: 2),
    ),
    const SizedBox(height: 16),
    TextField(
      controller: _description,
      style: styleChamp,
      enabled: !_enregistrement,
      textCapitalization: TextCapitalization.sentences,
      // Dernier champ d'un nouveau cours : la touche du clavier enregistre (ENF-05).
      textInputAction: _nouveau ? TextInputAction.done : TextInputAction.next,
      onSubmitted: _nouveau ? (_) => _enregistrer() : null,
      minLines: 1,
      maxLines: 4,
      decoration: const InputDecoration(labelText: 'Description (facultatif)'),
    ),
    // L'origine se remplit ensuite, sur la fiche : un nouveau cours reste court (US-63 CA-6).
    if (!_nouveau) ...[
      const SizedBox(height: 16),
      TextField(
        controller: _origine,
        style: styleChamp,
        enabled: !_enregistrement,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _enregistrer(),
        decoration: const InputDecoration(labelText: 'Origine (facultatif)', helperText: 'Organisme, site, livre…'),
      ),
    ],
  ];

  /// Un nouveau cours (US-38, US-63 CA-6) : le nom, la description, le type et la langue ; le reste a une valeur de
  /// départ, replié.
  List<Widget> _corpsNouveau() {
    final r = _reglages;
    return [
      BlocChamps(children: _champs()),
      const SizedBox(height: 20),
      const TitreSection('Type de cours'),
      _ligneType(),
      if (r.deLangue) ...[
        const SizedBox(height: 20),
        const TitreSection('Langue'),
        CadreReglages(lignes: _lignesLangue(r)),
      ],
      const SizedBox(height: 20),
      BlocRepliable(
        icone: Icons.tune,
        titre: 'Autres réglages',
        resume: 'Apprentissage, création des cartes',
        children: [
          LignesReglages(lignes: [..._lignesApprentissage(r), ..._lignesCreation(r)]),
        ],
      ),
    ];
  }

  /// La fiche d'un cours (US-63 CA-1, CA-2) : des blocs qui se replient tous, « Apprentissage » ouvert.
  List<Widget> _corpsCours(Cours cours) {
    final r = _reglages;
    final modules = _modules;
    final fiabilite = fiabiliteCours(modules ?? const []);
    return [
      if (!_typeFixe) ...[const TitreSection('Type de cours'), _ligneType(), const SizedBox(height: 20)],
      // Tous les blocs se replient (remarque de l'utilisateur, 10/12) ; celui-ci est ouvert à l'arrivée.
      BlocRepliable(
        icone: Icons.school_outlined,
        titre: 'Apprentissage',
        resume: r.deLangue ? 'Mots par jour, rythme, module suivant' : 'Module suivant',
        ouvert: true,
        children: [LignesReglages(key: const ValueKey('apprentissage'), lignes: _lignesApprentissage(r))],
      ),
      const SizedBox(height: 12),
      if (r.deLangue) ...[
        BlocRepliable(
          icone: Icons.translate,
          titre: 'Langue',
          resume: 'Langue apprise, votre langue, niveau',
          // Tant que le cours n'a pas de module, la langue reste à choisir.
          ouvert: modules != null && modules.isEmpty,
          children: [LignesReglages(lignes: _lignesLangue(r))],
        ),
        const SizedBox(height: 12),
      ],
      BlocRepliable(
        icone: Icons.edit_outlined,
        titre: 'Nom et description',
        resume: 'Nom, description, origine',
        ouvert: _erreurNom != null,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _champs()),
          ),
        ],
      ),
      const SizedBox(height: 12),
      BlocRepliable(
        icone: Icons.auto_awesome,
        titre: 'Intelligence artificielle',
        resume: r.deLangue ? 'Types de cartes, modèle, nombre de cartes' : 'Modèle, nombre de cartes',
        children: [LignesReglages(key: const ValueKey('creation'), lignes: _lignesCreation(r))],
      ),
      const SizedBox(height: 12),
      BlocRepliable(
        icone: Icons.info_outline,
        titre: 'Informations',
        resume: modules == null ? '' : _resumeInfos(modules),
        children: [
          LignesInfos(
            key: const ValueKey('informations'),
            lignes: [
              if (_typeFixe) ('Type de cours', valeurInfo(r.deLangue ? 'Langue' : 'Ressources')),
              if (modules != null) ...[
                ('Modules', valeurInfo(_texteModules(modules))),
                ('Cartes', valeurInfo(_texteCartes(modules))),
              ],
              // La fiabilité des cartes du cours (C2, US-19 CA-10).
              if (fiabilite case final f?)
                (
                  'Gardées à la vérification',
                  valeurInfo(
                    f.verifiees >= cartesPourFiabilite ? f.texte : '${f.verifiees} sur $cartesPourFiabilite à vérifier',
                  ),
                ),
              if (cours.creation case final date?) ('Créé le', valeurInfo(dateEnClair(date))),
            ],
          ),
        ],
      ),
      // Un cours sans module : l'encart dit le pas suivant, sans bouton à lui ; sa flèche montre « Ajouter module » en
      // bas (US-38 CA-4).
      if (modules != null && modules.isEmpty && widget.ajouterModule != null) ...[
        const SizedBox(height: 16),
        const _PremierModule(),
      ],
    ];
  }

  /// Un champ diffère de ce qui est enregistré (aux espaces près).
  bool get _modifie =>
      _nom.text.trim() != (_cours?.nom ?? '') ||
      _description.text.trim() != (_cours?.description ?? '') ||
      _origine.text.trim() != (_cours?.origine ?? '');

  /// Un nouveau cours, pas encore enregistré (US-38 CA-1).
  bool get _nouveau => _cours == null;

  void _remettre() {
    _nom.text = _cours?.nom ?? '';
    _description.text = _cours?.description ?? '';
    _origine.text = _cours?.origine ?? '';
  }

  /// « Enregistrer » ou la touche du dernier champ (CA-3, CA-4, CA-6).
  Future<void> _enregistrer() async {
    if (!_modifie || _enregistrement) return;
    if (_nouveau && _nom.text.trim().isEmpty) return; // « Enregistrer » grisé, mais la touche du clavier (CA-1)
    final nouveau = _nouveau;
    setState(() => _enregistrement = true);
    try {
      final cours = nouveau
          // Les réglages choisis sur « Nouveau cours » sont enregistrés avec lui (US-49 CA-6).
          ? await widget.depotCours.enregistrerReglages(
              (await widget.depotCours.creer(
                nom: _nom.text,
                description: _description.text,
                origine: _origine.text,
              )).id,
              _brouillon,
            )
          : await widget.depotCours.modifier(
              _cours!.id,
              nom: _nom.text,
              description: _description.text,
              origine: _origine.text,
            );
      final modules = nouveau ? const <Module>[] : _modules;
      if (!mounted) return;
      setState(() {
        _cours = cours;
        _modules = modules;
        _enregistrement = false;
        _modifieUneFois = true;
      });
      _remettre();
      FocusScope.of(context).unfocus();
      // Le cours créé : la fiche reste ouverte, devenue la sienne (US-38 CA-3).
      signaler(context, nouveau ? 'Cours créé' : 'Cours enregistré');
    } on NomVide {
      setState(() {
        _erreurNom = 'Le nom du cours est obligatoire.';
        _enregistrement = false;
      });
    } on NomDejaPris catch (refus) {
      setState(() {
        _erreurNom = refus.archive
            ? 'Un cours archivé porte déjà ce nom : réactivez-le.'
            : 'Un cours porte déjà ce nom. Choisissez-en un autre.';
        _enregistrement = false;
      });
    }
  }

  /// « Annuler » remet les valeurs enregistrées, sans quitter la fiche ; pour un nouveau cours, il quitte, avec la
  /// question si quelque chose est saisi (US-38 CA-7).
  void _annuler() {
    if (_nouveau) {
      Navigator.of(context).maybePop(false);
      return;
    }
    _remettre();
    setState(() => _erreurNom = null);
    FocusScope.of(context).unfocus();
  }

  Future<void> _confirmerAbandon() async {
    if (await demanderAbandon(context, _explicationAbandon) && mounted) {
      _remettre(); // le retour ne redemande plus
      Navigator.of(context).pop(_modifieUneFois);
    }
  }

  /// La maison (US-33 CA-3) : avec un changement non enregistré, « Abandonner les modifications ? » d'abord.
  Future<bool> _avantAccueil() async => !_modifie || await demanderAbandon(context, _explicationAbandon);

  String get _explicationAbandon => _nouveau
      ? 'Le cours n’est pas encore enregistré : ce que vous avez saisi sera perdu.'
      : 'Les modifications du cours ne sont pas enregistrées.';

  Future<void> _voirModules() async {
    await widget.ouvrirModules?.call(_cours!);
    await _charger();
  }

  /// « Ajouter module » : l'assistant ; à son retour, la fiche à jour (US-38 CA-4, CA-5).
  Future<void> _ajouterModule() async {
    await widget.ajouterModule?.call(_cours!);
    await _charger();
  }

  /// Le bouton du bas, quand rien n'a changé : « Ajouter module », plein, pour un cours sans module (US-38 CA-4) ;
  /// sinon le nombre de modules, à contour, qui ouvre leur liste (CA-6). Aucun quand la fiche vient d'un module.
  Widget? _boutonDuBas() {
    final modules = _modules;
    if (modules == null) return null;
    if (modules.isEmpty && widget.ajouterModule != null) {
      return BarreUneAction(
        bouton: FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: _ajouterModule,
          icon: const Icon(Icons.add),
          label: const Text('Ajouter module'),
        ),
      );
    }
    if (widget.ouvrirModules == null) return null;
    return BarreUneAction(
      bouton: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        onPressed: _voirModules,
        icon: const Icon(Icons.view_module_outlined),
        label: Text(modules.length > 1 ? '${modules.length} modules' : '${modules.length} module'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<bool>(
      canPop: !_modifie,
      onPopInvokedWithResult: (sorti, _) {
        if (!sorti) _confirmerAbandon();
      },
      child: Scaffold(
        backgroundColor: CouleursStrata.grisClair,
        appBar: AppBar(
          title: Text(_cours?.nom ?? 'Nouveau cours'),
          // Un cours pas encore enregistré n'a pas de maison, comme l'ancien formulaire (US-33 CA-1).
          leading: _nouveau
              ? null
              : RetourEtAccueil(
                  retour: () => Navigator.of(context).maybePop(_modifieUneFois),
                  avantAccueil: _avantAccueil,
                ),
          leadingWidth: _nouveau ? null : largeurRetourEtAccueil,
          actions: const [BoutonSignaler()],
        ),
        body: SafeArea(
          bottom: false,
          // Une fiche courte, construite en entier (pas de ListView) : tous ses blocs existent, même hors de l'écran.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [if (_cours case final cours?) ..._corpsCours(cours) else ..._corpsNouveau()],
            ),
          ),
        ),
        // Un nouveau cours : « Annuler » et « Enregistrer » d'emblée, « Enregistrer » grisé tant que le nom est vide
        // (US-38 CA-1).
        bottomNavigationBar: _nouveau || _modifie
            ? BarreAnnulerEnregistrer(
                annuler: _annuler,
                enregistrer: _nouveau && _nom.text.trim().isEmpty ? null : _enregistrer,
                occupe: _enregistrement,
              )
            : _boutonDuBas(),
      ),
    );
  }
}

extension on String {
  String? get emptyToNull => isEmpty ? null : this;
}

/// « 6, dont 4 validés », « 1, aucun validé », « Aucun ».
String _texteModules(List<Module> modules) {
  if (modules.isEmpty) return 'Aucun';
  final valides = modules.where((m) => m.etatPreparation == EtatPreparation.valide).length;
  final dont = switch (valides) {
    0 => 'aucun validé',
    1 => 'dont 1 validé',
    _ => 'dont $valides validés',
  };
  return '${modules.length}, $dont';
}

/// « 6 modules · 124 cartes », le résumé du bloc replié « Informations ».
String _resumeInfos(List<Module> modules) {
  if (modules.isEmpty) return 'Aucun module';
  final cartes = modules
      .where((m) => m.etatPreparation == EtatPreparation.valide)
      .fold<int>(0, (s, m) => s + m.nbCartes);
  final n = modules.length;
  return '$n ${n > 1 ? 'modules' : 'module'} · $cartes ${cartes > 1 ? 'cartes' : 'carte'}';
}

/// Les cartes actives, celles des modules validés : « 124 actives », « 1 active », « Aucune ».
String _texteCartes(List<Module> modules) {
  final n = modules.where((m) => m.etatPreparation == EtatPreparation.valide).fold<int>(0, (s, m) => s + m.nbCartes);
  return switch (n) {
    0 => 'Aucune',
    1 => '1 active',
    _ => '$n actives',
  };
}

/// La fiabilité des cartes d'un cours : celles de ses modules validés additionnées ; null sans carte vérifiée.
Fiabilite? fiabiliteCours(List<Module> modules) {
  var acceptees = 0, verifiees = 0;
  for (final f in modules.map((m) => m.fiabilite).nonNulls) {
    acceptees += f.acceptees;
    verifiees += f.verifiees;
  }
  return verifiees == 0 ? null : Fiabilite(acceptees: acceptees, verifiees: verifiees);
}

/// L'encart « Premier module » d'un cours sans module (US-38 CA-4) : bleu pâle, sans bouton, une flèche vers
/// « Ajouter module ».
class _PremierModule extends StatelessWidget {
  const _PremierModule();

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('premier-module'),
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
    decoration: BoxDecoration(
      color: CouleursStrata.etatBleu,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFC5CBDA)),
    ),
    child: Semantics(
      container: true,
      child: Column(
        children: [
          const Icon(Icons.post_add, size: 30, color: CouleursStrata.marine),
          const SizedBox(height: 6),
          Text(
            'Premier module',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 20, color: CouleursStrata.marine),
          ),
          const SizedBox(height: 6),
          const Text(
            'Ce cours n’a pas encore de module. Ajoutez-en un pour y mettre vos ressources et générer les cartes.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, height: 21 / 15, color: CouleursStrata.texte),
          ),
          const SizedBox(height: 6),
          const ExcludeSemantics(child: Icon(Icons.arrow_downward, size: 22, color: CouleursStrata.marine)),
        ],
      ),
    ),
  );
}

/// La charge prévue sous « Nouveaux mots à réviser par jour » (US-58 CA-4) ; au-delà de la série, elle le dit en ambre (CA-5).
class _EncadreCharge extends StatelessWidget {
  const _EncadreCharge(this.charge);
  final ChargePrevue charge;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Container(
      key: const ValueKey('charge-prevue'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: charge.deborde ? CouleursStrata.etatAmbre : CouleursStrata.etatBleu,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(charge.deborde ? Icons.warning_amber : Icons.schedule, size: 20, color: CouleursStrata.marine),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(charge.duree, style: const TextStyle(fontSize: 14, color: CouleursStrata.texte)),
                if (charge.deborde) ...[
                  const SizedBox(height: 4),
                  const Text(
                    'D’ici 2 mois, les cartes à revoir dépasseront ce total : la série grandira.',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
