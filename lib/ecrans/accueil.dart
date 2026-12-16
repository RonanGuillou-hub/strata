import 'dart:async';
import 'dart:math';

import 'package:flutter/widget_previews.dart';

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../donnees/cle_acces.dart';
import '../donnees/depot_mots.dart';
import '../donnees/langues.dart';
import '../donnees/criteres.dart';
import '../donnees/depot_couts.dart';
import '../donnees/depot_cours.dart';
import '../donnees/depot_generations.dart';
import '../donnees/depot_modules.dart';
import '../donnees/depot_parametres.dart';
import '../donnees/depot_ressources.dart';
import '../donnees/depot_seances.dart';
import '../donnees/echange_cours.dart';
import '../donnees/partage.dart';
import '../donnees/rappel.dart';
import '../donnees/sauvegarde.dart';
import '../donnees/service_ia.dart';
import '../donnees/service_lot.dart';
import '../donnees/tache_de_fond.dart';
import '../donnees/travail.dart';
import '../donnees/signalement.dart';
import '../regles/approfondisseur.dart';
import '../regles/generateur.dart';
import '../regles/generation_differee.dart';
import '../regles/flammes.dart' show Flammes;
import '../regles/prochain_cap.dart';
import '../theme/couleurs_strata.dart';
import '../theme/theme_strata.dart';
import 'archivage.dart';
import 'bandeau.dart';
import 'carte_cours.dart';
import 'carte_du_jour.dart';
import 'fil_seances.dart';
import 'fiche_cours.dart';
import 'mots.dart';
import 'fiche_module.dart';
import 'import_cours.dart';
import 'lancement.dart';
import 'menu_pilule.dart';
import 'modules_du_cours.dart';
import 'alerte_version.dart';
import 'notification.dart';
import 'onglet_progression.dart';
import 'parametres.dart';
import 'recherche.dart';
import 'partage.dart';
import 'seance.dart';
import 'flamme.dart';
import 'seance_revue.dart';
import 'selecteur_fichier.dart';
import 'titre_barre.dart';
import 'volet.dart' show ChoixVolet, TeteVolet;
import 'signalement.dart';
import 'selection_mot.dart';

/// Un cours tel que l'accueil le montre : ses modules, sa série du jour et sa prochaine révision.
class CoursDuJour {
  const CoursDuJour({
    required this.cours,
    this.modules = const [],
    this.serie = SerieDuJour.vide,
    this.revisable = false,
    this.prochaine,
    this.seance,
    this.journee,
    this.points = const {},
  });

  final Cours cours;

  /// La somme des paliers de chaque carte du cours dont on peut avoir besoin (série du jour, reste d'une séance),
  /// par identifiant : ce que vaut une séance, avant le multiplicateur des flammes (US-92 CA-5).
  final Map<int, int> points;

  /// Ce que valent les cartes [ids].
  int pointsDe(Iterable<int> ids) => ids.toSet().fold(0, (n, id) => n + (points[id] ?? 0));
  final List<Module> modules;
  final SerieDuJour serie;

  /// Le cours a des cartes actives dans un module débloqué, même si aucune n'est à réviser aujourd'hui.
  final bool revisable;
  final ProchaineRevision? prochaine;

  /// La séance d'aujourd'hui sur ce cours, en pause ou terminée (US-15) ; null s'il n'y en a pas encore.
  final SeanceOuverte? seance;

  /// Le cumul des séances terminées aujourd'hui sur ce cours (US-43 CA-5) ; null s'il n'y en a pas.
  final SeanceOuverte? journee;

  /// « N à réviser aujourd'hui » : la somme de ses modules, donc le même compte que leurs lignes (essai du 10/12).
  int get aReviser => modules.fold(0, (n, m) => n + m.cartesDuJour);
}

/// Ce que dit la carte du jour, tous cours confondus (US-11) : un bloc par cours à réviser ou à reprendre (CA-10,
/// CA-11, US-15 CA-8) ; sinon la séance terminée aujourd'hui (US-15 CA-9) ; sinon « Tout est à jour » et la
/// prochaine révision (CA-6) ; sinon, le module à faire avancer (CA-5). Une fois la séance du jour terminée, la
/// carte en donne le cumul de la journée, et le bloc « Encore » propose une séance de plus sur chaque cours qui a
/// encore des cartes (US-43), même si un autre cours reste à réviser (US-70) : sa série, ou ce qui reste de la séance
/// de plus en pause.
EtatDuJour etatDuJour(List<CoursDuJour> liste) {
  // Tous les cours archivés (US-36) : rien à réviser.
  if (liste.isEmpty) return const JourAJour(null);
  bool terminee(SeanceOuverte s) => s.terminee || s.restantes.estVide;
  final blocs = <BlocDuJour>[];
  for (final c in liste) {
    final s = c.seance;
    if (s == null) {
      if (!c.serie.estVide) blocs.add(BlocDuJour(c.cours, c.serie, points: c.pointsDe(c.serie.ids)));
    } else if (!terminee(s) && c.journee == null) {
      // Une séance commencée mais sans carte notée se relance comme une nouvelle : « Réviser ».
      blocs.add(
        BlocDuJour(c.cours, s.restantes, reprise: s.resultats.isEmpty ? null : s, points: c.pointsDe(s.restantes.ids)),
      );
    }
  }
  // Une séance de plus sur chaque cours terminé, même s'il en reste un autre à réviser (US-70).
  final encore = [
    for (final c in liste)
      if (c.journee != null)
        if (c.seance case final s? when !terminee(s))
          BlocDuJour(c.cours, s.restantes, reprise: s.resultats.isEmpty ? null : s, points: c.pointsDe(s.restantes.ids))
        else if (!c.serie.estVide)
          BlocDuJour(c.cours, c.serie, points: c.pointsDe(c.serie.ids)),
  ];
  if (blocs.isNotEmpty) return JourAReviser(blocs, encore: encore);
  final terminees = [
    for (final c in liste)
      if (c.journee case final j?) (c.cours, j, c.prochaine),
  ];
  if (terminees.isNotEmpty) {
    return JourTermine(terminees, encore: encore);
  }
  final revisables = liste.where((c) => c.revisable).toList();
  if (revisables.isNotEmpty) {
    final prochaines = [for (final c in revisables) ?c.prochaine]..sort((a, b) => a.jour.compareTo(b.jour));
    if (prochaines.isEmpty) return const JourAJour(null);
    final jour = prochaines.first.jour;
    final nb = prochaines.where((p) => p.jour == jour).fold(0, (n, p) => n + p.nbCartes);
    return JourAJour(ProchaineRevision(jour: jour, nbCartes: nb));
  }
  Module? aFaire(CoursDuJour c) =>
      c.modules.where((m) => m.etatPreparation == EtatPreparation.genere).firstOrNull ??
      c.modules.where((m) => m.etatPreparation == EtatPreparation.enPreparation).firstOrNull;
  final choisi = liste.firstWhere((c) => aFaire(c) != null, orElse: () => liste.first);
  return JourEnAttente(choisi.cours, aFaire(choisi));
}

/// Écran 1, Accueil (maquette de l'accueil, validée le 27/11/2026, US-11) : barre marine avec le titre de l'onglet
/// et les paramètres ; onglet Révisions (la carte du jour) et onglet Cours (la liste des cours, « Ajouter ») ;
/// menu flottant en pilule en bas. Le fil des séances (US-26) et le bandeau (US-18) viendront plus tard.
class EcranAccueil extends StatefulWidget {
  const EcranAccueil({
    super.key,
    required this.depotCours,
    required this.depotModules,
    required this.depotSeances,
    required this.depotCle,
    required this.depotParametres,
    this.serviceIa,
    this.serviceLot,
    this.fond,
    this.horloge = DateTime.now,
    this.melange,
    this.remplacerBase,
    this.rappels,
    this.partagerCours,
    this.choisirCours,
  });

  final DepotCours depotCours;
  final DepotModules depotModules;
  final DepotSeances depotSeances;
  final DepotCle depotCle;
  final DepotParametres depotParametres;

  /// Service d'IA de la génération (US-05) : par internet, ou une doublure dans les tests.
  final ServiceIa? serviceIa;

  /// Service par lot et tâche de fond de la génération en différé (US-84) : ceux d'Android quand [serviceIa] est
  /// celui d'internet ; dans les tests, absents (seulement « Maintenant ») ou des doublures.
  final ServiceLot? serviceLot;
  final TacheDeFond? fond;

  /// L'instant présent (date de la carte du jour) : l'heure du téléphone, ou une heure fixe dans les tests.
  final DateTime Function() horloge;

  /// Le hasard qui mélange l'ordre de passage des cartes d'une séance (US-73) ; null dans les tests : l'ordre de la
  /// série.
  final Random? melange;

  /// Remplace les données par une sauvegarde et rouvre l'application (US-34 CA-4) ; sans lui, Paramètres n'a pas
  /// de section « Sauvegarde des données ».
  final Future<void> Function(Uint8List octets, ContenuSauvegarde contenu)? remplacerBase;

  /// Le rappel du matin (US-35) : reprogrammé à chaque chargement de l'accueil, donc à l'ouverture et en fin de
  /// séance ; sans lui, Paramètres n'a pas de section « Rappel du matin ».
  final Rappels? rappels;

  /// Le partage d'Android pour « Partager le cours », et le sélecteur de fichiers pour « Importer un cours »
  /// (US-86) ; des doublures dans les tests.
  final PartagerCours? partagerCours;
  final ChoisirFichier? choisirCours;

  @override
  State<EcranAccueil> createState() => _EtatAccueil();
}

class _EtatAccueil extends State<EcranAccueil> {
  List<CoursDuJour>? _cours;

  /// Les cours archivés, que montrent les filtres « Tous » et « Archivés » de l'onglet Cours (US-36 CA-3).
  var _archives = const <CoursDuJour>[];

  /// Les critères de réussite de chaque cours, pour l'onglet Progression (US-19).
  var _criteres = const <CriteresCours>[];
  ({int cartes, int justes}) _revisions7 = (cartes: 0, justes: 0);
  var _revisionsParCours = const <int, ({int cartes, int justes})>{};
  var _onglet = Onglet.revisions;

  /// Le fil des séances passées, chargé par pages (US-26 CA-2), et la durée moyenne d'une carte (CA-7).
  var _fil = <SeanceDuFil>[];

  /// Les cours dont la séance terminée aujourd'hui est dans le fil (US-26 CA-5).
  var _finisDuJour = const <int>{};
  var _finDuFil = false;
  var _suiteEnCours = false;
  Duration? _dureeParCarte;
  static const _page = 20;

  /// Le bandeau : séances des 7 derniers jours, et le choix de l'apprenant de le réduire (US-18).
  var _seances7 = 0;
  Flammes? _flammes;
  var _bandeauReduit = false;

  /// La génération des cartes vit aussi longtemps que l'accueil, c'est-à-dire que l'application (US-05 CA-11).
  /// Chaque réponse du service est notée, pour le coût du mois (US-78 CA-3).
  late final _service = ServiceIaCompte(widget.serviceIa ?? ServiceIaHttp(), DepotCouts(widget.depotModules.base));
  late final _generateur = Generateur(
    base: widget.depotModules.base,
    service: _service,
    depotCle: widget.depotCle,
    travail: TravailAndroid(),
    lots: widget.serviceLot ?? (widget.serviceIa == null ? ServiceLotHttp() : null),
    fond: widget.fond ?? (widget.serviceIa == null ? const TacheDeFondAndroid() : null),
  );

  /// Les lots en attente sont vérifiés au retour sur l'application et chaque minute tant qu'elle est à l'écran
  /// (US-84 CA-2) ; la tâche de fond prend le relais quand elle est fermée.
  late final _retour = AppLifecycleListener(onResume: _verifierLots);
  Timer? _minute;

  Future<void> _verifierLots() async {
    await _generateur.verifierLots();
    if (mounted) _charger();
  }

  /// L'approfondissement d'une carte en séance (US-48), par le même service et la même clé que la génération.
  late final _approfondisseur = Approfondisseur(
    base: widget.depotModules.base,
    service: _service,
    depotCle: widget.depotCle,
  );

  @override
  void initState() {
    super.initState();
    // Une génération restée « en cours » a été coupée par la fermeture de l'application (US-05 CA-7).
    DepotGenerations(widget.depotModules.base).nettoyerInterrompues();
    // Les lots partis en différé : retrouvés, puis vérifiés (US-84 CA-2, CA-4).
    if (_generateur.differePropose) {
      _generateur.chargerAttentes().then((_) => _verifierLots());
      _retour;
      _minute = Timer.periodic(const Duration(minutes: 1), (_) {
        if (_generateur.enAttente) _verifierLots();
      });
    }
    _charger();
    // Un texte partagé par une autre application, au lancement ou pendant que Strata est ouverte (US-55).
    _partage.ecouter(_recevoirPartage);
    _recevoirPartage();
    // Une version plus récente connue à l'ouverture, annoncée une fois (US-44 CA-2, CA-5).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) annoncerMiseAJour(context);
    });
  }

  @override
  void dispose() {
    _minute?.cancel();
    _finMiseEnAvant?.cancel();
    if (_generateur.differePropose) _retour.dispose();
    super.dispose();
  }

  final _partage = const Partage();
  Route<String>? _ecranPartage;

  /// « Ajouter un mot » par-dessus l'écran ouvert, puis retour à l'application d'où vient le texte (US-55).
  Future<void> _recevoirPartage() async {
    // Un fichier « .strata » touché ou partagé : son aperçu, avant l'import (US-86 CA-3).
    if (await _partage.prendreFichier() case final f?) {
      await _importer(f.nom, f.octets);
      return;
    }
    final texte = await _partage.prendre();
    if (texte == null || !mounted) return;
    final navigateur = Navigator.of(context);
    // Un partage précédent, resté ouvert : le nouveau le remplace.
    if (_ecranPartage case final ancien? when ancien.isActive) navigateur.removeRoute(ancien);
    var versCours = false;
    final route = _ecranPartage = MaterialPageRoute<String>(
      builder: (_) => EcranPartage(
        texte: texte,
        depotCours: widget.depotCours,
        depotModules: widget.depotModules,
        ouvrirCours: () {
          versCours = true;
          navigateur.popUntil((r) => r.isFirst);
        },
      ),
    );
    final message = await navigateur.push(route);
    if (_ecranPartage != route) return; // remplacé
    _ecranPartage = null;
    if (versCours) {
      if (mounted) setState(() => _onglet = Onglet.cours);
      return;
    }
    await _partage.fermer(message);
    if (mounted) await _charger();
  }

  Future<void> _charger() async {
    final seances = widget.depotSeances;
    final liste = <CoursDuJour>[];
    for (final c in await widget.depotCours.lister()) {
      // La séance du jour terminée, la série est celle d'une séance de plus (US-43 CA-2).
      final journee = await seances.journee(c.id);
      final serie = journee == null ? await seances.serieDuJour(c.id) : await seances.serieDePlus(c.id);
      final seance = await seances.seanceDuJour(c.id);
      liste.add(
        CoursDuJour(
          cours: c,
          modules: await widget.depotModules.lister(c.id),
          serie: serie,
          revisable: await seances.revisable(c.id),
          prochaine: await seances.prochaineRevision(c.id),
          seance: seance,
          journee: journee,
          // Ce que vaut chaque carte, pour le gain de flammes annoncé (US-92 CA-5).
          points: await seances.paliersDe([...serie.ids, ...?seance?.restantes.ids]),
        ),
      );
    }
    final archives = [
      for (final c in await widget.depotCours.listerArchives())
        CoursDuJour(cours: c, modules: await widget.depotModules.lister(c.id)),
    ];
    final criteres = await DepotCriteres(widget.depotModules.base).lire();
    final revisions7 = await seances.revisionsSur7Jours();
    final revisionsParCours = await seances.revisionsSur7JoursParCours();
    // Un autre cours reste à réviser : la carte du jour ne montre que lui, et les séances terminées aujourd'hui
    // rejoignent le fil (US-26 CA-5).
    final finis = etatDuJour(liste) is JourTermine
        ? const <int>{}
        : {
            for (final c in liste)
              if (c.journee != null) c.cours.id,
          };
    final fil = await seances.fil(limite: _page, finisDuJour: finis);
    final duree = await seances.dureeParCarte();
    final seances7 = await seances.seancesSur7Jours();
    final flammes = await seances.flammes();
    final reduit = await widget.depotParametres.bandeauReduit();
    if (mounted) {
      setState(() {
        _cours = liste;
        _archives = archives;
        _criteres = criteres;
        _revisions7 = revisions7;
        _revisionsParCours = revisionsParCours;
        _seances7 = seances7;
        _flammes = flammes;
        _bandeauReduit = reduit;
        _fil = fil;
        _finisDuJour = finis;
        _finDuFil = fil.length < _page;
        _dureeParCarte = duree;
      });
    }
    // Le texte et l'image d'un rappel sont fixés à la programmation : on les refait à chaque chargement (US-35).
    widget.rappels?.reprogrammer().catchError((Object e) => debugPrint('US-35 reprogrammation : $e'));
  }

  /// Les séances plus anciennes, quand on remonte le fil (US-26 CA-2).
  Future<void> _chargerSuite() async {
    if (_finDuFil || _suiteEnCours) return;
    _suiteEnCours = true;
    final suite = await widget.depotSeances.fil(depuis: _fil.length, limite: _page, finisDuJour: _finisDuJour);
    _suiteEnCours = false;
    if (mounted) {
      setState(() {
        _fil = [..._fil, ...suite];
        _finDuFil = suite.length < _page;
      });
    }
  }

  /// « + » de l'onglet Cours ou « Créer » de l'accueil sans cours : la fiche du cours, vide (US-38 CA-1).
  Future<void> _ajouter() async {
    // Rechargée dans tous les cas : le cours a pu être enregistré puis quitté par le retour d'Android, qui ne
    // rend pas de résultat (US-38 CA-3).
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EcranFicheCours(
          depotCours: widget.depotCours,
          depotModules: widget.depotModules,
          ouvrirModules: _ouvrirCours,
          ajouterModule: _ajouterModule,
          fournisseur: _fournisseur,
        ),
      ),
    );
    await _charger();
  }

  /// « + » de l'onglet Cours (US-86 CA-3) : « Créer un cours » ou « Importer un cours ».
  Future<void> _plus() async {
    final choix = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (contexte) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const TeteVolet('Ajouter un cours'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ChoixVolet(
                  icone: Icons.add,
                  libelle: 'Créer un cours',
                  explication: 'Un cours vide, à remplir de vos modules.',
                  choisir: () => Navigator.of(contexte).pop(false),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ChoixVolet(
                  icone: Icons.download,
                  libelle: 'Importer un cours',
                  explication: 'Un fichier « .strata » reçu d’un autre Strata, ses cartes prêtes à réviser.',
                  choisir: () => Navigator.of(contexte).pop(true),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (choix == false) await _ajouter();
    if (choix == true) {
      final fichier = await (widget.choisirCours ?? choisirAvecAndroid)();
      if (fichier != null) await _importer(fichier.nom, fichier.octets);
    }
  }

  /// Le cours importé, entouré de vert un instant (US-86 CA-4).
  int? _misEnAvant;
  Timer? _finMiseEnAvant;

  /// L'aperçu d'un fichier reçu, puis l'import (US-86 CA-3, CA-4).
  Future<void> _importer(String nomFichier, Uint8List octets) async {
    if (!mounted) return;
    final importe = await Navigator.of(context).push<CoursImporte>(
      MaterialPageRoute(
        builder: (_) => EcranImportCours(base: widget.depotModules.base, nomFichier: nomFichier, octets: octets),
      ),
    );
    if (importe == null || !mounted) return;
    setState(() {
      _onglet = Onglet.cours;
      _misEnAvant = importe.id;
    });
    await _charger();
    if (!mounted) return;
    signaler(context, annonceImport(importe));
    _finMiseEnAvant?.cancel();
    _finMiseEnAvant = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _misEnAvant = null);
    });
  }

  /// « Partager le cours » (US-86 CA-1) : le fichier « Python.strata », par le partage d'Android.
  Future<void> _partagerCours(Cours cours) async {
    final octets = await exporterCours(widget.depotModules.base, cours.id);
    final nom = '${cours.nom.replaceAll(RegExp(r'[\\/:*?"<>|]'), '-')}.strata';
    final (sujet, texte) = messagePartage(cours.nom, nom, octets);
    await (widget.partagerCours ??
        (n, o, {required sujet, required texte}) => partagerAvecAndroid(
          n,
          o,
          titre: 'Partager un cours',
          sujet: sujet,
          texte: texte,
        ))(nom, octets, sujet: sujet, texte: texte);
  }

  /// Le fournisseur de la clé, pour nommer les modèles sur la fiche du cours (US-49 CA-4).
  /// Un coffre illisible ne doit pas empêcher d'ouvrir la fiche : le volet ne dit alors que les gammes.
  Future<Fournisseur?> _fournisseur() async {
    try {
      return (await widget.depotCle.lire())?.fournisseur;
    } on Exception {
      return null;
    }
  }

  /// « Ajouter module » de la fiche d'un cours sans module : l'assistant (US-38 CA-4, CA-5).
  Future<void> _ajouterModule(Cours cours) => lancerAssistantModule(
    context,
    coursId: cours.id,
    depotModules: widget.depotModules,
    generateur: _generateur,
    parametres: _parametres,
  );

  Future<void> _ouvrirCours(Cours cours) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EcranModulesDuCours(
          cours: cours,
          depotModules: widget.depotModules,
          generateur: _generateur,
          parametres: _parametres,
          depotParametres: widget.depotParametres,
        ),
      ),
    );
    await _charger();
  }

  /// Où iront les mots du cours (US-50 CA-1) : le module courant, sinon un module à créer.
  Future<String> _ouIrontLesMots(Cours cours) async {
    final mots = DepotMots(widget.depotModules.base);
    if (await mots.moduleCourant(cours.id) case final m?) return 'Dans ${m.nom}, le module en cours.';
    return 'Dans un nouveau module, ${await mots.nomNouveauModule(cours.id)}.';
  }

  /// « Ajouter des mots » : l'écran « Mots » du module courant, créé s'il n'y en a pas (US-50 CA-1).
  Future<void> _ajouterMots(Cours cours) async {
    final mots = DepotMots(widget.depotModules.base);
    final module =
        await mots.moduleCourant(cours.id) ??
        await widget.depotModules.creer(coursId: cours.id, nom: await mots.nomNouveauModule(cours.id));
    if (!mounted) return;
    int? lance;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EcranMots(
          moduleId: module.id,
          nomModule: module.nom,
          nomCours: cours.nom,
          langue: nomLangue(cours.langueApprise!),
          depot: mots,
          generateur: _generateur,
          lance: (id) => lance = id,
        ),
      ),
    );
    // « Générer » : la fiche du module, qui montre la génération en cours (US-51 CA-1).
    if (lance case final id?) {
      final module = (await widget.depotModules.lister(cours.id)).where((m) => m.id == id).firstOrNull;
      if (module != null && mounted) return _ouvrirModule(cours, module);
    }
    await _charger();
  }

  /// « Modifier » dans le volet d'un cours : sa fiche, d'où « Modules » ouvre la liste des modules (US-25 CA-2).
  Future<void> _modifierCours(Cours cours) async {
    await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => EcranFicheCours(
          cours: cours,
          depotCours: widget.depotCours,
          depotModules: widget.depotModules,
          ouvrirModules: _ouvrirCours,
          ajouterModule: _ajouterModule,
          fournisseur: _fournisseur,
        ),
      ),
    );
    await _charger();
  }

  /// « Vérifier » ou « Ouvrir » de la carte du jour : la fiche du module à faire avancer (US-11 CA-5).
  Future<void> _ouvrirModule(Cours cours, Module? module) async {
    if (module == null) return _ouvrirCours(cours);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EcranFicheModule(
          module: module,
          depotModules: widget.depotModules,
          depotRessources: DepotRessources(widget.depotModules.base),
          generateur: _generateur,
          parametres: _parametres,
        ),
      ),
    );
    await _charger();
  }

  /// « Réviser » : la série du jour est composée maintenant, au lancement, puis ne change plus (US-11 CA-1, RG-26) ;
  /// la séance est créée dès l'appui (US-12, choix du 29/11/2026). « Reprendre » rouvre la séance du jour, à la
  /// première carte non notée (US-15 CA-6). La séance du jour terminée, « Réviser » du bloc « Encore » en commence
  /// une de plus, sur les cartes pas encore révisées aujourd'hui (US-43 CA-2, CA-3).
  Future<void> _reviser(Cours cours) async {
    final depot = widget.depotSeances;
    var seance = await depot.seanceDuJour(cours.id);
    if (seance == null || seance.terminee || seance.restantes.estVide) {
      final serie = seance == null ? await depot.serieDuJour(cours.id) : await depot.serieDePlus(cours.id);
      if (!serie.estVide) {
        await depot.commencer(cours.id, serie);
        seance = await depot.seanceDuJour(cours.id);
      }
    }
    if (!mounted) return;
    if (seance != null && !seance.terminee) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => EcranSeance(
            cours: cours,
            depot: depot,
            seance: seance!,
            melange: widget.melange,
            approfondisseur: _approfondisseur,
            ajouterMot: ajouterMotDuCours(cours, widget.depotModules),
          ),
        ),
      );
    }
    await _charger();
  }

  /// « Archiver » du volet d'un cours, après confirmation (US-36 CA-1, CA-2) ; la notification propose « Annuler ».
  Future<void> _archiverCours(Cours cours) async {
    final oui = await demanderArchivage(
      context,
      nom: cours.nom,
      explication:
          'Le cours sort de l’onglet Cours, des séances et de la carte du jour. Ses modules, ses cartes et ses '
          'séances passées sont gardés : vous pourrez le réactiver.',
    );
    if (!oui) return;
    await widget.depotCours.archiver(cours.id);
    await _charger();
    if (!mounted) return;
    signaler(
      context,
      'Cours archivé',
      icone: Icons.inventory_2_outlined,
      action: ActionNotification(
        libelle: 'Annuler',
        icone: Icons.undo,
        faire: () => _reactiverCours(cours, annoncer: false),
      ),
    );
  }

  /// « Réactiver » du volet d'un cours archivé (US-36 CA-3).
  Future<void> _reactiverCours(Cours cours, {bool annoncer = true}) async {
    await widget.depotCours.reactiver(cours.id);
    await _charger();
    if (annoncer && mounted) signaler(context, 'Cours réactivé', icone: Icons.unarchive_outlined);
  }

  /// La séance revue d'un jour sur un cours (US-31 CA-1), en lecture seule : rien à recharger au retour.
  Future<void> _revoir(DateTime jour, int coursId, String nomCours) async {
    final cours = await widget.depotCours.lire(coursId);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EcranSeanceRevue(
          depot: widget.depotSeances,
          jour: jour,
          coursId: coursId,
          nomCours: nomCours,
          ajouterMot: ajouterMotDuCours(cours, widget.depotModules),
        ),
      ),
    );
  }

  /// Le signalement (US-41) apprend de l'accueil le service de la clé et la dernière erreur de génération (CA-4).
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final signalement = PorteSignalement.de(context);
    if (signalement == null) return;
    signalement.service = () async {
      final cle = await widget.depotCle.lire();
      return serviceDeCle(cle, modele: cle == null ? null : await widget.depotParametres.modele(cle.fournisseur));
    };
    signalement.derniereErreur = () => _generateur.derniereCause?.libelle;
  }

  Future<void> _parametres() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => EcranParametres(
        depotCouts: DepotCouts(widget.depotModules.base),
        depotCle: widget.depotCle,
        depotParametres: widget.depotParametres,
        depotSauvegarde: widget.remplacerBase == null
            ? null
            : DepotSauvegarde(widget.depotModules.base, horloge: widget.horloge),
        remplacer: widget.remplacerBase,
        horloge: widget.horloge,
        rappels: widget.rappels,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => VueAccueil(
    cours: _cours,
    onglet: _onglet,
    choisirOnglet: (o) => setState(() => _onglet = o),
    aujourdhui: widget.horloge(),
    ajouter: _ajouter,
    plus: _plus,
    partagerCours: _partagerCours,
    misEnAvant: _misEnAvant,
    ouvrirCours: _ouvrirCours,
    modifierCours: _modifierCours,
    ajouterMots: (ou: _ouIrontLesMots, ouvrir: _ajouterMots),
    ouvrirModule: _ouvrirModule,
    reviser: _reviser,
    revoir: _revoir,
    coursArchives: _archives,
    criteres: _criteres,
    revisions7Jours: _revisions7,
    revisionsParCours: _revisionsParCours,
    archiverCours: _archiverCours,
    reactiverCours: _reactiverCours,
    parametres: _parametres,
    chercher: () =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => EcranRecherche(base: widget.depotModules.base))),
    fil: _fil,
    chargerSuite: _chargerSuite,
    dureeParCarte: _dureeParCarte,
    seancesSur7Jours: _seances7,
    flammes: _flammes,
    bandeauReduit: _bandeauReduit,
    basculerBandeau: () {
      setState(() => _bandeauReduit = !_bandeauReduit);
      widget.depotParametres.reglerBandeau(reduit: _bandeauReduit);
    },
  );
}

/// Ce que montre l'accueil, sans accès à la base (sert aussi aux aperçus dans VS Code).
/// [cours] vaut null pendant le chargement.
class VueAccueil extends StatelessWidget {
  const VueAccueil({
    super.key,
    required this.cours,
    required this.ajouter,
    required this.aujourdhui,
    this.plus,
    this.partagerCours,
    this.misEnAvant,
    this.onglet = Onglet.revisions,
    this.choisirOnglet,
    this.ouvrirCours,
    this.modifierCours,
    this.ajouterMots,
    this.ouvrirModule,
    this.reviser,
    this.parametres,
    this.chercher,
    this.fil = const [],
    this.chargerSuite,
    this.dureeParCarte,
    this.seancesSur7Jours = 0,
    this.flammes,
    this.bandeauReduit = false,
    this.basculerBandeau,
    this.revoir,
    this.coursArchives = const [],
    this.criteres = const [],
    this.revisions7Jours = (cartes: 0, justes: 0),
    this.revisionsParCours = const {},
    this.archiverCours,
    this.reactiverCours,
  });

  final List<CoursDuJour>? cours;

  /// Les cours archivés, que montrent les filtres de l'onglet Cours (US-36 CA-3) ; « Archiver » et « Réactiver » du
  /// volet d'un cours (CA-1, CA-3).
  final List<CoursDuJour> coursArchives;

  /// Les critères de réussite de chaque cours, pour l'onglet Progression (US-19).
  final List<CriteresCours> criteres;

  /// Les cartes révisées ces 7 derniers jours, et les justes parmi elles (US-19 CA-7).
  final ({int cartes, int justes}) revisions7Jours;

  /// Les mêmes, par cours (US-19 CA-3).
  final Map<int, ({int cartes, int justes})> revisionsParCours;
  final void Function(Cours)? archiverCours;
  final void Function(Cours)? reactiverCours;

  /// Le bandeau (US-18) : les séances des 7 derniers jours, le choix de le réduire, et l'appui qui le bascule.
  final int seancesSur7Jours;

  /// Les flammes (US-92) : la flamme du haut, le gain des séances ; null pendant le chargement.
  final Flammes? flammes;
  final bool bandeauReduit;
  final VoidCallback? basculerBandeau;

  /// Les séances passées, de la plus récente à la plus ancienne (US-26).
  final List<SeanceDuFil> fil;

  /// Charge les séances plus anciennes quand on arrive en haut du fil (US-26 CA-2).
  final VoidCallback? chargerSuite;

  /// Durée moyenne d'une carte dans les séances passées, pour la durée estimée de la séance (US-26 CA-7).
  final Duration? dureeParCarte;
  final Onglet onglet;
  final ValueChanged<Onglet>? choisirOnglet;
  final DateTime aujourdhui;
  final VoidCallback ajouter;

  /// Le « + » de l'onglet Cours : « Créer » ou « Importer » (US-86 CA-3) ; à défaut, [ajouter].
  final VoidCallback? plus;

  /// « Partager le cours » du volet d'un cours (US-86 CA-1).
  final void Function(Cours)? partagerCours;

  /// Le cours qui vient d'être importé, entouré de vert (US-86 CA-4).
  final int? misEnAvant;
  final void Function(Cours)? ouvrirCours;

  /// « Modifier » du volet d'un cours : sa fiche (US-25 CA-2).
  final void Function(Cours)? modifierCours;

  /// « Ajouter des mots » du volet d'un cours de langue (US-50 CA-1) : où ils iront, puis l'écran « Mots ».
  final ({Future<String> Function(Cours) ou, void Function(Cours) ouvrir})? ajouterMots;
  final void Function(Cours, Module?)? ouvrirModule;
  final void Function(Cours)? reviser;
  final VoidCallback? parametres;

  /// La loupe de l'onglet Cours : l'écran « Recherche » (US-85).
  final VoidCallback? chercher;

  /// Revoir la séance d'un jour sur un cours (US-31 CA-1) : depuis le fil ou la carte du jour terminée.
  final void Function(DateTime jour, int coursId, String nomCours)? revoir;

  @override
  Widget build(BuildContext context) {
    final liste = cours;
    // Pendant le chargement et sans cours, le logo reste à la place de l'écran de lancement (T-10 CA-6) :
    // il est posé sur tout l'écran, derrière la barre du haut, comme sur l'écran de lancement.
    // Tous les cours archivés : l'onglet Cours reste, pour les réactiver (US-36 CA-3).
    final vide = liste == null || (liste.isEmpty && coursArchives.isEmpty);
    final basMenu = 16 + MediaQuery.viewPaddingOf(context).bottom;
    return PopScope(
      // Retour d'Android (CA-8) : quitte l'application depuis Révisions, revient à Révisions depuis un autre onglet.
      canPop: onglet == Onglet.revisions,
      onPopInvokedWithResult: (sorti, _) {
        if (!sorti) choisirOnglet?.call(Onglet.revisions);
      },
      child: Scaffold(
        backgroundColor: vide ? CouleursStrata.blanc : CouleursStrata.grisClair,
        extendBodyBehindAppBar: vide,
        // Rien ne se tape ici : le clavier d'un autre écran, en se fermant, ne doit pas pousser le menu (essai d'US-53).
        resizeToAvoidBottomInset: false,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          // L'onglet Cours dit le total des modules et des cartes (US-30 CA-4).
          title: TitreBarre(
            onglet.libelle,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22, color: CouleursStrata.blanc),
            sousTitre: onglet == Onglet.cours && !vide
                ? resumeModulesCartes([for (final c in liste) ...c.modules])
                : null,
            cleSousTitre: const ValueKey('resume-cours'),
          ),
          actions: [
            // La loupe de l'onglet Cours ouvre la recherche dans les cartes (US-85 CA-1).
            if (onglet == Onglet.cours && !vide && chercher != null)
              IconButton(onPressed: chercher, tooltip: 'Chercher dans les cartes', icon: const Icon(Icons.search)),
            // La flamme et son nombre, sur les trois onglets (US-92 CA-4), toujours à la même place :
            // la loupe de l'onglet Cours s'ajoute à sa gauche (essai du 16/12).
            if (!vide && flammes != null)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: FlammeDuHaut(flammes: flammes!),
              ),
            IconButton(onPressed: parametres, tooltip: 'Paramètres', icon: const Icon(Icons.settings_outlined)),
            const BoutonSignaler(),
          ],
        ),
        body: Stack(
          children: [
            Positioned.fill(
              child: vide
                  ? MarqueStrata(
                      apparition: false,
                      ecart: 16,
                      remonter: liste == null ? 0 : remonterInvitation(context),
                      dessous: liste == null ? null : _Invitation(creer: ajouter),
                    )
                  : switch (onglet) {
                      Onglet.revisions => _Revisions(
                        etat: etatDuJour(liste),
                        bandeau: DonneesBandeau(
                          cartes: switch (etatDuJour(liste)) {
                            JourAReviser(:final blocs) => blocs.fold(0, (n, b) => n + b.serie.taille),
                            _ => 0,
                          },
                          seances: seancesSur7Jours,
                          cap: prochainCap([for (final c in liste) c.modules]),
                        ),
                        bandeauReduit: bandeauReduit,
                        basculerBandeau: basculerBandeau ?? () {},
                        aujourdhui: aujourdhui,
                        reviser: reviser ?? (_) {},
                        ouvrir: ouvrirModule ?? (_, _) {},
                        fil: fil,
                        chargerSuite: chargerSuite,
                        dureeParCarte: dureeParCarte,
                        revoir: revoir,
                        flammes: flammes,
                      ),
                      Onglet.cours => _ListeCours(
                        cours: liste,
                        archives: coursArchives,
                        archiver: archiverCours,
                        reactiver: reactiverCours,
                        ouvrir: ouvrirCours,
                        modifier: modifierCours,
                        ajouterMots: ajouterMots,
                        partager: partagerCours,
                        misEnAvant: misEnAvant,
                        bandeauReduit: bandeauReduit,
                        basculerBandeau: basculerBandeau ?? () {},
                      ),
                      Onglet.progression => OngletProgression(
                        criteres: criteres,
                        modules: {for (final c in liste) c.cours.id: c.modules},
                        revisions7Jours: revisions7Jours,
                        revisionsParCours: revisionsParCours,
                        bandeauReduit: bandeauReduit,
                        basculerBandeau: basculerBandeau ?? () {},
                      ),
                    },
            ),
            // Onglet Cours : le « + » flottant, en bas à droite au-dessus du menu, comme sur la liste des modules
            // (US-30 CA-6, demande de l'utilisateur du 30/11) ; icône seule, comme là-bas.
            if (!vide && onglet == Onglet.cours)
              Positioned(
                right: 16,
                bottom: basMenu + 64 + 12,
                child: FloatingActionButton(
                  onPressed: plus ?? ajouter,
                  tooltip: 'Ajouter un cours',
                  child: const Icon(Icons.add),
                ),
              ),
            // Sans cours, le menu n'aurait rien à proposer et cacherait « Créer », sous le logo centré (T-10 CA-6).
            if (!vide)
              Positioned(
                left: 0,
                right: 0,
                bottom: basMenu,
                child: Center(
                  child: MenuPilule(actif: onglet, choisir: choisirOnglet ?? (_) {}),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Aucun cours (cas A1, US-11 CA-12) : sous le logo et la devise (T-10 CA-6), comment commencer, et « Créer ».
/// Le chemin jusqu'à la première séance, sur l'accueil sans cours (US-40 CA-1) : il remplace la phrase d'invitation
/// d'US-01.
const cheminPremiereSeance = [
  'Créez un cours et un module.',
  'Ajoutez-y vos ressources.',
  'Strata en tire des cartes.',
  'Vérifiez-les, puis révisez.',
];

/// Ce qui tient sous le milieu de l'écran : demi-toque, nom, devise, puis le chemin (une ligne de 36 dp chacune) et
/// « Créer ». Sur un écran trop court, le bloc remonte d'autant, pour que « Créer » reste visible ; sinon la toque
/// reste à la place de celle de l'écran de lancement (T-10 CA-6).
double remonterInvitation(BuildContext context) {
  const sousLeMilieu =
      MarqueStrata.hauteurToque / 2 + 24 + MarqueStrata.hauteurNom + 20 + 28 + 16 + 4 * 36 + 6 + 40 + 16;
  final bas = MediaQuery.sizeOf(context).height - MediaQuery.paddingOf(context).bottom;
  return max(0, MarqueStrata.milieuEcran(context) + sousLeMilieu - bas);
}

/// Sous la devise : le chemin en quatre lignes numérotées, puis « Créer » (US-40 CA-1, US-11 CA-12).
class _Invitation extends StatelessWidget {
  const _Invitation({required this.creer});
  final VoidCallback creer;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, ligne) in cheminPremiereSeance.indexed)
            // Lu avec son numéro : « 1 sur 4, Créez un cours… » (US-40 CA-4).
            Semantics(
              key: ValueKey('chemin-$i'),
              label: '${i + 1} sur ${cheminPremiereSeance.length}, $ligne',
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: CouleursStrata.marine, shape: BoxShape.circle),
                      child: Text(
                        '${i + 1}',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: CouleursStrata.blanc),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          ligne,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: textes.bodyLarge?.copyWith(height: 1.3),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
          Center(
            child: FilledButton.icon(onPressed: creer, icon: const Icon(Icons.add), label: const Text('Créer')),
          ),
        ],
      ),
    );
  }
}

/// Onglet Révisions : en haut, le bandeau (US-18), dans le prolongement de la barre du haut ; dessous, le fil des
/// séances passées, qui descend jusqu'à la carte du jour, en bas au-dessus du menu (US-26, maquette de l'accueil,
/// cas A3). La liste part du bas : elle s'ouvre sur la carte du jour, que le lecteur d'écran lit en premier (CA-2,
/// CA-6) ; on remonte pour voir les séances plus anciennes, chargées au fil du défilement. Le bandeau se réduit
/// tout seul quand on remonte, et reprend l'état choisi quand on revient à la carte du jour (US-18 CA-6).
class _Revisions extends StatefulWidget {
  const _Revisions({
    required this.etat,
    required this.bandeau,
    required this.bandeauReduit,
    required this.basculerBandeau,
    required this.aujourdhui,
    required this.reviser,
    required this.ouvrir,
    required this.fil,
    this.chargerSuite,
    this.dureeParCarte,
    this.revoir,
    this.flammes,
  });
  final EtatDuJour etat;
  final DonneesBandeau bandeau;
  final Flammes? flammes;
  final bool bandeauReduit;
  final VoidCallback basculerBandeau;
  final DateTime aujourdhui;
  final void Function(Cours) reviser;
  final void Function(Cours, Module?) ouvrir;
  final List<SeanceDuFil> fil;
  final VoidCallback? chargerSuite;
  final Duration? dureeParCarte;
  final void Function(DateTime jour, int coursId, String nomCours)? revoir;

  @override
  State<_Revisions> createState() => _EtatRevisions();
}

class _EtatRevisions extends State<_Revisions> {
  /// On a remonté le fil, loin de la carte du jour : le bandeau se réduit, le temps d'y revenir.
  var _remonte = false;

  bool _defiler(ScrollNotification n) {
    final remonte = n.metrics.pixels > 24;
    if (remonte != _remonte) setState(() => _remonte = remonte);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    return Column(
      children: [
        Bandeau(tuiles: w.bandeau.tuiles, reduit: w.bandeauReduit || _remonte, basculer: w.basculerBandeau),
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: _defiler,
            child: ListView.builder(
              key: const ValueKey('fil'),
              reverse: true,
              padding: EdgeInsets.fromLTRB(14, 12, 14, 112 + MediaQuery.viewPaddingOf(context).bottom),
              itemCount: 1 + 2 * w.fil.length,
              itemBuilder: (context, k) {
                if (k == 0) {
                  final carte = CarteDuJour(
                    etat: w.etat,
                    aujourdhui: w.aujourdhui,
                    reviser: w.reviser,
                    ouvrir: w.ouvrir,
                    dureeParCarte: w.dureeParCarte,
                    revoir: w.revoir == null ? null : (c) => w.revoir!(w.aujourdhui, c.id, c.nom),
                    flammes: w.flammes,
                  );
                  // Sous la carte du jour, la séance de plus des cours terminés (US-43 CA-1, US-70).
                  if (w.etat case JourTermine(:final encore) || JourAReviser(:final encore) when encore.isNotEmpty) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        carte,
                        // Le trait du fil relie la carte du jour à la suivante.
                        const LienDuFil(key: ValueKey('lien-encore')),
                        BlocEncore(blocs: encore, reviser: w.reviser, flammes: w.flammes),
                      ],
                    );
                  }
                  return carte;
                }
                // Au-dessus de la carte du jour : un lien, une séance, un lien, une séance… de la plus récente à la
                // plus ancienne. Près du haut, la page suivante se charge.
                if (k.isOdd) return const LienDuFil();
                final i = (k - 2) ~/ 2;
                if (i >= w.fil.length - 3) WidgetsBinding.instance.addPostFrameCallback((_) => w.chargerSuite?.call());
                final s = w.fil[i];
                return CarteSeancePassee(
                  key: ValueKey('seance-$i'),
                  seance: s,
                  revoir: w.revoir == null ? null : () => w.revoir!(s.jour, s.coursId, s.cours),
                  flammes: w.flammes?.gainDuJour(s.coursId, jour: s.jour) ?? 0,
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Onglet Cours (US-30, maquette de l'onglet Cours, variante A ; avant : cas C1, US-11 CA-9) : le bandeau à trois
/// tuiles des autres écrans, pour tous les cours (CA-4), puis une carte par cours, dans l'ordre de leur création (US-71) ; le « + » flottant, au-dessus du menu, ajoute un cours (CA-6). Le bandeau se réduit d'un appui (même
/// réglage que l'onglet Révisions) ou quand on fait remonter la liste.
class _ListeCours extends StatefulWidget {
  const _ListeCours({
    required this.cours,
    required this.bandeauReduit,
    required this.basculerBandeau,
    this.ouvrir,
    this.modifier,
    this.ajouterMots,
    this.archives = const [],
    this.archiver,
    this.reactiver,
    this.partager,
    this.misEnAvant,
  });

  final List<CoursDuJour> cours;

  /// « Partager le cours » (US-86 CA-1), et le cours qui vient d'être importé (CA-4).
  final void Function(Cours)? partager;
  final int? misEnAvant;
  final bool bandeauReduit;
  final VoidCallback basculerBandeau;
  final void Function(Cours)? ouvrir;

  /// Les cours archivés, et leur volet : « Archiver » d'un cours, « Réactiver » d'un cours archivé (US-36).
  final List<CoursDuJour> archives;
  final void Function(Cours)? archiver;
  final void Function(Cours)? reactiver;

  /// « Modifier » du volet du cours, ouvert par le « ⋮ » de chaque ligne (US-25 CA-1).
  final void Function(Cours)? modifier;

  /// « Ajouter des mots » d'un cours de langue (US-50 CA-1).
  final ({Future<String> Function(Cours) ou, void Function(Cours) ouvrir})? ajouterMots;

  @override
  State<_ListeCours> createState() => _EtatListeCours();
}

class _EtatListeCours extends State<_ListeCours> {
  var _remonte = false;

  /// Le filtre en tête de l'onglet : tous, actifs, archivés ; « Actifs » à l'ouverture (US-36 CA-3).
  var _filtre = FiltreArchive.actifs;

  Future<void> _plusActions(Cours cours) async {
    final mots = widget.ajouterMots;
    final ou = cours.deLangue && mots != null ? await mots.ou(cours) : null;
    if (!mounted) return;
    switch (await ouvrirVoletCours(
      context,
      cours,
      archiver: widget.archiver != null,
      ajouterMots: ou,
      partager: widget.partager != null,
    )) {
      case ActionVolet.partager:
        widget.partager?.call(cours);
      case ActionVolet.ajouterMots:
        mots?.ouvrir(cours);
      case ActionVolet.modifier:
        widget.modifier?.call(cours);
      case ActionVolet.archiver:
        widget.archiver?.call(cours);
      // Débloquer et bloquer ne concernent que les modules (US-47).
      case ActionVolet.reactiver || ActionVolet.debloquer || ActionVolet.bloquer || null:
        break;
    }
  }

  Future<void> _plusActionsArchive(Cours cours) async {
    if (await ouvrirVoletCours(context, cours, archive: true) == ActionVolet.reactiver) widget.reactiver?.call(cours);
  }

  bool _defiler(ScrollNotification n) {
    final remonte = n.metrics.pixels > 24;
    if (remonte != _remonte) setState(() => _remonte = remonte);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    return Column(
      children: [
        Bandeau(
          tuiles: tuilesModules([
            for (final c in w.cours) ...c.modules,
          ], cartesDuJour: w.cours.fold<int>(0, (n, c) => n + c.aReviser)),
          reduit: w.bandeauReduit || _remonte,
          basculer: w.basculerBandeau,
        ),
        FiltresArchive(
          filtre: _filtre,
          actifs: w.cours.length,
          archives: w.archives.length,
          choisir: (f) => setState(() => _filtre = f),
        ),
        Expanded(
          child: Stack(
            children: [
              // Au-dessus du menu en pilule, qui couvre le bas de l'onglet.
              const Positioned.fill(child: FiligraneFond(margeBas: 80)),
              NotificationListener<ScrollNotification>(
                onNotification: _defiler,
                child: ListView(
                  // Marge du bas : la dernière ligne se dégage du menu et du « + » flottant.
                  padding: EdgeInsets.fromLTRB(12, 12, 12, 184 + MediaQuery.viewPaddingOf(context).bottom),
                  children: [
                    if (!(_filtre.montreActifs && w.cours.isNotEmpty) &&
                        !(_filtre.montreArchives && w.archives.isNotEmpty))
                      VideFiltre(_filtre == FiltreArchive.archives ? 'Aucun cours archivé' : 'Aucun cours'),
                    if (_filtre.montreActifs)
                      for (final c in w.cours)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: CarteCours(
                            key: ValueKey('cours-${c.cours.id}'),
                            nom: c.cours.nom,
                            langue: langueDuCours(c.cours),
                            modules: c.modules,
                            cartesDuJour: c.aReviser,
                            misEnAvant: w.misEnAvant == c.cours.id,
                            ouvrir: w.ouvrir == null ? null : () => w.ouvrir!(c.cours),
                            plusActions: w.modifier == null ? null : () => _plusActions(c.cours),
                          ),
                        ),
                    // Les cours archivés, en retrait (US-36 CA-3).
                    if (_filtre.montreArchives)
                      for (final c in w.archives)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: CarteCours(
                            key: ValueKey('cours-archive-${c.cours.id}'),
                            nom: c.cours.nom,
                            langue: langueDuCours(c.cours),
                            modules: c.modules,
                            cartesDuJour: 0,
                            archive: true,
                            ouvrir: w.reactiver == null ? null : () => _plusActionsArchive(c.cours),
                            plusActions: w.reactiver == null ? null : () => _plusActionsArchive(c.cours),
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Étiquette de ce qui est à faire maintenant : ambre plein, texte marine (règle de couleur du 27/11/2026).
class EtiquetteAFaire extends StatelessWidget {
  const EtiquetteAFaire({super.key, required this.texte, this.icone});
  final String texte;
  final IconData? icone;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(color: CouleursStrata.ambre, borderRadius: BorderRadius.circular(999)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icone != null) ...[Icon(icone, size: 15, color: CouleursStrata.marine), const SizedBox(width: 4)],
        Flexible(
          child: Text(
            texte,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: CouleursStrata.marine),
          ),
        ),
      ],
    ),
  );
}

/// Aperçus de l'accueil dans VS Code (Widget Preview).
@Preview(name: 'Accueil, premier lancement', size: Size(390, 800))
Widget apercuAccueilVide() => _apercu(const []);

@Preview(name: 'Accueil, cartes à réviser', size: Size(390, 800))
Widget apercuAccueilCours() => _apercu([
  CoursDuJour(
    cours: const Cours(id: 1, nom: 'Machine learning'),
    revisable: true,
    serie: SerieDuJour(
      aRevoir: [for (var i = 0; i < 9; i++) CarteCandidate(id: i, moduleId: 1, echeance: DateTime(2026, 11, 28))],
      nouvelles: [for (var i = 0; i < 8; i++) CarteCandidate(id: 10 + i, moduleId: 1)],
    ),
  ),
]);

Widget _apercu(List<CoursDuJour> cours) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: themeStrata(),
  home: VueAccueil(cours: cours, ajouter: () {}, aujourdhui: DateTime(2026, 11, 29)),
);
