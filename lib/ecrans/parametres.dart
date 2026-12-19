import 'dart:async';

import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'dart:typed_data';

import '../donnees/notes_version.dart';
import '../donnees/cle_acces.dart';
import '../donnees/rappel.dart';
import '../donnees/sauvegarde.dart';
import 'carte_du_jour.dart' show dateLongue;
import 'selecteur_fichier.dart';

import '../configuration.dart';
import '../donnees/depot_parametres.dart';
import '../donnees/echelle_mot.dart' show RythmeMots;
import '../donnees/langues.dart' show nomLangue;
import '../donnees/modeles_ia.dart';
import '../donnees/voix.dart';
import '../theme/couleurs_strata.dart';
import '../theme/theme_strata.dart';
import 'alerte_version.dart';
import 'composants_fiche.dart';
import 'lecture_qr_code.dart';
import 'notification.dart';
import 'reponse_tapee.dart' show HautParleur;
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
    this.lireQrCode = lireQrCodeAvecAppareil,
  });

  final DepotCle depotCle;

  /// L'appareil photo, pour lire la clé dans un QR code (US-83) ; doublure dans les tests.
  final LireQrCode lireQrCode;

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

  /// Les nouveautés de la version installée, dans « À propos » (US-42 CA-1).
  var _nouveautes = const <String>[];
  CleEnregistree? _cle;
  int _plafond = 0;

  /// Le rythme des mots des cours de langue (US-59 CA-2).
  var _rythme = RythmeMots.normal;

  /// Le modèle de la génération pour le fournisseur de la clé (US-39) ; null sans clé.
  String? _modele;

  /// Le coût du mois en cours et du précédent (US-78 CA-1).

  /// Vrai quand le cadre de la clé est ouvert pour la remplacer.
  bool _ouvert = false;
  bool _masquer = true;
  bool _enCours = false;
  String? _erreur;

  /// L'heure du rappel du matin (null : désactivé), et l'autorisation d'Android refusée ou retirée (US-35).
  HeureRappel? _heureRappel;
  var _rappelBloque = false;

  /// L'heure du rappel du soir, montrée seulement si Android autorise les notifications ; refusé à l'activation
  /// (US-95 CA-1).
  HeureRappel? _heureRappelSoir;
  var _rappelSoirBloque = false;

  /// Android programme-t-il les rappels à l'heure pile (US-35 CA-8) ?
  var _heurePile = true;

  /// La date de la dernière sauvegarde, et une sauvegarde ou une restauration en cours (US-34).
  DateTime? _sauvegarde;
  var _sauvegardeEnCours = false;

  @override
  void initState() {
    super.initState();
    _charger();
    _chargerVoix();
  }

  // ------------------------------------------------------------------------------------- voix (US-69)

  static const _voix = Voix();
  static const _voixDuTelephone = 'Celle du téléphone';

  /// Les voix installées pour chaque langue des cours, et le réglage : la recherche des voix prend un instant, l'écran
  /// ne l'attend pas.
  final _voixInstallees = <String, List<VoixInstallee>>{};
  var _reglageVoix = const ReglageVoix();

  Future<void> _chargerVoix() async {
    final reglage = await widget.depotParametres.voix();
    final langues = await widget.depotParametres.languesDesCours();
    final installees = {for (final l in langues) l: await _voix.lister(l)};
    if (!mounted) return;
    setState(() {
      _reglageVoix = reglage;
      _voixInstallees.addAll(installees);
    });
  }

  /// Une ligne « Voix » par langue qui en a plusieurs (CA-2), et la vitesse, la même pour toutes.
  List<Widget> _lignesVoix() => [
    for (final (langue, voix) in _voixInstallees.entries.map((e) => (e.key, e.value)))
      if (voix.length > 1)
        LigneReglage(
          libelle: _voixInstallees.length == 1 ? 'Voix' : 'Voix : ${_minuscule(nomLangue(langue))}',
          valeur: voix.where((v) => v.id == _reglageVoix.parLangue[langue]).firstOrNull?.nom ?? _voixDuTelephone,
          appui: () => _choisirVoix(langue),
        ),
    if (_voixInstallees.values.any((v) => v.isNotEmpty))
      LigneReglage(
        libelle: 'Vitesse de la voix',
        valeur: _reglageVoix.lente ? 'Lente' : 'Normale',
        appui: _choisirVitesse,
      ),
  ];

  Future<void> _essayerVoix(String langue, ReglageVoix reglage) async {
    final lit = await _voix.lire(
      phraseDEssai(langue),
      langue: langue,
      voix: reglage.parLangue[langue],
      lente: reglage.lente,
    );
    if (!lit && mounted) signaler(context, 'Lecture impossible.', nature: NatureNotification.erreur);
  }

  Future<void> _choisirVoix(String langue) async {
    final avant = _reglageVoix;
    final installees = _voixInstallees[langue]!;
    final choisie = avant.parLangue[langue];
    final actuelle = installees.any((v) => v.id == choisie) ? choisie : null;
    final c = await ouvrirVoletChoix<String?>(
      context,
      titre: _voixInstallees.length == 1 ? 'Voix' : 'Voix : ${_minuscule(nomLangue(langue))}',
      actuel: actuelle,
      choix: [
        const Choix(null, _voixDuTelephone, explication: 'Choisie dans les paramètres d’Android.'),
        for (final v in installees) Choix(v.id, v.nom),
      ],
      fin: (c) => HautParleur(
        ecouter: () => _essayerVoix(langue, avant.avecVoix(langue, c.valeur)),
        libelle: c.valeur == null ? 'Écouter la voix du téléphone' : 'Écouter la voix ${c.libelle}',
      ),
    );
    _voix.arreter();
    if (c == null || c.valeur == choisie) return;
    await _changerVoix(avant.avecVoix(langue, c.valeur), 'Voix : ${_minuscule(c.libelle)}.');
  }

  Future<void> _choisirVitesse() async {
    final avant = _reglageVoix;
    final langue = _voixInstallees.entries.firstWhere((e) => e.value.isNotEmpty).key;
    final c = await ouvrirVoletChoix<bool>(
      context,
      titre: 'Vitesse de la voix',
      actuel: avant.lente,
      choix: const [
        Choix(false, 'Normale', explication: 'Réglée dans les paramètres d’Android.'),
        Choix(true, 'Lente'),
      ],
      fin: (c) => HautParleur(
        ecouter: () => _essayerVoix(langue, avant.avecVitesse(lente: c.valeur)),
        libelle: 'Écouter la vitesse ${_minuscule(c.libelle)}',
      ),
    );
    _voix.arreter();
    if (c == null || c.valeur == avant.lente) return;
    await _changerVoix(avant.avecVitesse(lente: c.valeur), 'Vitesse de la voix : ${_minuscule(c.libelle)}.');
  }

  /// Enregistre, et propose « Annuler » dans la notification (règle des champs).
  Future<void> _changerVoix(ReglageVoix reglage, String message) async {
    final avant = _reglageVoix;
    await _garderVoix(reglage);
    if (!mounted) return;
    signaler(
      context,
      message,
      action: ActionNotification(libelle: 'Annuler', icone: Icons.undo, faire: () => _garderVoix(avant)),
    );
  }

  Future<void> _garderVoix(ReglageVoix reglage) async {
    await widget.depotParametres.reglerVoix(reglage);
    if (mounted) setState(() => _reglageVoix = reglage);
  }

  static String _minuscule(String t) => t[0].toLowerCase() + t.substring(1);

  Future<void> _charger() async {
    // Les nouveautés à part : la lecture d'une ressource de l'application ne retient pas l'écran.
    unawaited(lireNouveautes().then((n) => mounted ? setState(() => _nouveautes = n) : null));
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
    // Le soir : 20 h au départ, actif seulement si les notifications sont autorisées (US-95 CA-1).
    final heureSoir = rappels != null && await rappels.notifieur.autorise() ? await rappels.depot.heureSoir() : null;
    final heurePile = rappels == null || await rappels.notifieur.heurePile();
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
        _heureRappelSoir = heureSoir,
        _heurePile = heurePile,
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

  /// « Scanner » : la clé lue dans un QR code remplit le champ et s'enregistre comme une clé collée (US-83 CA-2) ; un
  /// QR code sans clé, ou l'appareil photo refusé, est dit sous le champ, sans appeler de service (CA-3).
  Future<void> _scanner() async {
    final String? lu;
    try {
      lu = await widget.lireQrCode(context);
    } on AppareilPhotoRefuse {
      if (mounted) {
        setState(
          () => _erreur =
              'Strata n’a pas accès à l’appareil photo : autorisez-le dans les réglages d’Android, ou collez la clé.',
        );
      }
      return;
    }
    if (!mounted || lu == null) return;
    final cle = lu.trim();
    if (fournisseurDeCle(cle) == null) return _refuser('Ce QR code ne contient pas de clé d’accès.');
    _saisie.text = cle;
    await _enregistrer();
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
      backgroundColor: CouleursStrata.fond,
      builder: (contexte) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TeteVolet('Qualité (${cle.fournisseur.nomCourt})'),
              for (final (i, m) in modelesProposes[cle.fournisseur]!.indexed)
                ChoixVolet(
                  icone: const [Icons.workspace_premium_outlined, Icons.balance_outlined, Icons.savings_outlined][i],
                  libelle: m.nom,
                  explication: m.role,
                  actuel: m.id == _modele,
                  fin: m.id == _modele ? Icon(Icons.check, color: CouleursStrata.marine) : null,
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
    signaler(context, 'Qualité : ${choisi.nom}');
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

  /// « Thème » (US-91 CA-1) : un choix, enregistré et appliqué aussitôt, sans relancer (CA-5) ; « Annuler » dans la
  /// notification.
  Future<void> _choisirTheme() async {
    final avant = choixTheme.value;
    final c = await ouvrirVoletChoix<ChoixTheme>(
      context,
      titre: 'Thème',
      actuel: avant,
      choix: [for (final t in ChoixTheme.values) Choix(t, t.libelle, explication: t.explication)],
    );
    if (c == null || c.valeur == avant) return;
    await _reglerTheme(c.valeur);
    if (!mounted) return;
    signaler(
      context,
      'Thème : ${c.libelle}.',
      action: ActionNotification(libelle: 'Annuler', icone: Icons.undo, faire: () => _reglerTheme(avant)),
    );
  }

  Future<void> _reglerTheme(ChoixTheme theme) async {
    await widget.depotParametres.reglerTheme(theme);
    choixTheme.value = theme;
    if (mounted) setState(() {});
  }

  Future<void> _reglerRythme(RythmeMots rythme) async {
    await widget.depotParametres.reglerRythmeMots(rythme);
    if (mounted) setState(() => _rythme = rythme);
  }

  /// « − » ou « + » des cartes au plus par module : enregistré à chaque appui (US-22, règle des champs).
  Future<void> _reglerPlafond(int valeur) async {
    await widget.depotParametres.reglerPlafond(valeur);
    if (mounted) setState(() => _plafond = valeur);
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

  /// L'interrupteur du rappel du soir (US-95 CA-1) : comme celui du matin, Android demande l'autorisation s'il le
  /// faut.
  Future<void> _basculerRappelSoir(bool active) async {
    final rappels = widget.rappels!;
    if (active) {
      if (!await rappels.notifieur.autorise() && !await rappels.notifieur.demanderAutorisation()) {
        if (mounted) setState(() => _rappelSoirBloque = true);
        return;
      }
      await _reglerRappelSoir(await rappels.depot.heureSoir() ?? (heure: 20, minute: 0));
    } else {
      await rappels.depot.reglerSoir(null);
      if (!mounted) return;
      setState(() => _heureRappelSoir = null);
      final programme = await _reprogrammer();
      if (programme && mounted) signaler(context, 'Rappel du soir désactivé.');
    }
  }

  Future<void> _reglerRappelSoir(HeureRappel heure) async {
    await widget.rappels!.depot.reglerSoir(heure);
    if (!mounted) return;
    setState(() => (_heureRappelSoir = heure, _rappelSoirBloque = false));
    final programme = await _reprogrammer();
    if (programme && mounted) signaler(context, 'Rappel chaque soir à ${heureEnClair(heure)}.');
  }

  Future<void> _changerHeureRappelSoir() async {
    final choisie = await widget.choisirHeure(context, _heureRappelSoir ?? (heure: 20, minute: 0));
    if (choisie != null) await _reglerRappelSoir(choisie);
  }

  /// « Heure pile » (US-35 CA-8) : la page « Alarmes et rappels » d'Android ; autorisée, les rappels sont
  /// reprogrammés à l'heure pile.
  Future<void> _autoriserHeurePile() async {
    final accordee = await widget.rappels!.notifieur.autoriserHeurePile();
    if (!mounted || !accordee) return;
    setState(() => _heurePile = true);
    if (await _reprogrammer() && mounted) signaler(context, 'Rappels à l’heure pile.');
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
    nouveautes: _nouveautes,
    sauvegarde: widget.depotSauvegarde == null ? null : etatSauvegarde(_sauvegarde, widget.horloge()),
    sauvegardeEnCours: _sauvegardeEnCours,
    rappel: widget.rappels == null ? null : (heure: _heureRappel, bloque: _rappelBloque),
    basculerRappel: _basculerRappel,
    changerHeureRappel: _changerHeureRappel,
    rappelSoir: widget.rappels == null ? null : (heure: _heureRappelSoir, bloque: _rappelSoirBloque),
    basculerRappelSoir: _basculerRappelSoir,
    changerHeureRappelSoir: _changerHeureRappelSoir,
    autoriserHeurePile: _heurePile || (_heureRappel == null && _heureRappelSoir == null) ? null : _autoriserHeurePile,
    ouvrirReglagesAndroid: () => widget.rappels?.notifieur.ouvrirReglages(),
    sauvegarder: _sauvegarder,
    restaurer: _restaurer,
    cle: _cle,
    plafond: _plafond,
    rythme: _rythme,
    choisirRythme: _choisirRythme,
    theme: choixTheme.value,
    choisirTheme: _choisirTheme,
    lignesVoix: _lignesVoix(),
    modele: _modele,
    choisirModele: _choisirModele,
    cleOuverte: _cle == null || _ouvert,
    cleActive: _ouvert,
    reglerPlafond: _reglerPlafond,
    controleur: _saisie,
    masquer: _masquer,
    enCours: _enCours,
    erreur: _erreur,
    ouvrirCle: () => setState(() => _ouvert = true),
    basculerMasque: () => setState(() => _masquer = !_masquer),
    saisieChangee: () => setState(() => _erreur = null),
    enregistrer: _enregistrer,
    annuler: _annuler,
    scanner: _scanner,
  );
}

/// Ce que montre l'écran, sans accès au coffre ni à la base (sert aussi aux aperçus).
class VueParametres extends StatelessWidget {
  const VueParametres({
    super.key,
    required this.charge,
    this.version,
    this.nouveautes = const [],
    required this.cle,
    required this.plafond,
    required this.cleOuverte,
    this.cleActive = false,
    this.reglerPlafond,
    this.rythme = RythmeMots.normal,
    this.choisirRythme,
    this.theme = ChoixTheme.telephone,
    this.choisirTheme,
    this.lignesVoix = const [],
    this.modele,
    this.choisirModele,
    required this.controleur,
    required this.masquer,
    required this.enCours,
    required this.erreur,
    required this.ouvrirCle,
    required this.basculerMasque,
    required this.saisieChangee,
    required this.enregistrer,
    required this.annuler,
    this.scanner,
    this.sauvegarde,
    this.sauvegardeEnCours = false,
    this.rappel,
    this.basculerRappel,
    this.changerHeureRappel,
    this.rappelSoir,
    this.basculerRappelSoir,
    this.changerHeureRappelSoir,
    this.autoriserHeurePile,
    this.ouvrirReglagesAndroid,
    this.sauvegarder,
    this.restaurer,
  });

  final bool charge;

  /// La version installée, dans « À propos » (US-42 CA-1) ; null pendant le chargement.
  final String? version;

  /// Les nouveautés de la version installée, en tête d'« À propos » (US-42 CA-1).
  final List<String> nouveautes;

  /// Le rappel du matin (US-35) : son heure (null : désactivé) et l'autorisation refusée ; null, pas de section.
  final ({HeureRappel? heure, bool bloque})? rappel;
  final ValueChanged<bool>? basculerRappel;
  final VoidCallback? changerHeureRappel;

  /// Le rappel du soir (US-95), comme celui du matin ; null, pas de ligne.
  final ({HeureRappel? heure, bool bloque})? rappelSoir;
  final ValueChanged<bool>? basculerRappelSoir;
  final VoidCallback? changerHeureRappelSoir;
  final VoidCallback? ouvrirReglagesAndroid;

  /// Un rappel actif, que le téléphone peut retarder : la ligne « Heure pile » (US-35 CA-8) ; null, pas de ligne.
  final VoidCallback? autoriserHeurePile;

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

  /// Règle les cartes au plus par module (US-22) ; null dans les aperçus.
  final ValueChanged<int>? reglerPlafond;

  /// Le modèle en cours (US-39) ; null sans clé, et le cadre n'apparaît pas.
  /// Le rythme des mots des cours de langue (US-59 CA-2).
  final RythmeMots rythme;
  final VoidCallback? choisirRythme;

  /// Le thème (US-91 CA-1).
  final ChoixTheme theme;
  final VoidCallback? choisirTheme;

  /// La voix des cours de langue et sa vitesse (US-69) ; vide sans cours de langue, ou sans voix.
  final List<Widget> lignesVoix;
  final String? modele;
  final VoidCallback? choisirModele;

  final TextEditingController controleur;
  final bool masquer;
  final bool enCours;
  final String? erreur;
  final VoidCallback ouvrirCle;
  final VoidCallback basculerMasque;
  final VoidCallback saisieChangee;
  final VoidCallback enregistrer;
  final VoidCallback annuler;

  /// « Scanner » : lire la clé dans un QR code (US-83) ; null, pas de bouton.
  final VoidCallback? scanner;

  /// Un rappel qui demande d'agir : notifications refusées, ou heure pile à autoriser (US-35 CA-3, CA-8).
  bool get rappelAFaire =>
      autoriserHeurePile != null ||
      ((rappel?.bloque ?? false) && rappel?.heure == null) ||
      ((rappelSoir?.bloque ?? false) && rappelSoir?.heure == null);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CouleursStrata.grisClair,
      appBar: AppBar(title: const Text('Paramètres'), actions: const [BoutonSignaler()]),
      body: !charge
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                // Une version à installer ne se cache pas dans « À propos », replié (US-44).
                const LigneVersionDisponible(),
                // Sans clé, c'est ce qu'il y a à faire : en tête, ouvert (US-63 CA-4).
                if (cle == null) ...[
                  BlocRepliable(
                    icone: Icons.auto_awesome,
                    titre: 'Intelligence artificielle',
                    resume: 'Clé d’accès, nombre de cartes',
                    aFaire: 'Clé à ajouter',
                    ouvert: true,
                    children: [_saisieCle(context), _lignePlafond()],
                  ),
                  const SizedBox(height: 12),
                ],
                // Pendant qu'on remplace la clé, le reste est estompé et ne réagit pas (US-22 CA-5).
                _Estompe(
                  actif: cleActive,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      BlocRepliable(
                        icone: Icons.school_outlined,
                        titre: 'Apprentissage',
                        resume:
                            '${rappel == null ? 'Rythme des mots' : 'Rappels, rythme des mots'}'
                            '${lignesVoix.isEmpty ? '' : ', voix'}',
                        // Replié à l'arrivée, comme les autres (retours du 18/12), sauf s'il y a quelque chose à faire :
                        // notifications refusées, heure pile à autoriser.
                        ouvert: rappelAFaire,
                        children: [
                          LignesReglages(
                            key: const ValueKey('cadre-apprentissage'),
                            lignes: [
                              if (rappel case final r?)
                                _LigneRappel(
                                  heure: r.heure,
                                  bloque: r.bloque,
                                  basculer: basculerRappel,
                                  changerHeure: changerHeureRappel,
                                  ouvrirReglages: ouvrirReglagesAndroid,
                                ),
                              if (rappelSoir case final r?)
                                _LigneRappel(
                                  soir: true,
                                  heure: r.heure,
                                  bloque: r.bloque,
                                  basculer: basculerRappelSoir,
                                  changerHeure: changerHeureRappelSoir,
                                  ouvrirReglages: ouvrirReglagesAndroid,
                                ),
                              if (autoriserHeurePile case final autoriser?) _LigneHeurePile(autoriser: autoriser),
                              LigneReglage(
                                libelle: 'Rythme des mots',
                                valeur: rythme.libelle,
                                appui: choisirRythme,
                                aide: 'Pour les cours de langue.',
                              ),
                              ...lignesVoix,
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      BlocRepliable(
                        icone: Icons.contrast,
                        titre: 'Affichage',
                        resume: 'Thème',
                        children: [
                          LignesReglages(
                            key: const ValueKey('cadre-affichage'),
                            lignes: [
                              LigneReglage(
                                libelle: 'Thème',
                                valeur: theme.libelle,
                                appui: choisirTheme,
                                aide: 'Sombre : pour réviser le soir sans être ébloui.',
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (sauvegarde case final etat?) ...[
                        BlocRepliable(
                          icone: Icons.save_outlined,
                          titre: 'Mes données',
                          resume: 'Sauvegarder, restaurer',
                          fin: (pastille: _PastilleSauvegarde(etat: etat), lue: etat.texte),
                          children: [
                            _CadreSauvegarde(
                              enCours: sauvegardeEnCours,
                              sauvegarder: sauvegarder,
                              restaurer: restaurer,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  ),
                ),
                if (cle case final c?) ...[
                  BlocRepliable(
                    icone: Icons.auto_awesome,
                    titre: 'Intelligence artificielle',
                    resume: 'Clé d’accès, modèle, nombre de cartes',
                    aFaire: switch (c.etat) {
                      EtatCle.refusee => 'Clé refusée',
                      EtatCle.nonVerifiee => 'Clé non vérifiée',
                      _ => null,
                    },
                    ouvert: cleOuverte || c.etat == EtatCle.refusee,
                    children: [
                      if (cleOuverte)
                        _saisieCle(context)
                      else
                        InkWell(
                          key: const ValueKey('cadre-cle'),
                          onTap: ouvrirCle,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: CleEnLecture(cle: c)),
                                Icon(
                                  Icons.edit_outlined,
                                  size: 22,
                                  color: CouleursStrata.marine,
                                  semanticLabel: 'Modifier',
                                ),
                              ],
                            ),
                          ),
                        ),
                      _Estompe(
                        actif: cleActive,
                        child: LignesReglages(
                          lignes: [
                            if (modele case final m?)
                              LigneReglage(libelle: 'Qualité', valeur: nomModele(m), appui: choisirModele),
                            _lignePlafond(),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                _Estompe(
                  actif: cleActive,
                  child: _APropos(version: version ?? '', nouveautes: nouveautes),
                ),
                // Construction d'essai seulement (T-13 CA-5) : une erreur imprévue, hors du framework, donc fatale,
                // dont le message contient de quoi éprouver le filtre du rapport (CA-2).
                if (plantageEssai) ...[
                  const SizedBox(height: 20),
                  const TitreSection('Essai'),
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

  Widget _lignePlafond() => LigneNombre(
    libelle: 'Cartes générées au maximum par module',
    aide: 'Valeur par défaut de vos cours, pour les modules avec des documents.',
    valeur: plafond,
    min: plafondCartesMin,
    max: plafondCartesMax,
    pas: 5,
    auChangement: reglerPlafond ?? (_) {},
  );

  Widget _saisieCle(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final cleActuelle = cle;
    return Padding(
      key: const ValueKey('saisie-cle'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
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
          if (scanner case final lire?) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
                label: 'Lire la clé dans un QR code',
                button: true,
                excludeSemantics: true,
                child: OutlinedButton.icon(
                  onPressed: enCours ? null : lire,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scanner'),
                ),
              ),
            ),
          ],
          // Sans clé, ce qui part vers le service, en une ligne (US-42 CA-3) ; le détail est dans « À propos ».
          if (cleActuelle == null) ...[
            const SizedBox(height: 6),
            Text(
              'Seules les sections de vos documents, et les cartes que vous faites approfondir ou expliquer, avec votre réponse, sont envoyées à ce service.',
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
          ],
          const SizedBox(height: 14),
          BoutonsReglage(annuler: cleActuelle == null ? null : annuler, enregistrer: enregistrer, enCours: enCours),
        ],
      ),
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

/// Ce qui est envoyé au service d'IA, et ce qui reste sur le téléphone (US-42 CA-2, US-44 CA-8, US-48).
const ceQuiEstEnvoye = [
  'Pour créer les cartes : les sections de vos documents, ou vos mots, au service d’IA de votre clé (Claude ou '
      'Mistral).',
  'Pour « Approfondir » : la carte, son éclaircissement et le texte de sa section.',
  'Vos sauvegardes, quand vous les faites.',
  'Les rapports de plantage et la vérification des mises à jour, sans contenu.',
  'Quand vous lisez une phrase à voix haute : votre voix, si le service vocal de votre téléphone passe par internet. '
      'L’enregistrement de Strata reste sur le téléphone et s’efface à la carte suivante.',
];

/// « À propos » (US-42) : la version, à citer dans un signalement, ses nouveautés (CA-1, retours du 18/12), puis
/// « Vos données », ce qui quitte le téléphone (CA-2), et « Licences », la page standard de Flutter des licences des
/// bibliothèques.
class _APropos extends StatelessWidget {
  const _APropos({required this.version, required this.nouveautes});
  final String version;
  final List<String> nouveautes;

  @override
  Widget build(BuildContext context) {
    final texte = Theme.of(context).textTheme.bodyMedium?.copyWith(color: CouleursStrata.texte);
    return BlocRepliable(
      key: const ValueKey('cadre-a-propos'),
      icone: Icons.info_outline,
      titre: 'À propos',
      resume: version,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Le résumé du bloc disparaît quand il est déplié : la version reste en tête (retours du 18/12).
              Text(version, key: const ValueKey('version-installee'), style: texte),
              const SizedBox(height: 12),
              if (nouveautes.isNotEmpty) ...[
                Text('Nouveautés de cette version', style: texte?.copyWith(fontWeight: FontWeight.w700)),
                _Puces(lignes: nouveautes, style: texte),
                const SizedBox(height: 16),
              ],
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _vosDonnees(context),
                    icon: const Icon(Icons.shield_outlined),
                    label: const Text('Vos données'),
                  ),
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
        ),
      ],
    );
  }

  /// « Vos données » (US-42 CA-2, US-44 CA-8) : ce qui quitte le téléphone, et ce qui y reste.
  Future<void> _vosDonnees(BuildContext context) {
    final texte = Theme.of(context).textTheme.bodyMedium?.copyWith(color: CouleursStrata.texte);
    return showDialog<void>(
      context: context,
      builder: (contexte) => AlertDialog(
        title: const Text('Ce qui quitte votre téléphone'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Puces(lignes: ceQuiEstEnvoye, style: texte),
              const SizedBox(height: 8),
              Text('Le reste (cours, autres cartes, séances) ne le quitte pas.', style: texte),
            ],
          ),
        ),
        actions: [FilledButton(onPressed: () => Navigator.of(contexte).pop(), child: const Text('Fermer'))],
      ),
    );
  }
}

/// Une liste à puces, la puce tue au lecteur d'écran.
class _Puces extends StatelessWidget {
  const _Puces({required this.lignes, this.style});
  final List<String> lignes;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final l in lignes)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(child: Text('•  ', style: style)),
              Expanded(child: Text(l, style: style)),
            ],
          ),
        ),
    ],
  );
}

/// La clé enregistrée, en lecture : fournisseur, clé masquée, état de la vérification.
class CleEnLecture extends StatelessWidget {
  const CleEnLecture({super.key, required this.cle});

  final CleEnregistree cle;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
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
        CouleursStrata.surAmbre,
      ),
      EtatCle.refusee => ('Refusée par le service', Icons.block, CouleursStrata.dangerPlein, CouleursStrata.blanc),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.key, size: 18, color: CouleursStrata.marine),
            const SizedBox(width: 6),
            Text(cle.fournisseur.nom, style: textes.titleMedium?.copyWith(color: CouleursStrata.marine)),
          ],
        ),
        const SizedBox(height: 8),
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

/// Style des boutons à contour des cadres de réglages : contour et icône marine.
final _styleContour = IconButton.styleFrom(
  foregroundColor: CouleursStrata.marine,
  side: BorderSide(color: CouleursStrata.marine, width: 1.5),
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
        style: IconButton.styleFrom(backgroundColor: CouleursStrata.marine, foregroundColor: CouleursStrata.surMarine),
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

/// L'état de la sauvegarde, à côté du titre « Mes données » (US-34 CA-1, US-63 CA-4) : ambre, à faire ; verte, faite,
/// datée.
class _PastilleSauvegarde extends StatelessWidget {
  const _PastilleSauvegarde({required this.etat});
  final ({bool ambre, String texte}) etat;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return Container(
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
            color: etat.ambre ? CouleursStrata.surAmbre : CouleursStrata.blanc,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              etat.texte,
              style: textes.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: etat.ambre ? CouleursStrata.surAmbre : CouleursStrata.blanc,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Le cadre de la sauvegarde (US-34 CA-1) : ce que contient la copie, « Restaurer » et « Sauvegarder ».
class _CadreSauvegarde extends StatelessWidget {
  const _CadreSauvegarde({required this.enCours, this.sauvegarder, this.restaurer});
  final bool enCours;
  final VoidCallback? sauvegarder;
  final VoidCallback? restaurer;

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: const ValueKey('cadre-sauvegarde'),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Vos cours, cartes et séances, dans un fichier à ranger où vous voulez (OneDrive…), sans la clé d’accès.',
            style: TextStyle(fontSize: 14, height: 20 / 14, color: CouleursStrata.texte),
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
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: CouleursStrata.surMarine),
                        )
                      : const Icon(Icons.save_outlined),
                  label: const Text('Sauvegarder'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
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

/// La ligne du rappel du matin (US-35 CA-1 à CA-3), ou du soir (US-95 CA-1) : son heure dessous, qui ouvre l'horloge d'Android, et un
/// interrupteur à droite, réglé directement ; l'autorisation refusée, la ligne le dit, avec « Autoriser ».
/// Les rappels peuvent arriver jusqu'à une heure en retard (US-35 CA-8) : « Heure pile » ouvre « Alarmes et
/// rappels » d'Android.
class _LigneHeurePile extends StatelessWidget {
  const _LigneHeurePile({required this.autoriser});
  final VoidCallback autoriser;

  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('rappel-heure-pile'),
    padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            'Le téléphone peut retarder les rappels jusqu’à une heure.',
            style: TextStyle(fontSize: 13, color: CouleursStrata.texteSecondaire),
          ),
        ),
        const SizedBox(width: 12),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: autoriser,
          icon: const Icon(Icons.alarm),
          label: const Text('Heure pile'),
        ),
      ],
    ),
  );
}

class _LigneRappel extends StatelessWidget {
  const _LigneRappel({
    this.soir = false,
    required this.heure,
    required this.bloque,
    this.basculer,
    this.changerHeure,
    this.ouvrirReglages,
  });
  final bool soir;
  final HeureRappel? heure;
  final bool bloque;
  final ValueChanged<bool>? basculer;
  final VoidCallback? changerHeure;
  final VoidCallback? ouvrirReglages;

  @override
  Widget build(BuildContext context) {
    final h = heure;
    final refuse = bloque && h == null;
    final petit = TextStyle(fontSize: 13, color: CouleursStrata.texteSecondaire);
    final titre = soir ? 'Rappel du soir' : 'Rappel du matin';
    final condition = soir ? 'Si la séance du jour n’est pas terminée' : 'S’il y a des cartes à revoir';
    final suffixe = soir ? '-soir' : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: InkWell(
                key: ValueKey('heure-rappel$suffixe'),
                onTap: h == null ? null : changerHeure,
                child: Semantics(
                  button: h != null,
                  label: h == null
                      ? titre
                      : '${soir ? 'Heure du rappel du soir' : 'Heure du rappel'} : ${heureEnClair(h)}',
                  excludeSemantics: true,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 60),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(titre, style: TextStyle(fontSize: 15, color: CouleursStrata.texte)),
                                Text(switch (h) {
                                  _ when refuse => 'Notifications refusées par le téléphone.',
                                  null => '$condition.',
                                  _ => '$condition, à ${heureEnClair(h)}.',
                                }, style: petit),
                              ],
                            ),
                          ),
                          if (h != null) Icon(Icons.expand_more, color: CouleursStrata.marine),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Semantics(
                label: titre,
                child: Switch(key: ValueKey('interrupteur-rappel$suffixe'), value: h != null, onChanged: basculer),
              ),
            ),
          ],
        ),
        if (refuse)
          Padding(
            key: ValueKey('rappel-bloque$suffixe'),
            padding: const EdgeInsets.fromLTRB(16, 0, 12, 10),
            child: Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: ouvrirReglages,
                icon: const Icon(Icons.settings_outlined),
                label: const Text('Autoriser'),
              ),
            ),
          ),
      ],
    );
  }
}
