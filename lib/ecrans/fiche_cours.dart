// Modifier un cours (US-25) : le volet du cours, ouvert par « ⋮ » sur l'onglet Cours, et la fiche du cours.
// Maquette de la fiche du cours, version 5 validée le 1/12/2026.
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

/// La fiche du cours (CA-2 à CA-6) : nom, description et origine directement modifiables, comme « Nouveau cours » ;
/// le bloc « Informations » ; en bas, « Modules », ou « Annuler » et « Enregistrer » dès qu'un champ change.
/// Elle se ferme en renvoyant true si le cours a été modifié.
class EcranFicheCours extends StatefulWidget {
  const EcranFicheCours({
    super.key,
    required this.cours,
    required this.depotCours,
    required this.depotModules,
    this.ouvrirModules,
  });

  final Cours cours;
  final DepotCours depotCours;
  final DepotModules depotModules;

  /// « Modules » : la liste des modules du cours (US-29), qui existe déjà. Absent quand la fiche s'ouvre depuis
  /// la fiche d'un module (US-25 CA-7) : pas de bouton, le retour ramène au module.
  final Future<void> Function(Cours)? ouvrirModules;

  @override
  State<EcranFicheCours> createState() => _EtatFicheCours();
}

class _EtatFicheCours extends State<EcranFicheCours> {
  late Cours _cours = widget.cours;
  List<Module>? _modules;
  late final _nom = TextEditingController(text: _cours.nom);
  late final _description = TextEditingController(text: _cours.description ?? '');
  late final _origine = TextEditingController(text: _cours.origine ?? '');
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
    final cours = await widget.depotCours.lire(widget.cours.id);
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
      _nom.text.trim() != _cours.nom ||
      _description.text.trim() != (_cours.description ?? '') ||
      _origine.text.trim() != (_cours.origine ?? '');

  void _remettre() {
    _nom.text = _cours.nom;
    _description.text = _cours.description ?? '';
    _origine.text = _cours.origine ?? '';
  }

  /// « Enregistrer » ou la touche du dernier champ (CA-3, CA-4, CA-6).
  Future<void> _enregistrer() async {
    if (!_modifie || _enregistrement) return;
    setState(() => _enregistrement = true);
    try {
      final cours = await widget.depotCours.modifier(
        _cours.id,
        nom: _nom.text,
        description: _description.text,
        origine: _origine.text,
      );
      if (!mounted) return;
      setState(() {
        _cours = cours;
        _enregistrement = false;
        _modifieUneFois = true;
      });
      _remettre();
      FocusScope.of(context).unfocus();
      signaler(context, 'Cours enregistré');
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

  /// « Annuler » remet les valeurs enregistrées, sans quitter la fiche.
  void _annuler() {
    _remettre();
    setState(() => _erreurNom = null);
    FocusScope.of(context).unfocus();
  }

  Future<void> _confirmerAbandon() async {
    if (await demanderAbandon(context, 'Les modifications du cours ne sont pas enregistrées.') && mounted) {
      _remettre(); // le retour ne redemande plus
      Navigator.of(context).pop(_modifieUneFois);
    }
  }

  /// La maison (US-33 CA-3) : avec un changement non enregistré, « Abandonner les modifications ? » d'abord.
  Future<bool> _avantAccueil() async =>
      !_modifie || await demanderAbandon(context, 'Les modifications du cours ne sont pas enregistrées.');

  Future<void> _voirModules() async {
    await widget.ouvrirModules?.call(_cours);
    await _charger();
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
          title: Text(_cours.nom),
          leading: RetourEtAccueil(
            retour: () => Navigator.of(context).maybePop(_modifieUneFois),
            avantAccueil: _avantAccueil,
          ),
          leadingWidth: largeurRetourEtAccueil,
        ),
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              TextField(
                controller: _nom,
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
                  if (_cours.creation case final date?) ('Créé le', valeurInfo(dateEnClair(date))),
                  if (modules != null) ...[
                    ('Modules', valeurInfo(_texteModules(modules))),
                    ('Cartes', valeurInfo(_texteCartes(modules))),
                  ],
                ],
              ),
            ],
          ),
        ),
        bottomNavigationBar: _modifie
            ? BarreAnnulerEnregistrer(annuler: _annuler, enregistrer: _enregistrer, occupe: _enregistrement)
            : widget.ouvrirModules == null
            ? null
            : BarreUneAction(
                bouton: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: _voirModules,
                  icon: const Icon(Icons.view_module_outlined),
                  label: const Text('Modules'),
                ),
              ),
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
