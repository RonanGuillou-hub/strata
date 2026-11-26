import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../donnees/depot_modules.dart';
import '../donnees/depot_ressources.dart';
import '../donnees/lecture_ressources.dart';
import '../theme/couleurs_strata.dart';
import 'etiquette_etat.dart';
import 'notification.dart';
import 'selecteur_fichier.dart';

/// Écran 3, Module : la fiche d'un module, qu'on ouvre pour le consulter ou le modifier (maquette validée le
/// 25/11/2026, variante A ; formulaire classique depuis l'essai sur le téléphone, 26/11/2026). US-02 et US-03 :
/// nom directement modifiable, informations, ressources et ajout d'une ressource, barre qui change.
/// La génération (US-05), la vérification (US-07) et le retrait d'une ressource (US-04) viendront s'y ajouter.
class EcranFicheModule extends StatefulWidget {
  const EcranFicheModule({
    super.key,
    required this.module,
    required this.depotModules,
    required this.depotRessources,
    this.choisir = choisirAvecAndroid,
    this.lire = lireEnArrierePlan,
  });

  final Module module;
  final DepotModules depotModules;
  final DepotRessources depotRessources;

  /// Sélecteur de fichiers ; remplacé par une doublure dans les tests d'écran.
  final ChoisirFichier choisir;

  /// Lecture et découpage du fichier choisi ; remplacés par une doublure dans les tests d'écran.
  final LireFichier lire;

  @override
  State<EcranFicheModule> createState() => _EtatFicheModule();
}

/// Un fichier refusé, affiché à son tour dans la liste des ressources (US-03 CA-13).
typedef _Refus = ({String nom, String message});

class _EtatFicheModule extends State<EcranFicheModule> {
  InformationsModule? _infos;
  List<Ressource>? _ressources;
  /// Codes des types de ressource acceptés (table type_ressource, types archivés exclus).
  List<String> _types = const [];
  final _refus = <_Refus>[];
  String? _enLecture;

  late final _nom = TextEditingController(text: widget.module.nom);
  bool _enregistrement = false;
  String? _erreurNom;

  /// Un champ du module a changé sans être enregistré : la barre du bas propose « Annuler / Enregistrer » (CA-14).
  bool get _modifie => _module.modifiable && _nom.text.trim() != _module.nom;

  Module get _module => _infos?.module ?? widget.module;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  Future<void> _charger() async {
    final infos = await widget.depotModules.informations(widget.module.id);
    final ressources = await widget.depotRessources.lister(widget.module.id);
    final types = await widget.depotRessources.types();
    if (mounted) {
      setState(() {
        _infos = infos;
        _ressources = ressources;
        _types = [for (final (code, _) in types) code];
      });
    }
  }

  // ---------------------------------------------------------------------------------------------- nom

  /// Enregistre les champs du module (CA-16) ; les ressources, elles, sont enregistrées dès leur ajout.
  Future<void> _enregistrer() async {
    final nom = _nom.text.trim();
    if (nom.isEmpty) {
      setState(() => _erreurNom = 'Le nom du module est obligatoire.');
      return;
    }
    if (!_modifie) return;
    setState(() => _enregistrement = true);
    try {
      await widget.depotModules.renommer(_module.id, nom);
      await _charger();
      if (!mounted) return;
      _nom.text = _module.nom;
      setState(() => _enregistrement = false);
      FocusScope.of(context).unfocus();
      signaler(context, 'Nom enregistré');
    } on NomDejaPris {
      setState(() {
        _erreurNom = 'Un module porte déjà ce nom dans ce cours.';
        _enregistrement = false;
      });
    }
  }

  /// « Annuler » remet les valeurs d'origine, sans quitter la fiche.
  void _annuler() {
    _nom.text = _module.nom;
    setState(() => _erreurNom = null);
    FocusScope.of(context).unfocus();
  }

  /// Quitter avec un champ modifié non enregistré demande confirmation (CA-17).
  Future<void> _confirmerAbandon() async {
    final abandonner = await showDialog<bool>(
      context: context,
      builder: (contexte) => AlertDialog(
        title: const Text('Abandonner les modifications ?'),
        content: const Text('Le nouveau nom n’est pas enregistré.'),
        actions: [
          OutlinedButton.icon(
            onPressed: () => Navigator.of(contexte).pop(false),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Continuer'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(contexte).pop(true),
            icon: const Icon(Icons.delete_sweep_outlined),
            label: const Text('Abandonner'),
          ),
        ],
      ),
    );
    if (abandonner == true && mounted) {
      _nom.text = _module.nom; // le retour ne redemande plus
      Navigator.of(context).pop();
    }
  }

  // ------------------------------------------------------------------------------------------ ajout

  /// « Ajouter » ouvre directement le sélecteur de fichiers ; le type se reconnaît à l'extension (CA-1, CA-2).
  Future<void> _ajouter() async {
    setState(_refus.clear); // un refus reste affiché jusqu'au prochain ajout
    // Le bandeau de l'ajout précédent ne concerne plus ce qu'on fait, et il cacherait le bas de la liste.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final fichier = await widget.choisir();
    if (fichier == null || !mounted) return; // sélecteur fermé : rien ne change (CA-9)
    final codeType = typeDuFichier(fichier.nom);
    if (codeType == null || !_types.contains(codeType)) {
      setState(() => _refus.add((nom: fichier.nom, message: const FormatNonAccepte().message)));
      return;
    }
    if (await widget.depotRessources.dejaPresent(_module.id, fichier.nom)) {
      setState(() => _refus.add((nom: fichier.nom, message: const DejaDansLeModule().message)));
      return;
    }
    setState(() => _enLecture = fichier.nom);
    try {
      final lue = await widget.lire(codeType, fichier.nom, Uint8List.fromList(fichier.octets));
      final ressource = await widget.depotRessources.ajouter(_module.id, lue);
      await _charger();
      if (mounted) signaler(context, 'Ressource ajoutée : ${_sections(ressource.nbSections)}');
    } on RessourceRefusee catch (refus) {
      if (mounted) setState(() => _refus.add((nom: fichier.nom, message: refus.message)));
    } finally {
      if (mounted) setState(() => _enLecture = null);
    }
  }

  // ------------------------------------------------------------------------------------------ écran

  @override
  Widget build(BuildContext context) {
    final module = _module;
    return PopScope(
      canPop: !_modifie,
      onPopInvokedWithResult: (sorti, _) {
        if (!sorti) _confirmerAbandon();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(module.nom)),
        body: SafeArea(
          bottom: false,
          child: _infos == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    _cadreNom(module),
                    const SizedBox(height: 20),
                    const _TitreSection('Informations'),
                    _Informations(infos: _infos!),
                    const SizedBox(height: 20),
                    const _TitreSection('Ressources'),
                    _listeRessources(),
                  ],
                ),
        ),
        bottomNavigationBar: _barre(),
      ),
    );
  }

  /// Le nom : champ directement modifiable tant que le module est en préparation (CA-15), comme dans « Nouveau
  /// cours » ; en simple texte ensuite (RG-05). Pas de curseur placé d'office : on vient surtout pour les ressources.
  Widget _cadreNom(Module module) {
    final textes = Theme.of(context).textTheme;
    if (!module.modifiable) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nom du module', style: textes.bodySmall?.copyWith(color: CouleursStrata.texte)),
            const SizedBox(height: 2),
            Text(module.nom, style: textes.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          ],
        ),
      );
    }
    return TextField(
      controller: _nom,
      enabled: _enLecture == null && !_enregistrement,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _enregistrer(),
      onChanged: (_) => setState(() => _erreurNom = null),
      decoration: InputDecoration(labelText: 'Nom du module', errorText: _erreurNom, errorMaxLines: 2),
    );
  }

  Widget _listeRessources() {
    final ressources = _ressources ?? const <Ressource>[];
    final ajouterPermis = _module.modifiable && _enLecture == null;
    if (ressources.isEmpty && _enLecture == null && _refus.isEmpty) {
      // Liste vide : « Ajouter » dans l'encart, à droite et plein, comme sous une liste remplie (CA-14).
      return _Cadre(
        child: _AucuneRessource(
          ajouter: _module.modifiable
              ? FilledButton.icon(onPressed: _ajouter, icon: const Icon(Icons.add), label: const Text('Ajouter'))
              : null,
        ),
      );
    }
    final lignes = <Widget>[
      for (final r in ressources)
        _LigneRessource(
          icone: _iconeType(r.codeType),
          titre: r.titre,
          detail: '${r.libelleType} · ${_sections(r.nbSections)}',
        ),
      if (_enLecture != null) _LigneRessource(icone: Icons.hourglass_top, titre: _enLecture!, lecture: true),
      for (final refus in _refus)
        _LigneRessource(
          icone: Icons.error_outline,
          titre: refus.nom,
          detail: refus.message,
          refus: true,
          fermer: () => setState(() => _refus.remove(refus)),
        ),
    ];
    return _Cadre(
      child: Column(
        children: [
          for (final (i, l) in lignes.indexed) ...[if (i > 0) const Divider(height: 1, color: CouleursStrata.filet), l],
          // « Ajouter » en dernière ligne de l'encart des ressources, à droite et plein (CA-1, CA-14 ; choix de
          // l'utilisateur, 26/11 : même bouton que dans l'encart vide).
          if (_module.modifiable) ...[
            const Divider(height: 1, color: CouleursStrata.filet),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: ajouterPermis ? _ajouter : null,
                  icon: const Icon(Icons.add),
                  label: const Text('Ajouter'),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Barre fixée en bas de l'écran, qui change selon ce qu'on fait (CA-14, choix de l'utilisateur, 26/11) :
  /// « Annuler / Enregistrer » dès qu'un champ du module change ; sinon l'action du moment (« Générer » avec
  /// US-05, « Vérifier » avec US-07) ; pas de barre s'il n'y en a aucune.
  Widget? _barre() {
    if (!_modifie) return null;
    return DecoratedBox(
      key: const ValueKey('barre-actions'),
      decoration: const BoxDecoration(
        color: CouleursStrata.blanc,
        border: Border(top: BorderSide(color: CouleursStrata.filet)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: _enregistrement ? null : _annuler,
                  icon: const Icon(Icons.close),
                  label: const Text('Annuler'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: _enregistrement ? null : _enregistrer,
                  icon: const Icon(Icons.check),
                  label: const Text('Enregistrer'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _sections(int n) => n == 1 ? '1 section' : '$n sections';

IconData _iconeType(String code) => switch (code) {
  'pdf' => Icons.picture_as_pdf_outlined,
  'notebook' => Icons.data_object,
  _ => Icons.description_outlined,
};

const _mois = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin', //
  'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
];

/// « 24 novembre 2026 », à l'heure du téléphone.
String dateEnClair(DateTime date) {
  final d = date.toLocal();
  return '${d.day} ${_mois[d.month - 1]} ${d.year}';
}

/// Titre de section en capitales espacées, couleur du texte (le gris n'atteint que 3,95:1 à cette taille).
class _TitreSection extends StatelessWidget {
  const _TitreSection(this.titre);
  final String titre;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 2, bottom: 8),
    child: Text(
      titre.toUpperCase(),
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1, color: CouleursStrata.texte),
    ),
  );
}

/// Cadre clair, filet gris, coins arrondis (comme les cadres des Paramètres).
class _Cadre extends StatelessWidget {
  const _Cadre({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: CouleursStrata.blanc,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: const BorderSide(color: CouleursStrata.filet),
    ),
    child: child,
  );
}

/// Bloc « Informations », en lecture seule : états en étiquettes, dates qui existent, cartes (US-03 CA-10).
class _Informations extends StatelessWidget {
  const _Informations({required this.infos});
  final InformationsModule infos;

  @override
  Widget build(BuildContext context) {
    final m = infos.module;
    final cartes = switch (m.etatPreparation) {
      _ when m.nbCartes == 0 => 'Aucune',
      EtatPreparation.genere => '${m.nbCartes} à vérifier',
      _ => '${m.nbCartes} actives',
    };
    final lignes = <(String, Widget)>[
      ('Préparation', EtiquetteEtat.preparation(m.etatPreparation)),
      ('Progression', EtiquetteEtat.progression(m.etatProgression)),
      ('Créé le', _valeur(dateEnClair(infos.creation))),
      if (infos.deblocage != null) ('Débloqué le', _valeur(dateEnClair(infos.deblocage!))),
      if (infos.validation != null) ('Validé le', _valeur(dateEnClair(infos.validation!))),
      if (infos.premiereMaitrise != null) ('Maîtrisé le', _valeur(dateEnClair(infos.premiereMaitrise!))),
      ('Cartes', _valeur(cartes)),
    ];
    return _Cadre(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            for (final (i, (cle, valeur)) in lignes.indexed) ...[
              if (i > 0) const Divider(height: 1, color: CouleursStrata.filet),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(cle, style: const TextStyle(fontSize: 15, color: CouleursStrata.texte)),
                    ),
                    valeur,
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _valeur(String texte) => Text(
    texte,
    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
  );
}

class _AucuneRessource extends StatelessWidget {
  const _AucuneRessource({this.ajouter});

  /// Bouton « Ajouter », plein ; absent pour un module qui ne se modifie plus.
  final Widget? ajouter;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    child: Column(
      children: [
        const Icon(Icons.upload_file, size: 40, color: CouleursStrata.marine),
        const SizedBox(height: 8),
        Text('Aucune ressource', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: CouleursStrata.marine)),
        const SizedBox(height: 6),
        const Text(
          'Ajoutez un PDF ou un notebook du cours : les cartes seront tirées de ses sections.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, color: CouleursStrata.texte),
        ),
        if (ajouter != null) ...[const SizedBox(height: 16), Align(alignment: Alignment.centerRight, child: ajouter)],
      ],
    ),
  );
}

/// Une ligne de la liste des ressources : ressource, ressource en cours de lecture, ou fichier refusé.
class _LigneRessource extends StatelessWidget {
  const _LigneRessource({
    required this.icone,
    required this.titre,
    this.detail,
    this.lecture = false,
    this.refus = false,
    this.fermer,
  });

  final IconData icone;
  final String titre;
  final String? detail;
  final bool lecture;
  final bool refus;
  final VoidCallback? fermer;

  @override
  Widget build(BuildContext context) => Container(
    color: refus ? CouleursStrata.dangerClair : null,
    padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
    constraints: const BoxConstraints(minHeight: 64),
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: refus ? const Color(0xFFFBE1DB) : CouleursStrata.grisClair,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icone, color: refus ? CouleursStrata.danger : CouleursStrata.marine),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700, color: CouleursStrata.texte),
              ),
              if (lecture) ...[
                const Text('Lecture du fichier…', style: TextStyle(fontSize: 14, color: CouleursStrata.texte)),
                const Padding(padding: EdgeInsets.only(top: 6, right: 12), child: LinearProgressIndicator()),
              ] else if (detail != null)
                Text(
                  detail!,
                  style: TextStyle(fontSize: 14, color: refus ? CouleursStrata.dangerFonce : CouleursStrata.texte),
                ),
            ],
          ),
        ),
        if (fermer != null)
          IconButton(
            tooltip: 'Fermer le message',
            onPressed: fermer,
            icon: const Icon(Icons.close, color: CouleursStrata.marine),
          )
        else
          const SizedBox(width: 8),
      ],
    ),
  );
}
