import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'dart:typed_data';

import '../donnees/cle_acces.dart';
import '../donnees/rappel.dart';
import '../donnees/sauvegarde.dart';
import 'carte_du_jour.dart' show dateLongue;
import 'selecteur_fichier.dart';

import 'package:flutter/services.dart' show FilteringTextInputFormatter;

import '../configuration.dart';
import '../donnees/depot_parametres.dart';
import '../donnees/echelle_mot.dart' show RythmeMots;
import '../donnees/modeles_ia.dart';
import '../theme/couleurs_strata.dart';
import '../theme/theme_strata.dart';
import 'alerte_version.dart';
import 'composants_fiche.dart' show CadreReglages, LigneReglage;
import 'notification.dart';
import 'signalement.dart';
import 'volet.dart';

/// Écran 8, Paramètres : la clé d'accès au service d'IA, masquée, et sa vérification (US-21, EF-25, EF-27) ;
/// le plafond de cartes par module (US-22, EF-26). Maquette validée le 25 novembre 2026 (version 7) : un cadre par
/// réglage, sans bouton ; un appui ouvre le cadre, un seul à la fois, et fait apparaître ses boutons, sans texte.
class EcranParametres extends StatefulWidget {
  const EcranParametres({
    super.key,
    required this.depotCle,
    required this.depotParametres,
    this.depotSauvegarde,
    this.remplacer,
    this.enregistrer = partagerAvecAndroid,
    this.choisir = choisirAvecAndroid,
    this.horloge = DateTime.now,
    this.rappels,
    this.choisirHeure = choisirHeureAvecAndroid,
  });

  final DepotCle depotCle;

  /// Le rappel du matin (US-35) ; sans lui, pas de section « Rappel du matin ».
  final Rappels? rappels;

  /// L'horloge d'Android, pour l'heure du rappel ; null si l'apprenant l'annule (CA-2). Doublure dans les tests.
  final Future<HeureRappel?> Function(BuildContext contexte, HeureRappel initiale) choisirHeure;
  final DepotParametres depotParametres;

  /// La sauvegarde des données (US-34) ; sans elle, pas de section « Sauvegarde des données ».
  final DepotSauvegarde? depotSauvegarde;

  /// Remplace les données par la sauvegarde choisie et rouvre l'application sur l'accueil (US-34 CA-4) ; lève
  /// [SauvegardeRefusee].
  final Future<void> Function(Uint8List octets, ContenuSauvegarde contenu)? remplacer;

  /// Le partage d'Android, pour envoyer la copie, et son sélecteur, pour choisir un fichier ; doublures dans les tests.
  final EnregistrerFichier enregistrer;
  final ChoisirFichier choisir;
  final DateTime Function() horloge;

  @override
  State<EcranParametres> createState() => _EtatParametres();
}

class _EtatParametres extends State<EcranParametres> {
  final _saisie = TextEditingController();
  bool _charge = false;

  /// « Strata 1.0.0 (3) » : la version installée, lue dans le paquet (US-42 CA-1).
  String? _version;
  CleEnregistree? _cle;
  int _plafond = 0;

  /// Le rythme des mots des cours de langue (US-59 CA-2).
  var _rythme = RythmeMots.normal;

  /// Le modèle de la génération pour le fournisseur de la clé (US-39) ; null sans clé.
  String? _modele;

  /// Vrai quand le cadre de la clé est ouvert pour la remplacer.
  bool _ouvert = false;
  bool _masquer = true;
  bool _enCours = false;
  String? _erreur;

  /// L'heure du rappel du matin (null : désactivé), et l'autorisation d'Android refusée ou retirée (US-35).
  HeureRappel? _heureRappel;
  var _rappelBloque = false;

  /// La date de la dernière sauvegarde, et une sauvegarde ou une restauration en cours (US-34).
  DateTime? _sauvegarde;
  var _sauvegardeEnCours = false;

  /// Cadre du plafond ouvert, sa saisie et son erreur (US-22).
  final _plafondSaisie = TextEditingController();
  bool _plafondOuvert = false;
  String? _erreurPlafond;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    var cle = await widget.depotCle.lire();
    final plafond = await widget.depotParametres.plafondCartes();
    final rythme = await widget.depotParametres.rythmeMots();
    final modele = cle == null ? null : await widget.depotParametres.modele(cle.fournisseur);
    final sauvegarde = await widget.depotSauvegarde?.derniereSauvegarde();
    final rappels = widget.rappels;
    // Sans la version (tests d'autres écrans), Paramètres s'affiche quand même ; « À propos » reste sans numéro.
    final version = await PackageInfo.fromPlatform().then(
      (p) => 'Strata ${p.version} (${p.buildNumber})',
      onError: (Object _) => 'Strata',
    );
    var heure = await rappels?.depot.heure();
    var bloque = false;
    // L'autorisation retirée dans Android : le rappel se désactive, l'encadré le dit (US-35 CA-3).
    if (rappels != null && heure != null && !await rappels.notifieur.autorise()) {
      await rappels.depot.regler(null);
      await rappels.reprogrammer();
      heure = null;
      bloque = true;
    }
    if (!mounted) return;
    setState(
      () => (
        _cle = cle,
        _plafond = plafond,
        _rythme = rythme,
        _modele = modele,
        _sauvegarde = sauvegarde,
        _heureRappel = heure,
        _rappelBloque = bloque,
        _version = version,
        _charge = true,
      ),
    );
    // Une clé enregistrée sans connexion est vérifiée de nouveau à chaque ouverture (US-21 CA-4).
    if (cle != null && cle.etat == EtatCle.nonVerifiee) {
      cle = await widget.depotCle.verifier();
      if (mounted) setState(() => _cle = cle);
    }
  }

  @override
  void dispose() {
    _saisie.dispose();
    _plafondSaisie.dispose();
    super.dispose();
  }

  Future<void> _enregistrer() async {
    setState(() => (_enCours = true, _erreur = null));
    try {
      final cle = await widget.depotCle.enregistrer(_saisie.text);
      if (!mounted) return;
      final modele = await widget.depotParametres.modele(cle.fournisseur);
      if (!mounted) return;
      setState(() => (_cle = cle, _modele = modele, _ouvert = false, _enCours = false, _masquer = true));
      _saisie.clear();
      if (cle.etat == EtatCle.verifiee) {
        signaler(context, 'Clé vérifiée et enregistrée.');
      } else {
        signaler(
          context,
          'Pas de connexion : clé enregistrée sans vérification. Elle sera vérifiée à la prochaine ouverture.',
          nature: NatureNotification.avertissement,
          icone: Icons.wifi_off,
        );
      }
    } on CleRefusee catch (refus) {
      _refuser('$refus');
    } on CleNonReconnue catch (refus) {
      _refuser('$refus');
    } on CleVide catch (vide) {
      setState(() => (_erreur = '$vide', _enCours = false));
    }
  }

  /// Clé refusée ou non reconnue : message sous le champ, l'ancienne clé reste (US-21 CA-3).
  void _refuser(String motif) {
    final actuelle = _cle == null ? '' : ' Votre clé actuelle (•••• ${_cle!.derniers}) reste en place.';
    setState(() => (_erreur = '$motif$actuelle', _enCours = false));
  }

  void _annuler() {
    _saisie.clear();
    setState(() => (_ouvert = false, _erreur = null, _masquer = true));
  }

  /// La ligne « Modèle » du cadre de la clé ouvert : le volet du bas des modèles du fournisseur, comme celui des
  /// paliers ; le choix est gardé et annoncé, le cadre reste ouvert (US-39 CA-2, CA-3).
  Future<void> _choisirModele() async {
    final cle = _cle;
    if (cle == null) return;
    final choisi = await showModalBottomSheet<ModeleIa>(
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
              TeteVolet('Modèle ${cle.fournisseur.nomCourt}'),
              for (final (i, m) in modelesProposes[cle.fournisseur]!.indexed)
                ChoixVolet(
                  icone: const [Icons.workspace_premium_outlined, Icons.balance_outlined, Icons.savings_outlined][i],
                  libelle: m.nom,
                  explication: m.role,
                  actuel: m.id == _modele,
                  fin: m.id == _modele ? const Icon(Icons.check, color: CouleursStrata.marine) : null,
                  choisir: () => Navigator.pop(contexte, m),
                ),
            ],
          ),
        ),
      ),
    );
    if (choisi == null || !mounted) return;
    await widget.depotParametres.reglerModele(cle.fournisseur, choisi.id);
    if (!mounted) return;
    setState(() => _modele = choisi.id);
    signaler(context, 'Modèle : ${choisi.nom}');
  }

  /// « Rythme des mots » (US-59 CA-2) : un choix, enregistré aussitôt, « Annuler » dans la notification (règle des
  /// champs).
  Future<void> _choisirRythme() async {
    final avant = _rythme;
    final c = await ouvrirVoletChoix<RythmeMots>(
      context,
      titre: 'Passer à la carte suivante d’un mot',
      actuel: avant,
      choix: [for (final r in RythmeMots.values) Choix(r, r.libelle, explication: r.explication)],
    );
    if (c == null || c.valeur == avant) return;
    await _reglerRythme(c.valeur);
    if (!mounted) return;
    signaler(
      context,
      'Rythme des mots : ${c.libelle}.',
      action: ActionNotification(libelle: 'Annuler', icone: Icons.undo, faire: () => _reglerRythme(avant)),
    );
  }

  Future<void> _reglerRythme(RythmeMots rythme) async {
    await widget.depotParametres.reglerRythmeMots(rythme);
    if (mounted) setState(() => _rythme = rythme);
  }

  void _ouvrirPlafond() {
    _plafondSaisie.text = '$_plafond';
    setState(() => (_plafondOuvert = true, _erreurPlafond = null));
  }

  /// « − » ou « + » : un de moins ou de plus, sans sortir de 5 à 100.
  void _changerPlafond(int ecart) {
    final actuel = int.tryParse(_plafondSaisie.text) ?? _plafond;
    _plafondSaisie.text = '${(actuel + ecart).clamp(plafondCartesMin, plafondCartesMax)}';
    setState(() => _erreurPlafond = null);
  }

  Future<void> _enregistrerPlafond() async {
    final valeur = int.tryParse(_plafondSaisie.text);
    try {
      if (valeur == null) throw const PlafondHorsBornes();
      await widget.depotParametres.reglerPlafond(valeur);
      if (!mounted) return;
      setState(() => (_plafond = valeur, _plafondOuvert = false));
      signaler(context, 'Plafond enregistré : $valeur cartes par module.');
    } on PlafondHorsBornes catch (refus) {
      setState(() => _erreurPlafond = '$refus');
    }
  }

  /// L'interrupteur du rappel (US-35 CA-1, CA-3) : activé, Android demande l'autorisation la première fois ;
  /// refusée, il reste désactivé et l'encadré le dit.
  Future<void> _basculerRappel(bool active) async {
    final rappels = widget.rappels!;
    if (active) {
      if (!await rappels.notifieur.autorise() && !await rappels.notifieur.demanderAutorisation()) {
        if (mounted) setState(() => _rappelBloque = true);
        return;
      }
      await _reglerRappel(_heureRappel ?? (heure: 8, minute: 0));
    } else {
      await rappels.depot.regler(null);
      if (!mounted) return;
      setState(() => _heureRappel = null);
      final programme = await _reprogrammer();
      if (programme && mounted) signaler(context, 'Rappel désactivé.');
    }
  }

  /// Le réglage est enregistré et montré d'abord ; la programmation suit (essai du 2/12 : une erreur d'Android
  /// laissait l'écran tel quel).
  Future<void> _reglerRappel(HeureRappel heure) async {
    await widget.rappels!.depot.regler(heure);
    if (!mounted) return;
    setState(() => (_heureRappel = heure, _rappelBloque = false));
    final programme = await _reprogrammer();
    if (programme && mounted) signaler(context, 'Rappel chaque matin à ${heureEnClair(heure)}.');
  }

  /// Reprogramme les rappels ; une erreur d'Android est dite en rouge, sans défaire le réglage.
  Future<bool> _reprogrammer() async {
    try {
      await widget.rappels!.reprogrammer();
      return mounted;
    } catch (erreur) {
      if (mounted) {
        signaler(context, 'Le rappel n’a pas pu être programmé : $erreur', nature: NatureNotification.erreur);
      }
      return false;
    }
  }

  /// L'heure du rappel, par l'horloge d'Android (US-35 CA-2) : « OK » l'enregistre, « Annuler » ne change rien.
  Future<void> _changerHeureRappel() async {
    final choisie = await widget.choisirHeure(context, _heureRappel ?? (heure: 8, minute: 0));
    if (choisie != null) await _reglerRappel(choisie);
  }

  /// « Sauvegarder » (US-34 CA-2) : la copie part par le partage d'Android (OneDrive, Drive…) ; envoyée, elle est
  /// notée et annoncée.
  Future<void> _sauvegarder() async {
    final depot = widget.depotSauvegarde!;
    setState(() => _sauvegardeEnCours = true);
    try {
      final nom = nomSauvegarde(widget.horloge());
      final octets = await depot.copier();
      if (!await widget.enregistrer(nom, octets)) return;
      await depot.noterSauvegarde();
      final date = await depot.derniereSauvegarde();
      if (!mounted) return;
      setState(() => _sauvegarde = date);
      signaler(context, 'Sauvegarde envoyée : $nom');
    } catch (erreur) {
      if (mounted) signaler(context, 'La sauvegarde a échoué : $erreur', nature: NatureNotification.erreur);
    } finally {
      if (mounted) setState(() => _sauvegardeEnCours = false);
    }
  }

  /// « Restaurer » (US-34 CA-4, CA-5) : le fichier d'abord, puis la fenêtre qui compare son contenu à celui
  /// d'aujourd'hui ; un refus en notification rouge, sans rien changer.
  Future<void> _restaurer() async {
    final depot = widget.depotSauvegarde!;
    final fichier = await widget.choisir();
    if (fichier == null || !mounted) return;
    setState(() => _sauvegardeEnCours = true);
    try {
      final contenu = await depot.lire(fichier.octets);
      final actuel = await depot.contenu();
      if (!mounted) return;
      // Le rouet ne tourne que pendant la lecture du fichier, pas sous la fenêtre.
      setState(() => _sauvegardeEnCours = false);
      if (!await _confirmerRestauration(fichier.nom, contenu, actuel)) return;
      await widget.remplacer?.call(fichier.octets, contenu);
    } on SauvegardeRefusee catch (refus) {
      if (mounted) signaler(context, refus.message, nature: NatureNotification.erreur);
    } finally {
      if (mounted) setState(() => _sauvegardeEnCours = false);
    }
  }

  Future<bool> _confirmerRestauration(String nom, ContenuSauvegarde fichier, ContenuSauvegarde actuel) async {
    String resume(ContenuSauvegarde c) {
      String n(int nb, String mot) => '$nb ${nb > 1 ? '${mot}s' : mot}';
      return '${n(c.cours, 'cours').replaceFirst('courss', 'cours')}, ${n(c.cartes, 'carte')}, '
          '${n(c.seances, 'séance')}';
    }

    Widget ligne(String cle, String valeur, {bool fort = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 96, child: Text(cle, style: const TextStyle(fontSize: 14))),
          Expanded(
            child: Text(
              valeur,
              style: TextStyle(
                fontSize: 14,
                fontWeight: fort ? FontWeight.w700 : FontWeight.w400,
                color: fort ? CouleursStrata.marine : CouleursStrata.texte,
              ),
            ),
          ),
        ],
      ),
    );
    return await showDialog<bool>(
          context: context,
          builder: (contexte) => AlertDialog(
            title: const Text('Remplacer vos données ?'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Les données d’aujourd’hui seront remplacées par celles du fichier. Pour les garder, '
                  'sauvegardez-les d’abord.',
                ),
                const SizedBox(height: 12),
                Container(
                  key: const ValueKey('comparaison'),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: CouleursStrata.codeFond, borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    children: [
                      ligne('Fichier', nom, fort: true),
                      if (fichier.date case final d?) ligne('Fait le', dateLongue(d)),
                      ligne('Il contient', resume(fichier)),
                      ligne('Aujourd’hui', resume(actuel)),
                    ],
                  ),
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
                icon: const Icon(Icons.settings_backup_restore),
                label: const Text('Restaurer'),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) => VueParametres(
    charge: _charge,
    version: _version,
    sauvegarde: widget.depotSauvegarde == null ? null : etatSauvegarde(_sauvegarde, widget.horloge()),
    sauvegardeEnCours: _sauvegardeEnCours,
    rappel: widget.rappels == null ? null : (heure: _heureRappel, bloque: _rappelBloque),
    basculerRappel: _basculerRappel,
    changerHeureRappel: _changerHeureRappel,
    ouvrirReglagesAndroid: () => widget.rappels?.notifieur.ouvrirReglages(),
    sauvegarder: _sauvegarder,
    restaurer: _restaurer,
    cle: _cle,
    plafond: _plafond,
    rythme: _rythme,
    choisirRythme: _choisirRythme,
    modele: _modele,
    choisirModele: _choisirModele,
    cleOuverte: _cle == null || _ouvert,
    cleActive: _ouvert,
    plafondOuvert: _plafondOuvert,
    plafondSaisie: _plafondSaisie,
    erreurPlafond: _erreurPlafond,
    ouvrirPlafond: _ouvrirPlafond,
    changerPlafond: _changerPlafond,
    plafondSaisieChangee: () => setState(() => _erreurPlafond = null),
    enregistrerPlafond: _enregistrerPlafond,
    annulerPlafond: () => setState(() => (_plafondOuvert = false, _erreurPlafond = null)),
    controleur: _saisie,
    masquer: _masquer,
    enCours: _enCours,
    erreur: _erreur,
    ouvrirCle: () => setState(() => _ouvert = true),
    basculerMasque: () => setState(() => _masquer = !_masquer),
    saisieChangee: () => setState(() => _erreur = null),
    enregistrer: _enregistrer,
    annuler: _annuler,
  );
}

/// Ce que montre l'écran, sans accès au coffre ni à la base (sert aussi aux aperçus).
class VueParametres extends StatelessWidget {
  const VueParametres({
    super.key,
    required this.charge,
    this.version,
    required this.cle,
    required this.plafond,
    required this.cleOuverte,
    this.cleActive = false,
    this.plafondOuvert = false,
    this.plafondSaisie,
    this.erreurPlafond,
    this.ouvrirPlafond,
    this.rythme = RythmeMots.normal,
    this.choisirRythme,
    this.modele,
    this.choisirModele,
    this.changerPlafond,
    this.plafondSaisieChangee,
    this.enregistrerPlafond,
    this.annulerPlafond,
    required this.controleur,
    required this.masquer,
    required this.enCours,
    required this.erreur,
    required this.ouvrirCle,
    required this.basculerMasque,
    required this.saisieChangee,
    required this.enregistrer,
    required this.annuler,
    this.sauvegarde,
    this.sauvegardeEnCours = false,
    this.rappel,
    this.basculerRappel,
    this.changerHeureRappel,
    this.ouvrirReglagesAndroid,
    this.sauvegarder,
    this.restaurer,
  });

  final bool charge;

  /// La version installée, dans « À propos » (US-42 CA-1) ; null pendant le chargement.
  final String? version;

  /// Le rappel du matin (US-35) : son heure (null : désactivé) et l'autorisation refusée ; null, pas de section.
  final ({HeureRappel? heure, bool bloque})? rappel;
  final ValueChanged<bool>? basculerRappel;
  final VoidCallback? changerHeureRappel;
  final VoidCallback? ouvrirReglagesAndroid;

  /// La pastille de la sauvegarde (US-34) ; null, pas de section « Sauvegarde des données ».
  final ({bool ambre, String texte})? sauvegarde;
  final bool sauvegardeEnCours;
  final VoidCallback? sauvegarder;
  final VoidCallback? restaurer;
  final CleEnregistree? cle;
  final int plafond;

  /// Vrai : le cadre de la clé est ouvert sur le champ de saisie (d'office sans clé, ou par un appui).
  final bool cleOuverte;

  /// Vrai : le cadre de la clé a été ouvert par un appui pour la remplacer.
  final bool cleActive;

  /// Plafond (US-22) : cadre ouvert, saisie, erreur et actions.
  final bool plafondOuvert;
  final TextEditingController? plafondSaisie;
  final String? erreurPlafond;
  final VoidCallback? ouvrirPlafond;

  /// Le modèle en cours (US-39) ; null sans clé, et le cadre n'apparaît pas.
  /// Le rythme des mots des cours de langue (US-59 CA-2).
  final RythmeMots rythme;
  final VoidCallback? choisirRythme;
  final String? modele;
  final VoidCallback? choisirModele;
  final void Function(int ecart)? changerPlafond;
  final VoidCallback? plafondSaisieChangee;
  final VoidCallback? enregistrerPlafond;
  final VoidCallback? annulerPlafond;
  final TextEditingController controleur;
  final bool masquer;
  final bool enCours;
  final String? erreur;
  final VoidCallback ouvrirCle;
  final VoidCallback basculerMasque;
  final VoidCallback saisieChangee;
  final VoidCallback enregistrer;
  final VoidCallback annuler;

  @override
  Widget build(BuildContext context) {
    final cleActuelle = cle;
    return Scaffold(
      backgroundColor: CouleursStrata.grisClair,
      appBar: AppBar(title: const Text('Paramètres'), actions: const [BoutonSignaler()]),
      body: !charge
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                const _Section('Service d’IA'),
                // Un seul cadre ouvert à la fois : l'autre est estompé et ne réagit pas (US-22 CA-5).
                _Estompe(
                  actif: plafondOuvert,
                  child: cleOuverte
                      ? CadreReglage(key: const ValueKey('cadre-cle'), ouvert: true, child: _saisieCle(context))
                      : CadreReglage(
                          key: const ValueKey('cadre-cle'),
                          ouvrir: ouvrirCle,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              CleEnLecture(cle: cleActuelle!),
                              if (modele case final m?) ...[const SizedBox(height: 12), _Modele(nom: nomModele(m))],
                            ],
                          ),
                        ),
                ),
                const _Section('Génération des cartes'),
                _Estompe(
                  actif: cleActive,
                  child: plafondOuvert
                      ? CadreReglage(key: const ValueKey('cadre-plafond'), ouvert: true, child: _saisiePlafond(context))
                      : CadreReglage(
                          key: const ValueKey('cadre-plafond'),
                          ouvrir: ouvrirPlafond,
                          child: _Plafond(plafond: plafond),
                        ),
                ),
                const _Section('Cours de langue'),
                _Estompe(
                  actif: cleActive || plafondOuvert,
                  child: CadreReglages(
                    key: const ValueKey('cadre-langue'),
                    lignes: [LigneReglage(libelle: 'Rythme des mots', valeur: rythme.libelle, appui: choisirRythme)],
                  ),
                ),
                if (rappel case final r?) ...[
                  const _Section('Rappel du matin'),
                  _Estompe(
                    actif: cleActive || plafondOuvert,
                    child: _CadreRappel(
                      heure: r.heure,
                      bloque: r.bloque,
                      basculer: basculerRappel,
                      changerHeure: changerHeureRappel,
                      ouvrirReglages: ouvrirReglagesAndroid,
                    ),
                  ),
                ],
                if (sauvegarde case final etat?) ...[
                  const _Section('Sauvegarde des données'),
                  _Estompe(
                    actif: cleActive || plafondOuvert,
                    child: _CadreSauvegarde(
                      etat: etat,
                      enCours: sauvegardeEnCours,
                      sauvegarder: sauvegarder,
                      restaurer: restaurer,
                    ),
                  ),
                ],
                // La dernière section : la version et ce qui quitte le téléphone (US-42 CA-1, CA-2).
                const _Section('À propos'),
                _APropos(version: version ?? ''),
                // Construction d'essai seulement (T-13 CA-5) : une erreur imprévue, hors du framework, donc fatale,
                // dont le message contient de quoi éprouver le filtre du rapport (CA-2).
                if (plantageEssai) ...[
                  const _Section('Essai'),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      key: const ValueKey('planter'),
                      onPressed: () => Future<void>(
                        () => throw StateError(
                          'Plantage d’essai (T-13) : « Quelle est la dérivée de la sigmoïde ? » '
                          'sk-ant-api03-AbCdEfGhIjKlMnOpQrStUvWxYz0123456789',
                        ),
                      ),
                      icon: const Icon(Icons.bug_report_outlined),
                      label: const Text('Planter'),
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _saisieCle(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final cleActuelle = cle;
    final modeleActuel = modele;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          cleActuelle == null ? 'Ajouter votre clé' : 'Remplacer la clé •••• ${cleActuelle.derniers}',
          style: textes.titleMedium?.copyWith(color: CouleursStrata.marine),
        ),
        const SizedBox(height: 6),
        Text(
          cleActuelle == null
              ? 'Vérifiée auprès du service avant d’être enregistrée. Services reconnus : Claude et Mistral. '
                    'Elle sert seulement à générer les cartes : vérifier les cartes et réviser marchent sans elle.'
              : 'Vérifiée auprès du service avant d’être enregistrée. Services reconnus : Claude et Mistral.',
          style: textes.bodySmall,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: InkWell(
            onTap: () => _aide(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Où trouver ma clé ?',
                style: textes.bodyMedium?.copyWith(
                  color: CouleursStrata.marine,
                  decoration: TextDecoration.underline,
                  decorationColor: CouleursStrata.marine,
                ),
              ),
            ),
          ),
        ),
        TextField(
          controller: controleur,
          // Ouvert d'un appui : le curseur va dans le champ (remarque de l'utilisateur, 25/11). Sans clé, le cadre est
          // ouvert d'office : pas de clavier imposé dès l'arrivée sur l'écran.
          autofocus: cleActuelle != null,
          // La touche du clavier enregistre la clé (ENF-05).
          textInputAction: TextInputAction.done,
          onSubmitted: enCours ? null : (_) => enregistrer(),
          obscureText: masquer,
          autocorrect: false,
          enableSuggestions: false,
          style: const TextStyle(fontFamily: 'monospace'),
          decoration: InputDecoration(
            hintText: 'Collez votre clé d’API IA',
            errorText: erreur,
            errorMaxLines: 3,
            suffixIcon: IconButton(
              tooltip: masquer ? 'Afficher la clé' : 'Masquer la clé',
              icon: Icon(masquer ? Icons.visibility_off_outlined : Icons.visibility_outlined),
              onPressed: basculerMasque,
            ),
          ),
          onChanged: (_) => saisieChangee(),
        ),
        // Sans clé, ce qui part vers le service, en une ligne (US-42 CA-3) ; le détail est dans « À propos ».
        if (cleActuelle == null) ...[
          const SizedBox(height: 6),
          Text(
            'Seules les sections de vos ressources, et les cartes que vous approfondissez, sont envoyées à ce service.',
            style: textes.bodySmall,
          ),
        ],
        // Une nouvelle clé se saisit : la ligne « Modèle » de l'ancienne laisserait croire qu'elle s'y applique.
        if (controleur.text.isNotEmpty) ...[
          if (fournisseurDeCle(controleur.text.trim()) case final f?) ...[
            const SizedBox(height: 8),
            Text(
              'Clé ${f.nomCourt} reconnue. Vous choisirez son modèle après l’avoir enregistrée.',
              key: const ValueKey('cle-reconnue'),
              style: textes.bodySmall,
            ),
          ],
        ]
        // Le modèle dépend de la clé : sous elle, une ligne qui ouvre le volet des modèles (US-39 CA-2).
        else if (cleActuelle != null && modeleActuel != null) ...[
          const SizedBox(height: 12),
          Material(
            color: CouleursStrata.grisClair,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              key: const ValueKey('ligne-modele'),
              borderRadius: BorderRadius.circular(10),
              onTap: enCours ? null : choisirModele,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Semantics(
                    button: true,
                    label: 'Modèle, ${nomModele(modeleActuel)}, changer',
                    excludeSemantics: true,
                    child: Row(
                      children: [
                        Expanded(child: Text('Modèle', style: textes.bodyMedium)),
                        Text(nomModele(modeleActuel), style: textes.titleSmall?.copyWith(color: CouleursStrata.marine)),
                        const Icon(Icons.arrow_drop_down, color: CouleursStrata.marine),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        BoutonsReglage(annuler: cleActuelle == null ? null : annuler, enregistrer: enregistrer, enCours: enCours),
      ],
    );
  }

  /// Le cadre du plafond ouvert : « − », champ et « + », de 5 à 100 (US-22).
  Widget _saisiePlafond(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final saisie = plafondSaisie!;
    final valeur = int.tryParse(saisie.text);
    final erreur = erreurPlafond;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Plafond de cartes par module', style: textes.titleMedium?.copyWith(color: CouleursStrata.marine)),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.outlined(
              tooltip: 'Moins',
              style: _styleContour,
              onPressed: valeur != null && valeur <= plafondCartesMin ? null : () => changerPlafond!(-1),
              icon: const Icon(Icons.remove),
            ),
            const SizedBox(width: 16),
            SizedBox(
              width: 80,
              child: TextField(
                controller: saisie,
                autofocus: true,
                keyboardType: TextInputType.number,
                // La touche du clavier enregistre le plafond (ENF-05).
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => enregistrerPlafond!(),
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 3,
                textAlign: TextAlign.center,
                style: textes.headlineSmall?.copyWith(
                  color: erreur == null ? CouleursStrata.marine : CouleursStrata.danger,
                ),
                decoration: const InputDecoration(counterText: ''),
                onChanged: (_) => plafondSaisieChangee!(),
              ),
            ),
            const SizedBox(width: 16),
            IconButton.outlined(
              tooltip: 'Plus',
              style: _styleContour,
              onPressed: valeur != null && valeur >= plafondCartesMax ? null : () => changerPlafond!(1),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          erreur ?? 'De $plafondCartesMin à $plafondCartesMax. Les modules déjà générés gardent leurs cartes.',
          textAlign: TextAlign.center,
          style: textes.bodySmall?.copyWith(color: erreur == null ? CouleursStrata.gris : CouleursStrata.danger),
        ),
        const SizedBox(height: 14),
        BoutonsReglage(annuler: annulerPlafond, enregistrer: enregistrerPlafond!, enCours: false),
      ],
    );
  }

  /// « Où trouver ma clé ? » : où créer une clé chez chaque service reconnu.
  void _aide(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final textes = Theme.of(context).textTheme;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Où trouver ma clé ?', style: textes.titleLarge),
              const SizedBox(height: 12),
              Text(
                'Claude : sur console.anthropic.com, rubrique « API Keys », bouton « Create Key ». '
                'La clé commence par « sk-ant- ».',
                style: textes.bodyMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Mistral : sur console.mistral.ai, rubrique « API Keys », bouton « Create new key ». '
                'La clé commence par « mstrl_ » ou compte 32 lettres et chiffres.',
                style: textes.bodyMedium,
              ),
              const SizedBox(height: 8),
              Text('Copiez la clé dès sa création : le service ne la montre qu’une fois.', style: textes.bodySmall),
            ],
          ),
        ),
      );
    },
  );
}

/// Titre d'une section de réglages, couleur du texte.
/// Ce qui est envoyé au service d'IA, et ce qui reste sur le téléphone (US-42 CA-2, US-44 CA-8, US-48).
const ceQuiEstEnvoye =
    'Pour générer les cartes, les sections de vos ressources sont envoyées au service d’IA de votre clé '
    '(Claude ou Mistral) ; pour « Approfondir », la carte, son éclaircissement et le texte de sa section. Le reste '
    '(cours, autres cartes, séances) ne quitte pas le téléphone, sauf vos sauvegardes, '
    'les rapports de plantage et la vérification des mises à jour, sans contenu.';

/// « À propos » (US-42) : la version, à citer dans un signalement, ce qui quitte le téléphone, et « Licences », la page
/// standard de Flutter des licences des bibliothèques.
class _APropos extends StatelessWidget {
  const _APropos({required this.version});
  final String version;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return CadreReglage(
      key: const ValueKey('cadre-a-propos'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(version, style: textes.titleMedium?.copyWith(color: CouleursStrata.marine)),
          // Une version plus récente connue à l'ouverture (US-44 CA-6).
          const LigneVersionDisponible(),
          const SizedBox(height: 8),
          Text(ceQuiEstEnvoye, style: textes.bodyMedium?.copyWith(color: CouleursStrata.texte)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () =>
                    showLicensePage(context: context, applicationName: 'Strata', applicationVersion: version),
                icon: const Icon(Icons.description_outlined),
                label: const Text('Licences'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.titre);

  final String titre;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
    // Couleur du texte : le gris n'atteint que 3,95:1 à cette taille (grille d'ergonomie, design system version 13).
    child: Text(titre, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: CouleursStrata.texte)),
  );
}

/// Le cadre d'un réglage : filet gris en lecture, marine quand il est ouvert. [ouvrir] présent : un crayon le signale,
/// et un appui l'ouvre.
class CadreReglage extends StatelessWidget {
  const CadreReglage({super.key, required this.child, this.ouvrir, this.ouvert = false});

  final Widget child;
  final VoidCallback? ouvrir;
  final bool ouvert;

  @override
  Widget build(BuildContext context) {
    final forme = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: ouvert
          ? const BorderSide(color: CouleursStrata.marine, width: 2)
          : const BorderSide(color: CouleursStrata.filet),
    );
    return Material(
      shape: forme,
      color: CouleursStrata.blanc,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: ouvrir,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: ouvrir == null
              ? child
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: child),
                    const Icon(Icons.edit_outlined, size: 20, color: CouleursStrata.gris, semanticLabel: 'Modifier'),
                  ],
                ),
        ),
      ),
    );
  }
}

/// La clé enregistrée, en lecture : fournisseur, clé masquée, état de la vérification.
class CleEnLecture extends StatelessWidget {
  const CleEnLecture({super.key, required this.cle});

  final CleEnregistree cle;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    const origine = 'reconnu d’après la clé';
    final date = cle.verifieeLe;
    final (texte, icone, fond, encre) = switch (cle.etat) {
      EtatCle.verifiee => (
        'Vérifiée le ${_deuxChiffres(date!.day)}/${_deuxChiffres(date.month)}',
        Icons.check_circle_outline,
        CouleursStrata.vertVif,
        CouleursStrata.blanc,
      ),
      EtatCle.nonVerifiee => (
        'Non vérifiée : pas de connexion',
        Icons.wifi_off,
        CouleursStrata.ambre,
        CouleursStrata.marine,
      ),
      EtatCle.refusee => ('Refusée par le service', Icons.block, CouleursStrata.danger, CouleursStrata.blanc),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.key, size: 18, color: CouleursStrata.marine),
            const SizedBox(width: 6),
            Text(cle.fournisseur.nom, style: textes.titleMedium?.copyWith(color: CouleursStrata.marine)),
          ],
        ),
        Text(origine, style: textes.bodySmall?.copyWith(color: CouleursStrata.gris)),
        const SizedBox(height: 12),
        Text(cle.masquee, style: const TextStyle(fontFamily: 'monospace', fontSize: 18, letterSpacing: 2)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(12)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icone, size: 15, color: encre),
              const SizedBox(width: 5),
              Text(texte, style: textes.bodySmall?.copyWith(color: encre)),
            ],
          ),
        ),
        if (cle.etat == EtatCle.nonVerifiee) ...[
          const SizedBox(height: 8),
          Text('Vérifiée de nouveau à chaque ouverture de cet écran.', style: textes.bodySmall),
        ],
      ],
    );
  }
}

/// Le plafond de cartes par module, en lecture seule (le régler viendra avec US-22).
/// La ligne du modèle, sous la clé en lecture (US-39 CA-1, CA-7) : le crayon du cadre de la clé l'ouvre aussi.
class _Modele extends StatelessWidget {
  const _Modele({required this.nom});

  final String nom;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Semantics(
        label: 'Modèle, $nom',
        excludeSemantics: true,
        child: Row(
          children: [
            Expanded(
              child: Text('Modèle', style: textes.bodyMedium?.copyWith(color: CouleursStrata.texte)),
            ),
            Text(nom, style: textes.titleSmall?.copyWith(color: CouleursStrata.marine)),
          ],
        ),
      ),
    );
  }
}

class _Plafond extends StatelessWidget {
  const _Plafond({required this.plafond});

  final int plafond;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Plafond de cartes par module',
                style: textes.titleMedium?.copyWith(color: CouleursStrata.marine),
              ),
            ),
            Text('$plafond', style: textes.headlineSmall?.copyWith(color: CouleursStrata.marine)),
            // Un écart avant le crayon du cadre, qui touchait le nombre (US-34 CA-8).
            const SizedBox(width: 12),
          ],
        ),
        Text(
          'Nombre maximal de cartes générées pour un module.',
          style: textes.bodySmall?.copyWith(color: CouleursStrata.gris),
        ),
      ],
    );
  }
}

/// Style des boutons à contour des cadres de réglages : contour et icône marine.
final _styleContour = IconButton.styleFrom(
  foregroundColor: CouleursStrata.marine,
  side: const BorderSide(color: CouleursStrata.marine, width: 1.5),
);

/// Les boutons d'un cadre de réglage ouvert, sans texte (décision de l'utilisateur, 25/11) : croix à contour pour
/// annuler, coche pleine marine pour enregistrer ; leur nom est dans l'info-bulle et pour les lecteurs d'écran.
class BoutonsReglage extends StatelessWidget {
  const BoutonsReglage({super.key, required this.annuler, required this.enregistrer, required this.enCours});

  /// Absent : rien à annuler (aucune clé encore).
  final VoidCallback? annuler;
  final VoidCallback enregistrer;
  final bool enCours;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.end,
    children: [
      if (annuler != null) ...[
        IconButton.outlined(
          tooltip: 'Annuler',
          style: _styleContour,
          onPressed: enCours ? null : annuler,
          icon: const Icon(Icons.close),
        ),
        const SizedBox(width: 12),
      ],
      IconButton.filled(
        tooltip: 'Enregistrer',
        style: IconButton.styleFrom(backgroundColor: CouleursStrata.marine, foregroundColor: CouleursStrata.blanc),
        onPressed: enCours ? null : enregistrer,
        icon: const Icon(Icons.check),
      ),
    ],
  );
}

/// Estompe un cadre de réglage et le rend inerte pendant qu'un autre est ouvert.
class _Estompe extends StatelessWidget {
  const _Estompe({required this.actif, required this.child});

  final bool actif;
  final Widget child;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: actif ? 0.5 : 1,
    child: IgnorePointer(ignoring: actif, child: child),
  );
}

String _deuxChiffres(int n) => n.toString().padLeft(2, '0');

/// Aperçus de l'écran dans VS Code (Widget Preview).
@Preview(name: 'Paramètres, sans clé', size: Size(390, 700))
Widget apercuParametresSansCle() => _apercu(null);

@Preview(name: 'Paramètres, clé vérifiée', size: Size(390, 700))
Widget apercuParametresVerifiee() => _apercu(
  CleEnregistree(
    fournisseur: Fournisseur.mistral,
    derniers: 'AB12',
    etat: EtatCle.verifiee,
    verifieeLe: DateTime(2026, 11, 25),
  ),
);

@Preview(name: 'Paramètres, sans connexion', size: Size(390, 700))
Widget apercuParametresNonVerifiee() =>
    _apercu(const CleEnregistree(fournisseur: Fournisseur.claude, derniers: 'CD34', etat: EtatCle.nonVerifiee));

Widget _apercu(CleEnregistree? cle) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: themeStrata(),
  home: VueParametres(
    charge: true,
    cle: cle,
    plafond: 30,
    cleOuverte: cle == null,
    controleur: TextEditingController(),
    masquer: true,
    enCours: false,
    erreur: null,
    ouvrirCle: () {},
    basculerMasque: () {},
    saisieChangee: () {},
    enregistrer: () {},
    annuler: () {},
  ),
);

/// Le cadre de la sauvegarde (US-34 CA-1, maquette version 2, variante A) : ce que contient la copie, la pastille
/// d'état (ambre : à faire ; verte : faite, datée, comme celle de la clé), puis « Restaurer » et « Sauvegarder ».
class _CadreSauvegarde extends StatelessWidget {
  const _CadreSauvegarde({required this.etat, required this.enCours, this.sauvegarder, this.restaurer});
  final ({bool ambre, String texte}) etat;
  final bool enCours;
  final VoidCallback? sauvegarder;
  final VoidCallback? restaurer;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return CadreReglage(
      key: const ValueKey('cadre-sauvegarde'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.inventory_2_outlined, size: 20, color: CouleursStrata.marine),
              const SizedBox(width: 8),
              Text('Copie de vos données', style: textes.titleMedium?.copyWith(color: CouleursStrata.marine)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Vos cours, modules, cartes et séances, dans un fichier à ranger où vous voulez (OneDrive…). '
            'La clé d’accès n’y est pas.',
            style: textes.bodySmall?.copyWith(color: CouleursStrata.gris),
          ),
          const SizedBox(height: 8),
          Container(
            key: ValueKey(etat.ambre ? 'pastille-ambre' : 'pastille-verte'),
            padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
            decoration: BoxDecoration(
              color: etat.ambre ? CouleursStrata.ambre : CouleursStrata.vertVif,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  etat.ambre ? Icons.priority_high : Icons.check_circle_outline,
                  size: 16,
                  color: etat.ambre ? CouleursStrata.marine : CouleursStrata.blanc,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    etat.texte,
                    style: textes.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: etat.ambre ? CouleursStrata.marine : CouleursStrata.blanc,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: enCours ? null : restaurer,
                  icon: const Icon(Icons.settings_backup_restore),
                  label: const Text('Restaurer'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: enCours ? null : sauvegarder,
                  icon: enCours
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: CouleursStrata.blanc),
                        )
                      : const Icon(Icons.save_outlined),
                  label: const Text('Sauvegarder'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// L'horloge d'Android (US-35 CA-2, maquette « Rappel du matin », B4).
Future<HeureRappel?> choisirHeureAvecAndroid(BuildContext contexte, HeureRappel initiale) async {
  final choisie = await showTimePicker(
    context: contexte,
    initialTime: TimeOfDay(hour: initiale.heure, minute: initiale.minute),
    helpText: 'Heure du rappel',
  );
  return choisie == null ? null : (heure: choisie.hour, minute: choisie.minute);
}

/// Le cadre du rappel du matin (US-35 CA-1 à CA-3, maquette version 2, variante B) : l'explication et un interrupteur
/// à droite, réglé directement (convention d'Android, exception à la forme des cadres de réglages) ; activé, l'heure
/// dans un bouton, qui ouvre l'horloge d'Android ; l'autorisation refusée, un encadré ambre et « Réglages ».
class _CadreRappel extends StatelessWidget {
  const _CadreRappel({
    required this.heure,
    required this.bloque,
    this.basculer,
    this.changerHeure,
    this.ouvrirReglages,
  });
  final HeureRappel? heure;
  final bool bloque;
  final ValueChanged<bool>? basculer;
  final VoidCallback? changerHeure;
  final VoidCallback? ouvrirReglages;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final h = heure;
    return CadreReglage(
      key: const ValueKey('cadre-rappel'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MergeSemantics(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Rappel du matin', style: textes.titleMedium?.copyWith(color: CouleursStrata.marine)),
                      const SizedBox(height: 2),
                      Text(
                        'Chaque matin, s’il y a des cartes à revoir : une notification d’Android.',
                        style: textes.bodySmall?.copyWith(color: CouleursStrata.gris),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Switch(value: h != null, onChanged: basculer),
              ],
            ),
          ),
          if (h != null) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const ValueKey('heure-rappel'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                foregroundColor: CouleursStrata.marine,
                side: const BorderSide(color: CouleursStrata.filet),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                textStyle: textes.headlineSmall,
              ),
              onPressed: changerHeure,
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.schedule, color: CouleursStrata.gris),
              label: Text(heureEnClair(h), semanticsLabel: 'Heure du rappel : ${heureEnClair(h)}'),
            ),
          ],
          if (bloque && h == null) ...[
            const SizedBox(height: 10),
            Container(
              key: const ValueKey('rappel-bloque'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CouleursStrata.etatAmbre,
                border: Border.all(color: CouleursStrata.ambre),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.notifications_off_outlined, size: 18, color: CouleursStrata.marine),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Les notifications de Strata sont bloquées sur ce téléphone. Pour recevoir le rappel, '
                      'autorisez-les dans les réglages d’Android.',
                      style: TextStyle(fontSize: 13, height: 18 / 13, color: CouleursStrata.marine),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: ouvrirReglages,
              icon: const Icon(Icons.settings_outlined),
              label: const Text('Réglages'),
            ),
          ],
        ],
      ),
    );
  }
}
