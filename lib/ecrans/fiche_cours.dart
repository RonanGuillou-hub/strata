// Modifier un cours (US-25) : le volet du cours, ouvert par « ⋮ » sur l'onglet Cours, et la fiche du cours.
// Maquette de la fiche du cours, version 5 validée le 1/12/2026. Créer un cours sur la même fiche, puis enchaîner sur
// l'assistant d'ajout de module (US-38 ; maquette version 2 « A guidée », validée le 3/12/2026). Section « Langue »
// d'un cours de langue (US-49 ; maquette d'US-50 version 4, validée le 9/12/2026, écrans E2, E3, R1, R2).
import 'navigation.dart';

import 'package:material_ui/material_ui.dart';

import '../configuration.dart' show cartesPourFiabilite, plafondCartesMax, plafondCartesMin;
import '../donnees/cle_acces.dart' show Fournisseur;
import '../donnees/depot_cours.dart';
import '../donnees/depot_modules.dart';
import '../donnees/langues.dart';
import '../donnees/echelle_mot.dart' show RythmeMots;
import '../donnees/modeles_ia.dart';
import '../donnees/valeurs_depart.dart' show typesCarteMot;
import 'archivage.dart';
import 'composants_fiche.dart';
import 'fiche_module.dart' show dateEnClair;
import 'notification.dart';
import '../theme/couleurs_strata.dart';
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
      return;
    }
    final cours = await widget.depotCours.enregistrerReglages(avant.id, suivant);
    if (!mounted) return;
    setState(() {
      _cours = cours;
      _modifieUneFois = true;
    });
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
      titre: 'Modèle',
      actuel: r.modele,
      choix: [
        const Choix(null, 'Celui des paramètres', explication: 'Le modèle choisi dans Paramètres.'),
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
      'Modèle : ${_texteModele(c.valeur)}, pour les prochaines générations.',
    );
  }

  // ------------------------------------------------------------------------ déblocage et taille (US-61)

  static String _texteSeuil(int seuil) => seuil == 0 ? 'Dès ses cartes' : 'À $seuil %';

  Future<void> _choisirSeuil() async {
    final r = _reglages;
    final c = await ouvrirVoletChoix<int>(
      context,
      titre: 'Débloquer le module suivant',
      actuel: r.seuilDeblocageDuCours,
      choix: const [
        Choix(0, 'Dès ses cartes acceptées', explication: 'Le module suivant s’ouvre sans attendre.'),
        Choix(30, 'À 30 % de rétention', explication: 'Pour avancer vite.'),
        Choix(50, 'À 50 % de rétention', explication: 'Le réglage habituel.'),
        Choix(70, 'À 70 % de rétention', explication: 'Pour bien retenir avant d’avancer.'),
      ],
    );
    if (c == null || c.valeur == r.seuilDeblocageDuCours) return;
    await _regler(
      r.copie(seuilChoisi: () => c.valeur),
      'Module suivant débloqué ${c.valeur == 0 ? 'dès ses cartes acceptées' : 'à ${c.valeur} % de rétention'}.',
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
        Choix(null, 'Celui des paramètres', explication: '${_rythmeParametres.libelle} en ce moment.'),
        for (final rythme in RythmeMots.values) Choix(rythme, rythme.libelle, explication: rythme.explication),
      ],
    );
    if (c == null || c.valeur == r.rythmeMots) return;
    await _regler(r.copie(rythmeMots: () => c.valeur), 'Rythme des mots : ${_texteRythme(c.valeur)}.');
  }

  String _texteRythme(RythmeMots? rythme) => rythme == null ? 'Celui des paramètres' : rythme.libelle;

  // ------------------------------------------------------------------------------- types de cartes (US-57)

  /// Ce que l'apprenant fait devant chaque carte, avec un exemple : les noms des types (reconnaissance, définition) ne
  /// disaient pas ce qui change de l'un à l'autre (remarque de l'utilisateur, 10/12).
  static const _cartesDuMot = {
    'reconnaissance': ('Comprendre', 'Vous lisez le mot, vous dites son sens : to wear → porter.'),
    'sens': ('Choisir', 'Vous lisez le sens, vous choisissez le mot parmi quatre.'),
    'definition': ('Retrouver', 'Vous lisez le sens, vous retrouvez le mot sans aide : porter → to wear.'),
    'formes': ('Formes du verbe', 'Vous donnez les formes d’un verbe irrégulier : wore, worn.'),
  };

  /// Le seul type coché qui vaut pour tout mot : il ne se décoche pas (CA-2).
  static String? _typeFige(List<String> codes) {
    final pourTous = codes.where((c) => c != 'formes').toList();
    return pourTous.length == 1 ? pourTous.single : null;
  }

  static String _piedTypes(List<String> codes) {
    final n = codes.where((c) => c != 'formes').length;
    final cartes = n == 1 ? '1 carte' : '$n cartes';
    final texte = codes.contains('formes')
        ? 'Un mot aura $cartes, ${n + 1} pour un verbe irrégulier.'
        : 'Un mot aura $cartes.';
    return n == 1 ? '$texte Il en faut au moins une.' : texte;
  }

  String _texteTypes(Cours r) => '${r.typesCarte.length} sur ${typesCarteMot.length}';

  /// « Types de cartes » (US-57 CA-1) : un volet à cases, chaque case enregistrée aussitôt, la notification donnée à
  /// la fermeture du volet, avec « Annuler » qui remet les types d'avant (règle des champs).
  Future<void> _choisirTypes() async {
    final avant = _reglages;
    await ouvrirVoletCases(
      context,
      titre: 'Types de cartes',
      cases: [
        for (final t in typesCarteMot)
          CaseVolet(t.code, _cartesDuMot[t.code]!.$1, explication: _cartesDuMot[t.code]!.$2),
      ],
      figee: _typeFige,
      coches: avant.typesCarte,
      pied: _piedTypes,
      auChangement: (codes) =>
          _regler(_reglages.copie(typesChoisis: () => codes.length == typesCarteMot.length ? null : codes), null),
    );
    if (!mounted || _cours == null) return;
    final apres = _reglages;
    if (apres.typesCarte.join() == avant.typesCarte.join()) return;
    _signalerAvecAnnuler('Types de cartes : ${_texteTypes(apres)}, pour les prochaines cartes.', avant);
  }

  String _texteModele(GammeModele? gamme) => gamme == null ? 'Celui des paramètres' : gamme.libelle;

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

  /// Les sections « Langue » d'un cours de langue (CA-3) et « Génération » de tout cours (CA-5).
  List<Widget> _sectionsReglages() {
    final r = _reglages;
    return [
      const TitreSection('Type de cours'),
      _ligneType(),
      const SizedBox(height: 20),
      if (r.deLangue) ...[
        const TitreSection('Langue'),
        CadreReglages(
          key: const ValueKey('langue'),
          lignes: [
            LigneReglage(libelle: 'Langue apprise', valeur: nomLangue(r.langueApprise!), appui: _choisirLangueApprise),
            LigneReglage(libelle: 'Votre langue', valeur: nomLangue(r.langueApprenant), appui: _choisirLangueApprenant),
            LigneReglage(libelle: 'Niveau', valeur: r.niveau, appui: _choisirNiveau),
          ],
        ),
        const SizedBox(height: 20),
      ],
      const TitreSection('Progression'),
      CadreReglages(
        key: const ValueKey('progression'),
        lignes: [
          LigneReglage(
            libelle: 'Débloquer le module suivant',
            valeur: _texteSeuil(r.seuilDeblocageDuCours),
            appui: _choisirSeuil,
          ),
          if (r.deLangue)
            LigneReglage(libelle: 'Rythme des mots', valeur: _texteRythme(r.rythmeMots), appui: _choisirRythme),
        ],
      ),
      const SizedBox(height: 20),
      const TitreSection('Génération'),
      CadreReglages(
        key: const ValueKey('generation'),
        lignes: [
          LigneReglage(libelle: 'Modèle', valeur: _texteModele(r.modele), appui: _choisirModele),
          if (r.deLangue) LigneReglage(libelle: 'Types de cartes', valeur: _texteTypes(r), appui: _choisirTypes),
          if (_plafondParametres case final p?)
            LigneNombre(
              libelle: 'Cartes par module',
              valeur: r.plafondCartes(p),
              min: plafondCartesMin,
              max: plafondCartesMax,
              pas: 5,
              auChangement: (n) => _regler(r.copie(plafondChoisi: () => n), null),
            ),
        ],
      ),
      const SizedBox(height: 20),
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
    final modules = _modules;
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
              children: [
                BlocChamps(
                  children: [
                    TextField(
                      controller: _nom,
                      // Nouveau cours : curseur dans le nom, clavier ouvert (US-38 CA-1) ; pas en modification (US-25 CA-2).
                      autofocus: widget.cours == null,
                      enabled: !_enregistrement,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() => _erreurNom = null),
                      decoration: InputDecoration(labelText: 'Nom du cours', errorText: _erreurNom, errorMaxLines: 2),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _description,
                      enabled: !_enregistrement,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(labelText: 'Description (facultatif)'),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _origine,
                      enabled: !_enregistrement,
                      textCapitalization: TextCapitalization.sentences,
                      // Dernier champ : la touche du clavier enregistre (ENF-05).
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _enregistrer(),
                      decoration: const InputDecoration(
                        labelText: 'Origine (facultatif)',
                        helperText: 'Organisme, site, livre…',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                ..._sectionsReglages(),
                if (_cours case final cours?) ...[
                  // La fiabilité des cartes du cours (C2, US-19 CA-10), comme dans la fiche d'un module (US-10 CA-9).
                  if (fiabiliteCours(modules ?? const []) case final f?) ...[
                    const TitreSection('Fiabilité des cartes'),
                    CadreInfos(
                      key: const ValueKey('fiabilite'),
                      lignes: [
                        (
                          'Acceptées à la vérification',
                          valeurInfo(
                            f.verifiees >= cartesPourFiabilite
                                ? f.texte
                                : '${f.verifiees} vérifiées sur $cartesPourFiabilite',
                          ),
                        ),
                      ],
                    ),
                    if (f.verifiees < cartesPourFiabilite)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(4, 8, 4, 0),
                        child: Text(
                          'Mesurable à partir de $cartesPourFiabilite cartes vérifiées.',
                          style: TextStyle(fontSize: 13, height: 18 / 13, color: CouleursStrata.texte),
                        ),
                      ),
                    const SizedBox(height: 20),
                  ],
                  const TitreSection('Informations'),
                  CadreInfos(
                    key: const ValueKey('informations'),
                    lignes: [
                      if (cours.creation case final date?) ('Créé le', valeurInfo(dateEnClair(date))),
                      if (modules != null) ...[
                        ('Modules', valeurInfo(_texteModules(modules))),
                        ('Cartes', valeurInfo(_texteCartes(modules))),
                      ],
                    ],
                  ),
                  // Un cours sans module : l'encart dit le pas suivant, sans bouton à lui ; sa flèche montre « Ajouter
                  // module » en bas (US-38 CA-4).
                  if (modules != null && modules.isEmpty && widget.ajouterModule != null) ...[
                    const SizedBox(height: 16),
                    const _PremierModule(),
                  ],
                ],
              ],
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
