import 'dart:async';
import 'dart:typed_data';

import 'navigation.dart';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../donnees/depot_cours.dart';
import '../donnees/depot_mots.dart';
import '../donnees/langues.dart';
import '../donnees/depot_modules.dart';
import '../donnees/depot_ressources.dart';
import '../donnees/depot_verification.dart';
import '../donnees/lecture_ressources.dart';
import '../donnees/depot_parametres.dart';
import '../regles/generateur.dart';
import '../theme/couleurs_strata.dart';
import '../theme/theme_strata.dart';
import 'cartes_du_module.dart';
import 'composants_fiche.dart';
import 'contenu_module.dart';
import 'etiquette_etat.dart';
import 'fiche_cours.dart';
import 'mots.dart';
import 'notification.dart';
import 'photos.dart';
import 'ressource.dart';
import 'selecteur_fichier.dart';
import 'titre_barre.dart';
import 'types_cartes.dart';
import 'verification.dart';
import 'volet.dart';
import 'signalement.dart';
import 'selection_mot.dart';

part 'assistant_module.dart';

/// Écran 3, Module : la fiche d'un module, qu'on ouvre pour le consulter ou le modifier (maquette validée le
/// 25/11/2026, variante A ; formulaire classique depuis l'essai sur le téléphone, 26/11/2026). US-02 et US-03 :
/// nom directement modifiable, informations, ressources et ajout d'une ressource, barre qui change.
/// US-05 : « Générer », avertissement, étapes de la génération, « Arrêter », annonce ou erreur (états A3, A7 à A9).
/// US-07 : « Vérifier » ouvre la vérification des cartes. US-04 : la poubelle d'une ressource la retire.
class EcranFicheModule extends StatefulWidget {
  const EcranFicheModule({
    super.key,
    required this.module,
    required this.depotModules,
    required this.depotRessources,
    this.choisir = choisirAvecAndroid,
    this.lire = lireEnArrierePlan,
    this.generateur,
    this.parametres,
    this.annonce,
    this.prendrePhotos = prendreAvecAndroid,
    this.empreinteDe = empreinteAvecFlutter,
  });

  /// Appareil photo, galerie et empreinte des photos (US-82) ; remplacés par des doublures dans les tests d'écran.
  final PrendrePhotos prendrePhotos;
  final EmpreinteDe empreinteDe;

  final Module module;

  /// Bandeau à montrer à l'ouverture (assistant fermé sur la fiche après la validation, US-24 CA-5).
  final String? annonce;
  final DepotModules depotModules;
  final DepotRessources depotRessources;

  /// Sélecteur de fichiers ; remplacé par une doublure dans les tests d'écran.
  final ChoisirFichier choisir;

  /// Lecture et découpage du fichier choisi ; remplacés par une doublure dans les tests d'écran.
  final LireFichier lire;

  /// Génération des cartes (US-05) ; absent dans les tests qui ne s'en servent pas : pas de « Générer ».
  final Generateur? generateur;

  /// Ouvre les Paramètres (clé d'accès absente ou refusée, US-05 CA-6).
  final Future<void> Function()? parametres;

  @override
  State<EcranFicheModule> createState() => _EtatFicheModule();
}

/// Un fichier refusé, affiché à son tour dans la liste des ressources (US-03 CA-13).
typedef _Refus = ({String nom, String message});

/// L'encart des ressources et leur ajout, partagés par la fiche du module et l'assistant de création (US-03,
/// US-24 CA-2) : liste, ligne « Lecture du fichier… », refus dans la liste, « Ajouter » qui ouvre le sélecteur.
mixin _GestionRessources<T extends StatefulWidget> on State<T> {
  List<Ressource>? _ressources;

  /// Codes des types de ressource acceptés (table type_ressource, types archivés exclus).
  List<String> _types = const [];
  final _refus = <_Refus>[];
  String? _enLecture;

  int get _idModule;
  DepotRessources get _depotRessources;
  ChoisirFichier get _choisir;
  LireFichier get _lire;

  /// Les ressources se modifient (module en préparation, pas en génération).
  bool get _modifiable;

  /// Le nom du module, en sous-titre de l'écran des photos (US-82).
  String get _nomModule;

  /// Le générateur, dont le service et la clé transcrivent les photos (US-82) ; sans lui, « Ajouter » ouvre
  /// directement le sélecteur de fichiers.
  Generateur? get _generateurPhotos;
  Future<void> Function()? get _versParametres;
  PrendrePhotos get _prendrePhotos => prendreAvecAndroid;
  EmpreinteDe get _empreinteDe => empreinteAvecFlutter;

  /// Relit l'écran après un ajout.
  Future<void> _charger();

  Future<void> _chargerRessources() async {
    final ressources = await _depotRessources.lister(_idModule);
    final types = await _depotRessources.types();
    if (mounted) {
      setState(() {
        _ressources = ressources;
        _types = [for (final (code, _) in types) code];
      });
    }
  }

  int get _nbSections => (_ressources ?? const <Ressource>[]).fold(0, (n, r) => n + r.nbSections);

  /// « Ajouter » ouvre un volet « Un fichier / Des photos » (US-82 CA-1, maquette du 17/12/2026, variante A).
  Future<void> _ajouter() async {
    if (_generateurPhotos == null) return _ajouterFichier();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final photos = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      backgroundColor: CouleursStrata.fond,
      builder: (contexte) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const TeteVolet('Ajouter un document'),
              // À quoi il sert, avant de choisir (US-98 CA-2).
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  'Le cours à réviser : Strata en tire les cartes.',
                  style: TextStyle(fontSize: 15, color: CouleursStrata.texte),
                ),
              ),
              ChoixVolet(
                icone: Icons.upload_file_outlined,
                libelle: 'Un fichier',
                explication: 'Un PDF, un notebook ou un fichier Markdown du téléphone.',
                choisir: () => Navigator.pop(contexte, false),
              ),
              ChoixVolet(
                icone: Icons.photo_camera_outlined,
                libelle: 'Des photos',
                explication:
                    'Les pages d’un cours imprimé, photographiées ou prises dans la galerie ; l’IA les recopie.',
                choisir: () => Navigator.pop(contexte, true),
              ),
            ],
          ),
        ),
      ),
    );
    if (photos == null || !mounted) return;
    return photos ? _ajouterPhotos() : _ajouterFichier();
  }

  /// L'écran « Photos à transcrire » ; au retour, la ressource créée et son message (US-82 CA-5).
  Future<void> _ajouterPhotos() async {
    setState(_refus.clear);
    final generateur = _generateurPhotos!;
    final fait = await Navigator.of(context).push<PhotosTranscrites>(
      MaterialPageRoute(
        builder: (_) => EcranPhotos(
          moduleId: _idModule,
          nomModule: _nomModule,
          depotRessources: _depotRessources,
          transcripteur: generateur.transcripteur,
          prendre: _prendrePhotos,
          empreinteDe: _empreinteDe,
          parametres: _versParametres,
        ),
      ),
    );
    if (fait == null || !mounted) return;
    await _charger();
    if (mounted) signaler(context, fait.message);
  }

  /// Le sélecteur de fichiers ; le type se reconnaît à l'extension (CA-1, CA-2).
  Future<void> _ajouterFichier() async {
    setState(_refus.clear); // un refus reste affiché jusqu'au prochain ajout
    // Le bandeau de l'ajout précédent ne concerne plus ce qu'on fait, et il cacherait le bas de la liste.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final fichier = await _choisir();
    if (fichier == null || !mounted) return; // sélecteur fermé : rien ne change (CA-9)
    final codeType = typeDuFichier(fichier.nom);
    if (codeType == null || !_types.contains(codeType)) {
      setState(() => _refus.add((nom: fichier.nom, message: const FormatNonAccepte().message)));
      return;
    }
    if (await _depotRessources.dejaPresent(_idModule, fichier.nom)) {
      setState(() => _refus.add((nom: fichier.nom, message: const DejaDansLeModule().message)));
      return;
    }
    setState(() => _enLecture = fichier.nom);
    try {
      final lue = await _lire(codeType, fichier.nom, Uint8List.fromList(fichier.octets));
      final ressource = await _depotRessources.ajouter(_idModule, lue);
      await _charger();
      if (mounted) signaler(context, 'Document ajouté : ${_sections(ressource.nbSections)}');
    } on RessourceRefusee catch (refus) {
      if (mounted) setState(() => _refus.add((nom: fichier.nom, message: refus.message)));
    } finally {
      if (mounted) setState(() => _enLecture = null);
    }
  }

  /// La poubelle demande confirmation (US-04 CA-3), puis retire la ressource et ses sections (CA-1) ; un bandeau
  /// le confirme.
  Future<void> _retirer(Ressource ressource) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final confirme = await showDialog<bool>(
      context: context,
      builder: (contexte) => AlertDialog(
        title: const Text('Retirer ce document ?'),
        content: Text(
          '${ressource.titre} sera retiré du module, avec '
          '${ressource.nbSections == 1 ? 'sa section' : 'ses ${ressource.nbSections} sections'}. '
          'Vous pourrez l’ajouter de nouveau.',
        ),
        actions: [
          OutlinedButton.icon(
            onPressed: () => Navigator.of(contexte).pop(false),
            icon: const Icon(Icons.close),
            label: const Text('Annuler'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(contexte).pop(true),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Retirer'),
          ),
        ],
      ),
    );
    if (confirme != true || !mounted) return;
    await _depotRessources.retirer(_idModule, ressource.id);
    await _charger();
    if (mounted) signaler(context, 'Document retiré : ${ressource.titre}');
  }

  /// Un appui sur une ressource ouvre son texte (demande du 17/12/2026, avec US-82).
  Future<void> _voir(Ressource r) async {
    final contenu = await _depotRessources.contenu(r.id);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            EcranRessource(titre: r.titre, detail: '${r.libelleType} · ${_sections(r.nbSections)}', contenu: contenu),
      ),
    );
  }

  Widget _listeRessources() {
    final ressources = _ressources ?? const <Ressource>[];
    final ajouterPermis = _modifiable && _enLecture == null;
    if (ressources.isEmpty && _enLecture == null && _refus.isEmpty) {
      // Liste vide : « Ajouter » dans l'encart, à droite et plein, comme sous une liste remplie (CA-14).
      return _AucuneRessource(
        ajouter: _modifiable
            ? FilledButton.icon(onPressed: _ajouter, icon: const Icon(Icons.add), label: const Text('Ajouter'))
            : null,
      );
    }
    final lignes = <Widget>[
      for (final r in ressources)
        _LigneRessource(
          icone: _iconeType(r.codeType),
          titre: r.titre,
          detail: '${r.libelleType} · ${_sections(r.nbSections)}',
          // Pas de poubelle une fois le module généré ou validé (CA-2, RG-06), ni pendant une lecture.
          retirer: ajouterPermis ? () => _retirer(r) : null,
          voir: () => _voir(r),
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
    return Column(
      children: [
        for (final (i, l) in lignes.indexed) ...[if (i > 0) Divider(height: 1, color: CouleursStrata.filetLeger), l],
        // « Ajouter » en dernière ligne de l'encart des ressources, à droite et plein (CA-1, CA-14 ; choix de
        // l'utilisateur, 26/11 : même bouton que dans l'encart vide).
        if (_modifiable) ...[
          Divider(height: 1, color: CouleursStrata.filetLeger),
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
    );
  }
}

class _EtatFicheModule extends State<EcranFicheModule> with _GestionRessources {
  InformationsModule? _infos;

  /// Le défilement de la fiche : une génération qui démarre la ramène en haut, où s'affiche son avancement (essai
  /// d'US-51).
  final _defilement = ScrollController();

  /// Le cours du module : sous-titre de la barre et ligne « Cours » (US-25 CA-7).
  Cours? _cours;

  /// Le même, avec les types de cartes propres au module (US-62), et ce module en a-t-il choisi ?
  Cours? _pourModule;
  var _typesPropres = false;

  /// Les types de cartes cochés d'un module de documents d'un cours de langue (US-97 CA-3) ; null ailleurs.
  List<String>? _typesDocuments;

  /// Les mots du module d'un cours de langue (US-50 CA-2) ; null pour un cours « Ressources ».
  List<Mot>? _mots;

  bool get _deMots => _infos?.module.deMots ?? false;

  @override
  int get _idModule => widget.module.id;
  @override
  DepotRessources get _depotRessources => widget.depotRessources;
  @override
  ChoisirFichier get _choisir => widget.choisir;
  @override
  LireFichier get _lire => widget.lire;
  @override
  String get _nomModule => _module.nom;
  @override
  Generateur? get _generateurPhotos => widget.generateur;
  @override
  Future<void> Function()? get _versParametres => widget.parametres;
  @override
  PrendrePhotos get _prendrePhotos => widget.prendrePhotos;
  @override
  EmpreinteDe get _empreinteDe => widget.empreinteDe;

  late final _nom = TextEditingController(text: widget.module.nom);
  bool _enregistrement = false;
  String? _erreurNom;

  /// Un champ du module a changé sans être enregistré : la barre du bas propose « Annuler / Enregistrer » (CA-14).
  bool get _modifie => _renommable && _nom.text.trim() != _module.nom;

  /// Le nom change dans tous les états, sauf pendant une génération (US-80 CA-4, CA-5).
  bool get _renommable => !_enGeneration;

  Module get _module => _infos?.module ?? widget.module;

  /// Où en est la génération des cartes de ce module (US-05) ; null s'il n'y en a pas.
  EtatGeneration? _generation;
  bool get _enGeneration => _generation is GenerationEnCours || _generation is GenerationEnAttente;

  /// Les ressources ne changent qu'en préparation (RG-06), et pas pendant la génération.
  @override
  bool get _modifiable => _module.modifiable && !_enGeneration;

  ValueListenable<EtatGeneration?>? _suivi;

  @override
  void initState() {
    super.initState();
    _charger();
    _suivi = widget.generateur?.suivre(widget.module.id)?..addListener(_surGeneration);
    _generation = _suivi?.value;
    if (widget.annonce case final annonce?) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) signaler(context, annonce);
      });
    }
    // Une génération finie pendant qu'on était ailleurs s'annonce au retour sur la fiche (CA-11).
    if (_generation is GenerationTerminee || _generation is GenerationArreteeEtat) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _surGeneration());
    }
  }

  @override
  void dispose() {
    _suivi?.removeListener(_surGeneration);
    _defilement.dispose();
    _nom.dispose();
    super.dispose();
  }

  void _surGeneration() {
    if (!mounted) return;
    final etat = _suivi!.value;
    final demarre = etat is GenerationEnCours && _generation is! GenerationEnCours;
    setState(() => _generation = etat);
    if (demarre && _defilement.hasClients && _defilement.offset > 0) {
      _defilement.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
    switch (etat) {
      case GenerationTerminee(:final annonce):
        widget.generateur!.oublier(widget.module.id);
        _charger().then((_) {
          if (mounted) signaler(context, annonce);
        });
      case GenerationArreteeEtat():
        widget.generateur!.oublier(widget.module.id);
        _charger();
        signaler(context, 'Génération arrêtée');
      default:
    }
  }

  // ------------------------------------------------------------------------------------- vérification

  /// « Vérifier » : la vérification des cartes, qui reprend à la première carte non vérifiée (US-07 CA-6), ou le
  /// récapitulatif si tout est vérifié (US-10 CA-8) ; au retour, la fiche relit le module.
  Future<void> _verifier() async {
    final actives = await Navigator.of(context).push(
      MaterialPageRoute<int>(
        builder: (_) => EcranVerification(
          moduleId: _module.id,
          nomModule: _module.nom,
          depot: DepotVerification(widget.depotModules.base),
          nomCours: _cours?.nom,
          ajouterMot: ajouterMotDuCours(_cours, widget.depotModules),
        ),
      ),
    );
    await _charger();
    // Module validé (US-10 CA-7) : retour à la fiche, et un bandeau le confirme.
    if (actives != null && mounted) {
      signaler(
        context,
        actives == 0
            ? 'Module validé, sans carte'
            : 'Module validé : $actives ${actives > 1 ? 'cartes actives' : 'carte active'}',
      );
    }
  }

  /// « Cartes » : la liste des cartes du module (US-09) ; au retour, la fiche relit le module.
  Future<void> _voirCartes() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EcranCartesDuModule(
          moduleId: _module.id,
          nomModule: _module.nom,
          depot: DepotVerification(widget.depotModules.base),
          lecture: _module.etatPreparation == EtatPreparation.valide,
          nomCours: _cours?.nom,
          ajouterMot: ajouterMotDuCours(_cours, widget.depotModules),
        ),
      ),
    );
    await _charger();
  }

  // ------------------------------------------------------------------------------------- génération

  /// « Générer » : une fenêtre prévient que les ressources ne pourront plus changer (CA-9, RG-06).
  Future<void> _generer() async {
    final ressources = _ressources ?? const <Ressource>[];
    final sections = ressources.fold<int>(0, (n, r) => n + r.nbSections);
    final plafond = await plafondDuModule(widget.depotModules.base, _idModule); // du cours (US-61 CA-6)
    if (!mounted) return;
    final nbRessources = ressources.length == 1 ? '1 document' : '${ressources.length} documents';
    // « Maintenant » ou « En différé », le dernier choix retenu (US-84 CA-1).
    final generateur = widget.generateur!;
    final parametres = DepotParametres(widget.depotModules.base);
    var differee = generateur.differePropose && await parametres.generationDifferee();
    if (!mounted) return;
    final confirme = await showDialog<bool>(
      context: context,
      builder: (contexte) => StatefulBuilder(
        builder: (contexte, changer) => AlertDialog(
          title: const Text('Générer les cartes ?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Après la génération, les documents de ce module ne pourront plus changer.'),
              if (generateur.differePropose) ...[
                const SizedBox(height: 16),
                ChoixDiffere(differee: differee, choisir: (choix) => changer(() => differee = choix)),
              ],
              const SizedBox(height: 12),
              Text(
                '$nbRessources, ${_sections(sections)} · $plafond cartes au plus · ${ChoixDiffere.delai(differee)}',
                style: TextStyle(fontSize: 14, color: CouleursStrata.texte),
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
    if (confirme != true) return;
    if (generateur.differePropose) await parametres.reglerGenerationDifferee(differee: differee);
    if (differee) {
      generateur.lancerEnDiffere(widget.module.id);
    } else {
      generateur.lancer(widget.module.id);
    }
  }

  @override
  Future<void> _charger() async {
    final infos = await widget.depotModules.informations(widget.module.id);
    final cours = await DepotCours(widget.depotModules.base).lire(widget.module.coursId);
    final mots = infos.module.deMots ? await DepotMots(widget.depotModules.base).lister(widget.module.id) : null;
    final pourModule = await coursPourModule(widget.depotModules.base, widget.module.id);
    final typesPropres = await DepotMots(widget.depotModules.base).typesChoisis(widget.module.id) != null;
    final typesDocuments = infos.module.coursDeLangue && infos.module.documents
        ? await typesDuModuleDeDocuments(widget.depotModules.base, widget.module.id)
        : null;
    await _chargerRessources();
    if (mounted) {
      setState(() {
        _infos = infos;
        _typesDocuments = typesDocuments;
        _cours = cours;
        _pourModule = pourModule;
        _typesPropres = typesPropres;
        _mots = mots;
      });
    }
  }

  /// Le crayon de la ligne « Cours » : la fiche du cours (US-25 CA-7) ; au retour, la fiche relit son cours.
  Future<void> _modifierCours() async {
    final cours = _cours;
    if (cours == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => EcranFicheCours(
          cours: cours,
          depotCours: DepotCours(widget.depotModules.base),
          depotModules: widget.depotModules,
        ),
      ),
    );
    await _charger();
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
    } on NomDejaPris catch (refus) {
      setState(() {
        _erreurNom = refus.archive
            ? 'Un module archivé porte déjà ce nom : réactivez-le.'
            : 'Un module porte déjà ce nom dans ce cours.';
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

  /// La maison (US-33 CA-3) : avec un nom modifié non enregistré, « Abandonner les modifications ? » d'abord.
  Future<bool> _avantAccueil() async =>
      !_modifie || await demanderAbandon(context, 'Le nouveau nom n’est pas enregistré.');

  /// Quitter avec un champ modifié non enregistré demande confirmation (CA-17).
  Future<void> _confirmerAbandon() async {
    final abandonner = await demanderAbandon(context, 'Le nouveau nom n’est pas enregistré.');
    if (abandonner && mounted) {
      _nom.text = _module.nom; // le retour ne redemande plus
      Navigator.of(context).pop();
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
        backgroundColor: CouleursStrata.grisClair,
        appBar: AppBar(
          leading: RetourEtAccueil(avantAccueil: _avantAccueil),
          leadingWidth: largeurRetourEtAccueil,
          title: TitreModule(module.nom, nomCours: _cours?.nom),
          actions: const [BoutonSignaler()],
        ),
        body: SafeArea(
          bottom: false,
          child: _infos == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  controller: _defilement,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    if (_generation case final GenerationEnCours etat) ...[
                      _Avancement(
                        etat: etat,
                        ecoule: () => widget.generateur?.ecoule(widget.module.id) ?? Duration.zero,
                        sections: _deMots
                            ? 0
                            : (_ressources ?? const <Ressource>[]).fold(0, (n, r) => n + r.nbSections),
                      ),
                      const SizedBox(height: 20),
                    ],
                    if (_generation case final GenerationEnAttente attente) ...[
                      _EnAttente(attente.envoyee),
                      const SizedBox(height: 20),
                    ],
                    if (_generation case final GenerationEchoueeEtat erreur) ...[
                      _ErreurGeneration(
                        message: erreur.message,
                        parametres: erreur.versParametres ? widget.parametres : null,
                        fermer: () => widget.generateur!.oublier(widget.module.id),
                      ),
                      const SizedBox(height: 20),
                    ],
                    // Module validé qu'on révise : sa progression (US-17 CA-10, CA-11 ; US-63 CA-3).
                    if (module.etatPreparation == EtatPreparation.valide && !module.sansCarte) ...[
                      BlocRepliable(
                        icone: Icons.trending_up,
                        titre: 'Progression',
                        resume: module.retention.revise
                            ? '${module.retention.pourcentage} % retenu'
                            : 'Pas encore révisé',
                        ouvert: true,
                        children: [_Progression(module: module, maitrise: _infos!.premiereMaitrise)],
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (module.etatPreparation == EtatPreparation.genere || module.nbAVerifier > 0) ...[
                      BlocRepliable(
                        icone: Icons.style_outlined,
                        titre: 'Cartes',
                        resume: '${module.nbCartesGenerees} ${module.nbCartesGenerees > 1 ? 'créées' : 'créée'}',
                        aFaire: _resteAVerifier(module),
                        children: [
                          LignesInfos(
                            key: const ValueKey('cartes-creees'),
                            lignes: [
                              ('Créées', valeurInfo('${module.nbCartesGenerees}')),
                              ('Vérifiées', valeurInfo('${module.nbCartesVerifiees}')),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    // Un module encore vide d'un cours de langue : on peut changer d'avis (US-97 CA-1).
                    if (module.contenuModifiable) ...[
                      CadreReglages(
                        key: const ValueKey('contenu'),
                        lignes: [
                          LigneReglage(
                            libelle: 'Contenu',
                            valeur: ContenuModule.de(module).titre,
                            appui: _enGeneration || _enLecture != null ? null : _choisirContenu,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_mots case final mots?)
                      _encartMots(mots, module)
                    else
                      BlocRepliable(
                        icone: Icons.description_outlined,
                        titre: 'Documents',
                        resume: switch (_ressources?.length ?? 0) {
                          0 => 'Aucun fichier',
                          1 => '1 fichier',
                          final n => '$n fichiers',
                        },
                        ouvert: true,
                        children: [
                          _listeRessources(),
                          if (!module.modifiable)
                            Padding(
                              padding: EdgeInsets.fromLTRB(16, 10, 16, 12),
                              child: Text(
                                'On ne peut plus les changer : les cartes en sont tirées.',
                                style: TextStyle(fontSize: 14, color: CouleursStrata.texteSecondaire),
                              ),
                            ),
                        ],
                      ),
                    ..._blocsReplies(module),
                  ],
                ),
        ),
        bottomNavigationBar: _barre(),
      ),
    );
  }

  /// Ce qui se règle ou se consulte rarement, replié en bas de la fiche (US-63 CA-1, variante A).
  List<Widget> _blocsReplies(Module module) {
    final nom = _renommable;
    final types = (_deMots || _typesDocuments != null) && module.etatPreparation != EtatPreparation.genere;
    final valeurTypes = switch (_typesDocuments) {
      final t? => texteTypesDocuments(t),
      null => _typesPropres ? texteTypes(_pourModule!.typesCarte) : 'Ceux du cours',
    };
    final infos = _infos!;
    return [
      if (nom || types) ...[
        const SizedBox(height: 12),
        BlocRepliable(
          icone: Icons.tune,
          titre: 'Réglages du module',
          resume: [if (nom) 'Nom', if (types) nom ? 'types de cartes' : 'Types de cartes'].join(', '),
          ouvert: _erreurNom != null,
          children: [
            if (nom) Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 14), child: _champNom()),
            // Les types de cartes des mots de ce module (US-62) : ceux du cours, ou les siens.
            if (types)
              LigneReglage(
                libelle: 'Types de cartes',
                valeur: valeurTypes,
                appui: _enGeneration
                    ? null
                    : _typesDocuments == null
                    ? _choisirTypes
                    : _choisirTypesDocuments,
              ),
          ],
        ),
      ],
      const SizedBox(height: 12),
      BlocRepliable(
        icone: Icons.info_outline,
        titre: 'Informations',
        resume: _enGeneration
            ? 'Génération en cours'
            : [
                EtiquetteEtat.preparation(module.etatPreparation).libelle,
                if (module.etatPreparation == EtatPreparation.valide)
                  EtiquetteEtat.progression(module.etatProgression).libelle,
              ].join(' · '),
        children: [
          _Informations(
            infos: infos,
            enGeneration: _enGeneration,
            cours: _cours,
            modifierCours: _modifierCours,
            mots: _mots,
          ),
        ],
      ),
    ];
  }

  /// L'encart « Mots » d'un module d'un cours de langue (US-50 CA-2, maquette E4) : les trois derniers mots, ceux en
  /// attente d'abord, puis « et N autres ».
  Widget _encartMots(List<Mot> mots, Module module) {
    final premiers = [...mots.where((m) => m.enAttente), ...mots.where((m) => !m.enAttente)].take(3).toList();
    final autres = mots.length - premiers.length;
    final attente = mots.where((m) => m.enAttente).length;
    final sujets = mots.where((m) => m.sujet).length;
    return BlocRepliable(
      key: const ValueKey('encart-mots'),
      // La grammaire a son icône à elle, partout (essai d'US-56).
      icone: sujets > 0 && sujets == mots.length ? Icons.rule : Icons.translate,
      titre: sujets == 0
          ? 'Mots'
          : sujets == mots.length
          ? 'Grammaire'
          : 'Mots et grammaire',
      resume: switch (mots.length) {
        0 => 'Aucun',
        _ => compterMots(mots),
      },
      // Le nombre de mots qui attendent leurs cartes, en ambre (US-63 CA-5).
      aFaire: attente == 0 ? null : '$attente en attente',
      ouvert: true,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (mots.isEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(16, 18, 16, 18),
                child: Column(
                  children: [
                    Icon(Icons.translate, size: 28, color: CouleursStrata.marine),
                    SizedBox(height: 6),
                    Text(
                      'Pas encore de mots',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
                    ),
                    Text(
                      'Ajoutez-en pour créer vos premières cartes.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, color: CouleursStrata.texte),
                    ),
                  ],
                ),
              ),
            for (final (i, m) in premiers.indexed) ...[
              if (i > 0) Divider(height: 1, color: CouleursStrata.filetLeger),
              LigneMot(mot: m, prevues: _pourModule!.cartesParMot),
            ],
            // « et N autres », avec « Tous » : l'écran « Mots » sans la saisie, tous les mots groupés par jour d'ajout
            // (essai d'US-51). « Ajouter » est dans la barre du bas, toujours visible (demande du 10/12).
            if (autres > 0) ...[
              Divider(height: 1, color: CouleursStrata.filetLeger),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'et $autres ${autres > 1 ? 'autres' : 'autre'}',
                        style: TextStyle(fontSize: 14, color: CouleursStrata.texte),
                      ),
                    ),
                    Semantics(
                      label: 'Voir les ${mots.length} mots',
                      excludeSemantics: true,
                      button: true,
                      child: OutlinedButton.icon(
                        onPressed: () => _ouvrirMots(module, saisie: false),
                        icon: const Icon(Icons.format_list_bulleted),
                        label: const Text('Tous'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  /// « Contenu » d'un module vide (US-97 CA-1) : des mots, ou des documents.
  Future<void> _choisirContenu() async {
    final avant = ContenuModule.de(_module);
    final c = await ouvrirVoletChoix<ContenuModule>(
      context,
      titre: 'Que contient ce module ?',
      actuel: avant,
      choix: [for (final c in ContenuModule.values) Choix(c, c.titre, explication: c.explication)],
    );
    if (c == null || c.valeur == avant) return;
    await widget.depotModules.reglerContenu(_idModule, documents: c.valeur == ContenuModule.documents);
    await _charger();
    if (mounted) signaler(context, 'Contenu : ${c.libelle}.');
  }

  /// « Types de cartes » (US-62 CA-1) : le volet d'US-57 ; des cases comme celles du cours le font suivre de nouveau
  /// (CA-2).
  Future<void> _choisirTypes() async {
    final depot = DepotMots(widget.depotModules.base);
    final avant = _typesPropres ? _pourModule!.typesCarte : null;
    final duCours = _cours!.typesCarte.join(',');
    List<String>? apres = avant;
    await ouvrirVoletTypes(
      context,
      coches: _pourModule!.typesCarte,
      alternes: _cours!.alternerTypes,
      auChangement: (codes) async {
        apres = codes.join(',') == duCours ? null : codes;
        await depot.reglerTypes(_idModule, apres);
        await _charger();
      },
    );
    if (!mounted || apres?.join(',') == avant?.join(',')) return;
    signaler(
      context,
      'Types de cartes : ${apres == null ? 'ceux du cours' : texteTypes(apres!)}, pour les prochaines cartes.',
      action: ActionNotification(
        libelle: 'Annuler',
        icone: Icons.undo,
        faire: () async {
          await depot.reglerTypes(_idModule, avant);
          if (mounted) await _charger();
        },
      ),
    );
  }

  /// « Types de cartes » d'un module de documents (US-97 CA-3) : avant la génération, tous ; après, les exercices, que
  /// Strata tire des phrases déjà là.
  Future<void> _choisirTypesDocuments() async {
    final depot = DepotMots(widget.depotModules.base);
    final propres = await depot.typesChoisis(_idModule);
    if (!mounted) return;
    final avant = _typesDocuments!;
    var apres = avant;
    await ouvrirVoletTypesDocuments(
      context,
      coches: avant,
      alternes: _cours!.alternerTypes,
      generees: !_module.modifiable,
      auChangement: (codes) async {
        apres = codes;
        await depot.reglerTypes(_idModule, codes);
        await _charger();
      },
    );
    if (!mounted || apres.join(',') == avant.join(',')) return;
    signaler(
      context,
      'Types de cartes : ${texteTypesDocuments(apres)}.',
      action: ActionNotification(
        libelle: 'Annuler',
        icone: Icons.undo,
        faire: () async {
          await depot.reglerTypes(_idModule, propres);
          if (mounted) await _charger();
        },
      ),
    );
  }

  /// « Ajouter » de la barre du bas : l'écran « Mots » du module ; au retour, la fiche à jour (US-50 CA-2).
  Future<void> _ouvrirMots(Module module, {bool saisie = true}) async {
    final cours = _cours;
    if (cours == null || !module.deMots) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EcranMots(
          moduleId: module.id,
          nomModule: module.nom,
          nomCours: cours.nom,
          langue: nomLangue(cours.langueApprise!),
          depot: DepotMots(widget.depotModules.base),
          generateur: widget.generateur,
          saisie: saisie,
        ),
      ),
    );
    await _charger();
  }

  /// Le nom, modifiable dans tous les états sauf pendant une génération (CA-15, US-80 CA-4).
  Widget _champNom() {
    return TextField(
      controller: _nom,
      style: styleChamp,
      enabled: _enLecture == null && !_enregistrement,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _enregistrer(),
      onChanged: (_) => setState(() => _erreurNom = null),
      decoration: InputDecoration(labelText: 'Nom du module', errorText: _erreurNom, errorMaxLines: 2),
    );
  }

  /// Barre fixée en bas de l'écran, qui change selon ce qu'on fait (CA-14, choix de l'utilisateur, 26/11) :
  /// « Annuler / Enregistrer » dès qu'un champ du module change ; sinon l'action du moment : « Générer »
  /// (US-05, seulement avec au moins une ressource, CA-5), « Arrêter » pendant la génération, « Vérifier » une
  /// fois les cartes générées (ouvre la vérification avec US-07) ; pas de barre s'il n'y en a aucune.
  Widget? _barre() {
    if (_modifie) {
      return BarreAnnulerEnregistrer(annuler: _annuler, enregistrer: _enregistrer, occupe: _enregistrement);
    }
    if (_infos == null) return null;
    final generateur = widget.generateur;
    final etat = _module.etatPreparation;
    // « Cartes » ouvre l'écran 9 (US-09 CA-1) : à côté de « Vérifier » pour un module généré, puis une fois le module
    // validé (maquette de l'écran 9, cas A1).
    final cartes = etat == EtatPreparation.genere || (etat == EtatPreparation.valide && _module.nbCartesGenerees > 0);
    // Pendant une génération, « Arrêter », plein : l'action du moment, après « Cartes » à contour s'il y en a, comme
    // à l'ouverture d'un module (retours du 18/12 ; « Arrêter » seul à contour déroutait). En différé, il annule la
    // demande (US-84 CA-4) ; aussi pour un module validé qui reçoit de nouveaux mots (essai du 10/12).
    final enAttente = _generation is GenerationEnAttente;
    if (generateur != null && (enAttente || _enGeneration)) {
      return _barreDe([
        if (cartes) (icone: Icons.list, nom: 'Cartes', faire: _voirCartes),
        (
          icone: Icons.stop_circle_outlined,
          nom: 'Arrêter',
          faire: enAttente
              ? () => generateur.annulerDiffere(widget.module.id)
              : () => generateur.arreter(widget.module.id),
        ),
      ], plein: true);
    }
    // « Ajouter » des mots, toujours sous la main dans un cours de langue (demande de l'utilisateur, 10/12) ; un
    // module dont les cartes attendent leur vérification n'en reçoit pas.
    final ajouter = _mots != null && etat != EtatPreparation.genere;
    // Un module généré, ou validé avec des cartes de nouveaux mots à vérifier (US-51 CA-4).
    final verifier = etat == EtatPreparation.genere || _module.nbAVerifier > 0;
    // Un cours de langue : dès qu'un mot attend ses cartes, même dans un module validé (US-51 CA-1) ; sinon, dès que
    // le module en préparation a une ressource (US-05 CA-5).
    final genererMots = generateur != null && (_mots?.any((m) => m.enAttente) ?? false);
    final generer =
        generateur != null &&
        !_deMots &&
        _module.modifiable &&
        (_ressources?.isNotEmpty ?? false) &&
        _enLecture == null;
    final actions = [
      if (cartes) (icone: Icons.list, nom: 'Cartes', faire: _voirCartes),
      if (ajouter) (icone: Icons.add, nom: 'Ajouter', faire: () => _ouvrirMots(_module)),
      if (verifier)
        (icone: Icons.fact_check_outlined, nom: 'Vérifier', faire: _verifier)
      else if (genererMots)
        (
          icone: Icons.auto_awesome,
          nom: 'Générer',
          faire: () => genererLesMots(context, generateur: generateur, moduleId: _idModule),
        )
      else if (generer)
        (icone: Icons.auto_awesome, nom: 'Générer', faire: _generer),
    ];
    return _barreDe(actions, plein: actions.length > 1 || !cartes);
  }

  /// La barre du bas, ses actions côte à côte : la dernière est l'action du moment, pleine si [plein], les autres à
  /// contour. À trois, des boutons plus serrés : leur nom reste entier.
  Widget? _barreDe(List<({IconData icone, String nom, VoidCallback faire})> actions, {required bool plein}) {
    if (actions.isEmpty) return null;
    final serre = actions.length > 2;
    final marges = serre ? const EdgeInsets.symmetric(horizontal: 6, vertical: 10) : null;
    const taille = Size.fromHeight(52);
    Widget bouton(({IconData icone, String nom, VoidCallback faire}) a, bool principal) {
      final icone = Icon(a.icone);
      final nom = serre ? FittedBox(fit: BoxFit.scaleDown, child: Text(a.nom)) : Text(a.nom);
      return principal
          ? FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: taille, padding: marges),
              onPressed: a.faire,
              icon: icone,
              label: nom,
            )
          : OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: taille, padding: marges),
              onPressed: a.faire,
              icon: icone,
              label: nom,
            );
    }

    if (actions.length == 1) return BarreUneAction(bouton: bouton(actions.single, plein));
    return BarreUneAction(
      bouton: Row(
        children: [
          for (final (i, a) in actions.indexed) ...[
            if (i > 0) SizedBox(width: serre ? 8 : 12),
            Expanded(child: bouton(a, plein && i == actions.length - 1)),
          ],
        ],
      ),
    );
  }
}

/// « 12, dont 3 en attente », « 2 en attente », « 5 », « Aucun ».
String _texteMots(List<Mot> mots) {
  if (mots.isEmpty) return 'Aucun';
  final enAttente = mots.where((m) => m.enAttente).length;
  if (enAttente == 0) return '${mots.length}';
  if (enAttente == mots.length) return '$enAttente en attente';
  return '${mots.length}, dont $enAttente en attente';
}

/// « 12 à vérifier », ou « À valider » une fois toutes vérifiées.
String _resteAVerifier(Module m) {
  final n = m.etatPreparation == EtatPreparation.genere ? m.nbCartesGenerees - m.nbCartesVerifiees : m.nbAVerifier;
  return n == 0 ? 'À valider' : '$n à vérifier';
}

String _sections(int n) => n == 1 ? '1 section' : '$n sections';

IconData _iconeType(String code) => switch (code) {
  'pdf' => Icons.picture_as_pdf_outlined,
  'notebook' => Icons.data_object,
  'markdown' => Icons.article_outlined,
  'photos' => Icons.photo_library_outlined,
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

const _moisCourts = [
  'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', //
  'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.',
];

/// Bloc « Progression » d'un module validé (US-17 CA-10) : la rétention en grand, une réglette qui la situe par
/// rapport aux seuils de 50 % (déblocage du suivant) et de 80 % (maîtrise), les cartes vues et retenues. Avant la
/// première carte révisée, il le dit au lieu d'afficher 0 % (CA-11).
class _Progression extends StatelessWidget {
  const _Progression({required this.module, this.maitrise});
  final Module module;

  /// Première maîtrise (« Maîtrisé depuis le 12 déc. »), dite seulement si le module est maîtrisé.
  final DateTime? maitrise;

  @override
  Widget build(BuildContext context) {
    final r = module.retention;
    if (!r.revise) {
      return KeyedSubtree(
        key: ValueKey('progression'),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.schedule, color: CouleursStrata.marine),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pas encore révisé',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Ce que vous retenez s’affichera après la première séance.',
                      style: TextStyle(fontSize: 14, color: CouleursStrata.texte),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    final depuis = module.etatProgression == EtatProgression.maitrise && maitrise != null
        ? 'Maîtrisé depuis le ${maitrise!.toLocal().day} ${_moisCourts[maitrise!.toLocal().month - 1]}'
        : null;
    return KeyedSubtree(
      key: const ValueKey('progression'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text.rich(
                  key: const ValueKey('retention'),
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${r.pourcentage} %',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontSize: 32, height: 36 / 32, color: CouleursStrata.marine),
                      ),
                      TextSpan(
                        text: '  retenu',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: CouleursStrata.texte),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                if (depuis != null)
                  Flexible(
                    child: Text(
                      depuis,
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            _Reglette(retention: r),
            const SizedBox(height: 6),
            Text(
              '${r.retenues} ${r.retenues > 1 ? 'cartes retenues' : 'carte retenue'} sur ${r.cartes}, '
              '${r.vues} déjà ${r.vues > 1 ? 'vues' : 'vue'}',
              style: TextStyle(fontSize: 14, color: CouleursStrata.texte),
            ),
          ],
        ),
      ),
    );
  }
}

/// La jauge de ce qui est retenu : vert foncé, devant les cartes vues en vert pâle ; sans les repères des seuils (US-63
/// CA-3).
class _Reglette extends StatelessWidget {
  const _Reglette({required this.retention});
  final Retention retention;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'Retenu ${retention.pourcentage} %, cartes vues ${retention.pourcentageVues} %',
    child: ExcludeSemantics(
      child: LayoutBuilder(
        builder: (_, c) {
          final l = c.maxWidth;
          return SizedBox(
            key: const ValueKey('reglette'),
            height: 18,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 4,
                  height: 10,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: CouleursStrata.grisClair,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: CouleursStrata.filet),
                    ),
                  ),
                ),
                // Les cartes vues en vert pâle, derrière la rétention (US-28 CA-2).
                Positioned(
                  left: 0,
                  top: 4,
                  height: 10,
                  width: l * retention.valeurVues,
                  child: DecoratedBox(
                    key: const ValueKey('reglette-vues'),
                    decoration: BoxDecoration(color: CouleursStrata.vertVues, borderRadius: BorderRadius.circular(5)),
                  ),
                ),
                Positioned(
                  left: 0,
                  top: 4,
                  height: 10,
                  width: l * retention.valeur,
                  child: DecoratedBox(
                    key: const ValueKey('reglette-remplie'),
                    decoration: BoxDecoration(color: CouleursStrata.vertFonce, borderRadius: BorderRadius.circular(5)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

/// Bloc « Informations », en lecture seule : états en étiquettes, dates qui existent, cartes (US-03 CA-10).
class _Informations extends StatelessWidget {
  const _Informations({required this.infos, this.enGeneration = false, this.cours, this.modifierCours, this.mots});
  final InformationsModule infos;

  /// Première ligne : le cours, et son crayon qui ouvre la fiche du cours (US-25 CA-7).
  final Cours? cours;
  final VoidCallback? modifierCours;

  /// Les mots d'un module d'un cours de langue : leur nombre sous « Cartes » (remarque de l'utilisateur, 9/12).
  final List<Mot>? mots;

  /// Les cartes ne sont enregistrées qu'à la fin : pendant la génération, « Cartes » le dit plutôt que « Aucune ».
  final bool enGeneration;

  @override
  Widget build(BuildContext context) {
    final m = infos.module;
    final cartes = switch (m.etatPreparation) {
      _ when enGeneration => 'Génération en cours',
      // Vérification commencée, ou finie (plus aucune à vérifier, mais pas « Aucune ») : vérifiées sur le total.
      EtatPreparation.genere when m.nbCartesVerifiees > 0 =>
        '${m.nbCartesVerifiees} ${m.nbCartesVerifiees > 1 ? 'vérifiées' : 'vérifiée'} sur ${m.nbCartesGenerees}',
      _ when m.sansCarte => 'Aucune (sans carte)',
      _ when m.nbCartes == 0 => 'Aucune',
      EtatPreparation.genere => '${m.nbCartes} à vérifier',
      _ => '${m.nbCartes} ${m.nbCartes > 1 ? 'actives' : 'active'}',
    };
    final lignes = <(String, Widget)>[
      if (cours case final c?)
        (
          'Cours',
          Row(
            key: const ValueKey('ligne-cours'),
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: valeurInfo(c.nom)),
              IconButton(
                tooltip: 'Modifier le cours',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                padding: EdgeInsets.zero,
                icon: Icon(Icons.edit_outlined, size: 22, color: CouleursStrata.marine),
                onPressed: modifierCours,
              ),
            ],
          ),
        ),
      // Une fois fixé, ce que contient un module d'un cours de langue se lit ici (US-97 CA-1).
      if (m.coursDeLangue && !m.contenuModifiable) ('Contenu', valeurInfo(ContenuModule.de(m).titre)),
      ('Préparation', EtiquetteEtat.preparation(m.etatPreparation)),
      // Comme le résumé du bloc : la progression ne vaut que pour un module validé (US-80 CA-3).
      if (m.etatPreparation == EtatPreparation.valide) ('Progression', EtiquetteEtat.progression(m.etatProgression)),
      ('Créé le', valeurInfo(dateEnClair(infos.creation))),
      if (infos.generation != null) ('Généré le', valeurInfo(dateEnClair(infos.generation!))),
      if (infos.deblocage != null) ('Débloqué le', valeurInfo(dateEnClair(infos.deblocage!))),
      if (infos.validation != null) ('Validé le', valeurInfo(dateEnClair(infos.validation!))),
      if (infos.premiereMaitrise != null) ('Maîtrisé le', valeurInfo(dateEnClair(infos.premiereMaitrise!))),
      ('Cartes', valeurInfo(cartes)),
      if (mots case final liste?) ...[
        ('Mots', valeurInfo(_texteMots([...liste.where((m) => !m.sujet)]))),
        if (liste.any((m) => m.sujet)) ('Grammaire', valeurInfo(_texteMots([...liste.where((m) => m.sujet)]))),
      ],
      // La fiabilité des cartes (US-10 CA-9) ; une fois le module révisé, elle n'apprend plus rien (US-17 CA-13).
      if (m.fiabilite case final f? when !m.retention.revise) ('Gardées à la vérification', valeurInfo(f.texte)),
    ];
    return LignesInfos(key: const ValueKey('informations-module'), lignes: lignes);
  }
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
        Icon(Icons.upload_file, size: 40, color: CouleursStrata.marine),
        const SizedBox(height: 8),
        Text('Aucun document', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: CouleursStrata.marine)),
        const SizedBox(height: 6),
        Text(
          'Ajoutez le cours à réviser : un fichier ou des photos de pages.',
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
    this.retirer,
    this.voir,
  });

  /// Un appui sur la ligne ouvre le texte de la ressource ; un chevron le montre.
  final VoidCallback? voir;

  final IconData icone;
  final String titre;
  final String? detail;
  final bool lecture;
  final bool refus;
  final VoidCallback? fermer;

  /// La poubelle au bout de la ligne, sans libellé (US-04, maquette de l'écran Module).
  final VoidCallback? retirer;

  @override
  Widget build(BuildContext context) {
    final ligne = _ligne(context);
    final ouvrir = voir;
    if (ouvrir == null) return ligne;
    return Semantics(
      button: true,
      hint: 'Voir le texte',
      child: InkWell(key: ValueKey('voir-$titre'), onTap: ouvrir, child: ligne),
    );
  }

  Widget _ligne(BuildContext context) => Container(
    color: refus ? CouleursStrata.dangerClair : null,
    padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
    constraints: const BoxConstraints(minHeight: 64),
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: refus
                ? (CouleursStrata.sombre ? CouleursStrata.dangerClair : const Color(0xFFFBE1DB))
                : CouleursStrata.grisClair,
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
                style: TextStyle(fontWeight: FontWeight.w700, color: CouleursStrata.texte),
              ),
              if (lecture) ...[
                Text('Lecture du fichier…', style: TextStyle(fontSize: 14, color: CouleursStrata.texte)),
                const Padding(padding: EdgeInsets.only(top: 6, right: 12), child: LinearProgressIndicator()),
              ] else if (detail != null)
                Text(
                  detail!,
                  style: TextStyle(fontSize: 14, color: refus ? CouleursStrata.dangerFonce : CouleursStrata.texte),
                ),
            ],
          ),
        ),
        if (voir != null) Icon(Icons.chevron_right, color: CouleursStrata.marine),
        if (retirer != null)
          Semantics(
            label: 'Retirer $titre',
            button: true,
            excludeSemantics: true,
            // Bouton rond à contour marine, comme les autres boutons de la charte, aligné à droite sur « Ajouter » (essai
            // du 29/11).
            child: IconButton.outlined(
              key: const ValueKey('retirer'),
              tooltip: 'Retirer',
              style: IconButton.styleFrom(
                foregroundColor: CouleursStrata.marine,
                side: BorderSide(color: CouleursStrata.marine, width: 1.5),
                minimumSize: const Size(48, 48),
              ),
              onPressed: retirer,
              icon: const Icon(Icons.delete_outline),
            ),
          ),
        if (fermer != null)
          IconButton(
            tooltip: 'Fermer le message',
            onPressed: fermer,
            icon: Icon(Icons.close, color: CouleursStrata.marine),
          )
        else
          const SizedBox(width: 8),
      ],
    ),
  );
}

/// Avancement de la génération, en tête de la fiche (état A8) : les trois étapes, la courante avec son rouet,
/// et le nombre de cartes déjà rédigées (US-05 CA-1).
class _Avancement extends StatelessWidget {
  const _Avancement({required this.etat, required this.sections, required this.ecoule, this.aide = _aideFiche});

  /// Depuis quand la génération est lancée (US-56 CA-10).
  final Duration Function() ecoule;
  final GenerationEnCours etat;
  final int sections;

  /// Ce qu'on peut faire pendant la génération : dit selon l'écran (fiche ou assistant, essai d'US-24).
  final String aide;

  static const _aideFiche = 'Vous pouvez quitter cet écran : la création continue.';
  static const aideAssistant =
      'Vous pouvez fermer l’assistant : la génération continue, et la fiche du module en suit l’avancement.';

  @override
  Widget build(BuildContext context) {
    String libelle(EtapeGeneration e) => switch (e) {
      // Un module de mots n'a pas de section.
      EtapeGeneration.preparation => sections == 0 ? 'Préparation des mots' : 'Préparation des ${_sections(sections)}',
      EtapeGeneration.redaction when e == etat.etape && etat.sujet != null =>
        etat.cartesRedigees == 0
            ? '« ${etat.sujet} » : l’IA réfléchit…'
            : '« ${etat.sujet} » : ${etat.cartesRedigees == 1 ? '1 carte' : '${etat.cartesRedigees} cartes'} sur $cartesParSujet',
      EtapeGeneration.redaction when e == etat.etape =>
        'Rédaction des cartes…${etat.cartesRedigees > 0 ? ' ${etat.cartesRedigees}' : ''}',
      _ => e.libelle,
    };
    Widget symbole(EtapeGeneration e) {
      if (e.index < etat.etape.index) {
        return Icon(Icons.check_circle, color: CouleursStrata.marine, semanticLabel: 'fait');
      }
      if (e == etat.etape) {
        return const SizedBox(
          width: 24,
          height: 24,
          child: Padding(padding: EdgeInsets.all(2), child: CircularProgressIndicator(strokeWidth: 2.5)),
        );
      }
      return Icon(Icons.radio_button_unchecked, color: CouleursStrata.gris, semanticLabel: 'à venir');
    }

    return CadreFiche(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Intelligence artificielle', style: Theme.of(context).textTheme.titleMedium)),
                _TempsEcoule(ecoule),
              ],
            ),
            const SizedBox(height: 10),
            for (final e in EtapeGeneration.values)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    symbole(e),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Semantics(
                        liveRegion: e == etat.etape,
                        child: Text(
                          libelle(e),
                          style: TextStyle(
                            fontSize: 15,
                            color: CouleursStrata.texte,
                            fontWeight: e == etat.etape ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Text(aide, style: TextStyle(fontSize: 14, color: CouleursStrata.texte)),
          ],
        ),
      ),
    );
  }
}

/// Le temps écoulé depuis le lancement, à la seconde (US-56 CA-10) ; hors des annonces du lecteur d'écran.
class _TempsEcoule extends StatefulWidget {
  const _TempsEcoule(this.ecoule);
  final Duration Function() ecoule;

  @override
  State<_TempsEcoule> createState() => _EtatTempsEcoule();
}

class _EtatTempsEcoule extends State<_TempsEcoule> {
  late final _minuteur = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _minuteur;
  }

  @override
  void dispose() {
    _minuteur.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final duree = dureeEnClair(widget.ecoule());
    return Text(
      duree,
      key: const ValueKey('temps-ecoule'),
      semanticsLabel: 'Temps écoulé : $duree',
      style: TextStyle(fontSize: 14, color: CouleursStrata.texte),
    );
  }
}

/// Erreur de génération (US-05 CA-6), même format rouge clair que les refus ; le module reste en préparation et
/// « Générer » relance. Clé absente ou refusée : un bouton mène aux Paramètres.
/// La génération en différé attend sa réponse (US-84 CA-4) : l'heure d'envoi, ce qu'on peut attendre.
class _EnAttente extends StatelessWidget {
  const _EnAttente(this.envoyee);
  final DateTime envoyee;

  @override
  Widget build(BuildContext context) => CadreFiche(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.schedule, color: CouleursStrata.marine),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Génération en différé, envoyée à ${envoyee.hour} h ${envoyee.minute.toString().padLeft(2, '0')}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'Les cartes arrivent en général en moins d’une heure, 24 h au plus. Une notification vous '
                  'préviendra ; vous pouvez fermer Strata.',
                  style: TextStyle(fontSize: 15, color: CouleursStrata.texte),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _ErreurGeneration extends StatelessWidget {
  const _ErreurGeneration({required this.message, required this.fermer, this.parametres});
  final String message;
  final VoidCallback fermer;
  final VoidCallback? parametres;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      decoration: BoxDecoration(
        color: CouleursStrata.dangerClair,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: CouleursStrata.danger.withValues(alpha: .4)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              parametres != null ? Icons.key_off_outlined : Icons.error_outline,
              color: CouleursStrata.danger,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(message, style: TextStyle(fontSize: 15, color: CouleursStrata.dangerFonce)),
                if (parametres != null) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: parametres,
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text('Paramètres'),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Fermer le message',
            onPressed: fermer,
            icon: Icon(Icons.close, color: CouleursStrata.marine),
          ),
        ],
      ),
    ),
  );
}

/// « Maintenant » ou « En différé » (US-84 CA-1), le même dans la fenêtre « Générer » de la fiche et à l'étape 3 de
/// l'assistant.
class ChoixDiffere extends StatelessWidget {
  const ChoixDiffere({super.key, required this.differee, required this.choisir});
  final bool differee;
  final ValueChanged<bool> choisir;

  /// La fin du récapitulatif : le délai, et le prix pour le différé.
  static String delai(bool differee) => differee
      ? 'moitié prix, prêtes en général en moins d’une heure (24 h au plus) ; une notification vous préviendra.'
      : 'une à deux minutes.';

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: SegmentedButton<bool>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(value: false, icon: Icon(Icons.bolt), label: Text('Maintenant')),
        ButtonSegment(value: true, icon: Icon(Icons.schedule), label: Text('En différé')),
      ],
      selected: {differee},
      onSelectionChanged: (choix) => choisir(choix.single),
    ),
  );
}
