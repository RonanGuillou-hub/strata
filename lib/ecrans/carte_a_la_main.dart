// US-46 : écrire une carte à la main dans un module généré ou validé, depuis l'écran 9. Pas de maquette (décision
// du 5/12/2026) : un formulaire plein écran sur le modèle de la fiche du module, « Enregistrer » fixé en bas,
// « Abandonner la carte ? » si on quitte une carte commencée. La carte est acceptée d'office (T-17).
import 'navigation.dart';

import 'package:material_ui/material_ui.dart';

import '../donnees/depot_verification.dart';
import '../theme/couleurs_strata.dart';
import '../theme/theme_strata.dart';
import 'composants_carte.dart';
import 'composants_fiche.dart';
import 'signalement.dart';
import 'titre_barre.dart';
import 'verification.dart' show VoletPaliers;

/// Le formulaire d'une carte écrite à la main (US-46 CA-2 à CA-7). Rend vrai à son départ si la carte est enregistrée.
class EcranCarteALaMain extends StatefulWidget {
  const EcranCarteALaMain({
    super.key,
    required this.moduleId,
    required this.nomModule,
    required this.depot,
    this.nomCours,
  });

  final int moduleId;
  final String nomModule;
  final DepotVerification depot;
  final String? nomCours;

  @override
  State<EcranCarteALaMain> createState() => _EtatCarteALaMain();
}

class _EtatCarteALaMain extends State<EcranCarteALaMain> {
  var _qcm = false;
  var _palier = 'intermediaire';
  int? _bonne;
  var _occupe = false;
  final _question = TextEditingController();
  final _reponse = TextEditingController();
  final _propositions = List.generate(4, (_) => TextEditingController());
  final _eclaircissement = TextEditingController();

  /// Les champs déjà touchés : seuls eux disent ce qui leur manque, pour ne pas accueillir l'apprenant par des
  /// erreurs (CA-3).
  final _touches = <TextEditingController>{};

  @override
  void dispose() {
    for (final c in [_question, _reponse, ..._propositions, _eclaircissement]) {
      c.dispose();
    }
    super.dispose();
  }

  String _texte(TextEditingController c) => c.text.trim();

  /// Une carte commencée : un champ rempli ou une bonne proposition cochée (CA-6).
  bool get _commencee =>
      [_question, _reponse, ..._propositions, _eclaircissement].any((c) => _texte(c).isNotEmpty) || _bonne != null;

  String? _erreurVide(TextEditingController c, String message) =>
      _touches.contains(c) && _texte(c).isEmpty ? message : null;

  /// La proposition [i] répète une proposition au-dessus d'elle (CA-3) ; les majuscules ne comptent pas.
  bool _repetee(int i) {
    final t = _texte(_propositions[i]).toLowerCase();
    return t.isNotEmpty && _propositions.take(i).any((p) => _texte(p).toLowerCase() == t);
  }

  String? _erreurProposition(int i) =>
      _repetee(i) ? 'Déjà écrite plus haut.' : _erreurVide(_propositions[i], 'Écrivez la proposition ${i + 1}.');

  bool get _propositionsRemplies => _propositions.every((p) => _texte(p).isNotEmpty);

  /// Sous les propositions remplies et différentes : ce qui manque encore (CA-3).
  String? get _erreurBonne => _propositionsRemplies && !List.generate(4, _repetee).contains(true) && _bonne == null
      ? 'Cochez la bonne proposition.'
      : null;

  bool get _complete {
    if (_texte(_question).isEmpty) return false;
    if (!_qcm) return _texte(_reponse).isNotEmpty;
    return _propositionsRemplies && !List.generate(4, _repetee).contains(true) && _bonne != null;
  }

  Future<void> _choisirPalier() async {
    final palier = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: CouleursStrata.blanc,
      builder: (_) => VoletPaliers(actuel: _palier, titre: 'Choisir le palier'),
    );
    if (palier != null) setState(() => _palier = palier);
  }

  Future<void> _enregistrer() async {
    setState(() => _occupe = true);
    try {
      await widget.depot.ajouterALaMain(
        widget.moduleId,
        qcm: _qcm,
        question: _texte(_question),
        reponse: _qcm ? _texte(_propositions[_bonne!]) : _texte(_reponse),
        propositions: _qcm ? [for (final p in _propositions) _texte(p)] : const [],
        palier: _palier,
        eclaircissement: _texte(_eclaircissement),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on DecisionImpossible catch (refus) {
      if (!mounted) return;
      setState(() => _occupe = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(refus.raison)));
    }
  }

  Future<bool> _abandonner() =>
      demanderAbandon(context, 'La carte n’est pas enregistrée.', titre: 'Abandonner la carte ?');

  Future<void> _confirmerAbandon() async {
    if (await _abandonner() && mounted) Navigator.of(context).pop(false);
  }

  Widget _champ(
    TextEditingController c, {
    required String libelle,
    required String cle,
    String? erreur,
    String? aide,
    int lignes = 2,
  }) => TextField(
    key: ValueKey(cle),
    controller: c,
    style: styleChamp,
    minLines: lignes,
    maxLines: null,
    textCapitalization: TextCapitalization.sentences,
    onChanged: (_) => setState(() => _touches.add(c)),
    decoration: InputDecoration(labelText: libelle, helperText: aide, errorText: erreur),
  );

  @override
  Widget build(BuildContext context) {
    final (iconePalier, libellePalier, _) = paliersCarte[_palier]!;
    return PopScope<bool>(
      canPop: !_commencee || _occupe,
      onPopInvokedWithResult: (sorti, _) {
        if (!sorti) _confirmerAbandon();
      },
      child: Scaffold(
        backgroundColor: CouleursStrata.grisClair,
        appBar: AppBar(
          leading: RetourEtAccueil(avantAccueil: () async => !_commencee || await _abandonner()),
          leadingWidth: largeurRetourEtAccueil,
          title: TitreModule('Nouvelle carte · ${widget.nomModule}', nomCours: widget.nomCours),
          actions: const [BoutonSignaler()],
        ),
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              const TitreSection('Type'),
              SegmentedButton<bool>(
                key: const ValueKey('choix-type'),
                segments: const [
                  ButtonSegment(value: false, icon: Icon(Icons.short_text), label: Text('Question ouverte')),
                  ButtonSegment(value: true, icon: Icon(Icons.checklist), label: Text('QCM')),
                ],
                selected: {_qcm},
                showSelectedIcon: false,
                onSelectionChanged: (choix) => setState(() => _qcm = choix.single),
              ),
              const SizedBox(height: 20),
              const TitreSection('Carte'),
              BlocChamps(
                children: [
                  _champ(
                    _question,
                    libelle: 'Question',
                    cle: 'champ-question',
                    erreur: _erreurVide(_question, 'Écrivez la question.'),
                  ),
                  const SizedBox(height: 12),
                  if (!_qcm)
                    _champ(
                      _reponse,
                      libelle: 'Réponse',
                      cle: 'champ-reponse',
                      erreur: _erreurVide(_reponse, 'Écrivez la réponse.'),
                    )
                  else ...[
                    for (var i = 0; i < 4; i++) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            key: ValueKey('bonne-$i'),
                            button: true,
                            inMutuallyExclusiveGroup: true,
                            checked: _bonne == i,
                            label: 'Bonne proposition ${i + 1}',
                            excludeSemantics: true,
                            child: IconButton(
                              tooltip: 'Bonne proposition ${i + 1}',
                              onPressed: () => setState(() => _bonne = i),
                              icon: Icon(
                                _bonne == i ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                color: CouleursStrata.marine,
                              ),
                            ),
                          ),
                          Expanded(
                            child: _champ(
                              _propositions[i],
                              libelle: 'Proposition ${i + 1}',
                              cle: 'champ-proposition-$i',
                              erreur: _erreurProposition(i),
                              lignes: 1,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (_erreurBonne case final e?)
                      Padding(
                        padding: const EdgeInsets.only(left: 12),
                        child: Text(
                          e,
                          key: const ValueKey('erreur-bonne'),
                          style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.error),
                        ),
                      ),
                  ],
                ],
              ),
              const SizedBox(height: 20),
              const TitreSection('Palier et éclaircissement'),
              CadreFiche(
                child: InkWell(
                  key: const ValueKey('ligne-palier'),
                  onTap: _choisirPalier,
                  child: Semantics(
                    button: true,
                    label: 'Palier, ${libellePalier.toLowerCase()}. Changer',
                    excludeSemantics: true,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 52),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text('Palier', style: TextStyle(fontSize: 15, color: CouleursStrata.texte)),
                            ),
                            Icon(iconePalier, size: 18, color: CouleursStrata.marine),
                            const SizedBox(width: 6),
                            valeurInfo(libellePalier),
                            const SizedBox(width: 8),
                            const Icon(Icons.edit, size: 20, color: CouleursStrata.marine),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              BlocChamps(
                children: [
                  _champ(
                    _eclaircissement,
                    libelle: 'Éclaircissement (facultatif)',
                    cle: 'champ-eclaircissement',
                    aide: 'Montré par « En savoir plus » en séance.',
                    lignes: 3,
                  ),
                ],
              ),
            ],
          ),
        ),
        bottomNavigationBar: BarreUneAction(
          bouton: FilledButton.icon(
            key: const ValueKey('enregistrer-carte'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _complete && !_occupe ? _enregistrer : null,
            icon: const Icon(Icons.check),
            label: const Text('Enregistrer'),
          ),
        ),
      ),
    );
  }
}
