// Modifier un cours (US-25) : le volet du cours, ouvert par « ⋮ » sur l'onglet Cours, et la fiche du cours.
// Maquette de la fiche du cours, version 5 validée le 1/12/2026. Créer un cours sur la même fiche, puis enchaîner sur
// l'assistant d'ajout de module (US-38 ; maquette version 2 « A guidée », validée le 3/12/2026).
import 'navigation.dart';

import 'package:material_ui/material_ui.dart';

import '../configuration.dart' show cartesPourFiabilite;
import '../donnees/depot_cours.dart';
import '../donnees/depot_modules.dart';
import 'archivage.dart';
import 'composants_fiche.dart';
import 'fiche_module.dart' show dateEnClair;
import 'notification.dart';
import '../theme/couleurs_strata.dart';
import 'volet.dart';
import 'signalement.dart';

/// Le volet du cours (US-25 CA-1) : le nom du cours en titre, « Modifier » et « Archiver » (US-36 CA-1, grisé
/// « Bientôt » sans [archiver]) ; pour un cours [archive], « Réactiver » seul (US-36 CA-3).
Future<ActionVolet?> ouvrirVoletCours(
  BuildContext context,
  Cours cours, {
  bool archiver = true,
  bool archive = false,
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
  }

  @override
  void dispose() {
    _nom.dispose();
    _description.dispose();
    _origine.dispose();
    super.dispose();
  }

  Future<void> _charger() async {
    if (_cours == null) return;
    final cours = await widget.depotCours.lire(_cours!.id);
    final modules = await widget.depotModules.lister(cours.id);
    if (mounted) {
      setState(() {
        _cours = cours;
        _modules = modules;
      });
    }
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
          ? await widget.depotCours.creer(nom: _nom.text, description: _description.text, origine: _origine.text)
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
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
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
              const SizedBox(height: 20),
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
