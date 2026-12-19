// Déroulement de la génération des cartes d'un module (US-05) : étapes, arrêt, erreurs.
//
// Le générateur vit aussi longtemps que l'application, pas qu'un écran : quitter la fiche du module ne coupe pas
// la génération (CA-11), et la fiche retrouve l'étape en cours en se rebranchant sur [Generateur.suivre].
// Si l'application est fermée, la génération restée « en cours » est nettoyée au lancement suivant (CA-7).
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../donnees/cle_acces.dart';
import '../donnees/depot_cours.dart';
import '../donnees/depot_generations.dart';
import '../donnees/depot_mots.dart';
import '../donnees/depot_parametres.dart';
import '../donnees/modeles_ia.dart';
import '../donnees/service_ia.dart';
import '../donnees/service_lot.dart';
import '../donnees/travail.dart';
import 'generation.dart';
import 'generation_differee.dart';
import 'generation_mots.dart';
import 'generation_sujet.dart';
import 'proposition_theme.dart';
import 'traduction.dart';
import 'transcription.dart';

/// Étapes montrées pendant une génération (CA-1).
enum EtapeGeneration {
  preparation('Préparation des sections'),
  redaction('Rédaction des cartes'),
  controles('Contrôles automatiques');

  const EtapeGeneration(this.libelle);
  final String libelle;
}

/// Où en est la génération d'un module.
sealed class EtatGeneration {
  const EtatGeneration();
}

class GenerationEnCours extends EtatGeneration {
  const GenerationEnCours(this.etape, {this.cartesRedigees = 0, this.sujet});
  final EtapeGeneration etape;

  /// Cartes déjà rédigées par le service (compteur de l'étape « Rédaction des cartes »).
  final int cartesRedigees;

  /// Le sujet de grammaire en cours (US-56 CA-10), [cartesRedigees] ne comptant alors que ses cartes ; null sinon.
  final String? sujet;
}

/// Une durée en clair : « 45 s », « 3 min 10 s », « 2 min ».
String dureeEnClair(Duration d) {
  final (min, s) = (d.inMinutes, d.inSeconds % 60);
  return [if (min > 0) '$min min', if (s > 0 || min == 0) '$s s'].join(' ');
}

class GenerationTerminee extends EtatGeneration {
  const GenerationTerminee({
    required this.cartes,
    required this.ecartees,
    this.doublons = 0,
    this.motsEnAttente = 0,
    this.duree = Duration.zero,
  });

  /// Le temps qu'elle a pris, dit dans le bandeau à partir de quelques secondes (US-56 CA-10).
  final Duration duree;
  final int cartes;

  /// Mots restés en attente, sans carte gardée (US-51 CA-5) : ils seront repris à la génération suivante.
  final int motsEnAttente;

  /// Cartes écartées par les contrôles automatiques (US-05 CA-8).
  final int ecartees;

  /// Cartes écartées comme doublons (US-06 CA-2).
  final int doublons;

  /// Bandeau de fin (US-05 CA-2, US-06 CA-3) : « 28 cartes générées, 2 écartées », « …, 1 écartée comme doublon »,
  /// « …, 3 écartées, dont 2 doublons ».
  String get annonce {
    final generees =
        (cartes == 1 ? '1 carte générée' : '$cartes cartes générées') +
        (duree.inSeconds >= 5 ? ' en ${dureeEnClair(duree)}' : '');
    final total = ecartees + doublons;
    if (motsEnAttente > 0) {
      final attente = motsEnAttente == 1 ? '1 mot reste en attente' : '$motsEnAttente mots restent en attente';
      return '$generees, $attente';
    }
    if (total == 0) return generees;
    final ecart = '$total ${total == 1 ? 'écartée' : 'écartées'}';
    if (doublons == 0) return '$generees, $ecart';
    final mot = doublons == 1 ? 'doublon' : 'doublons';
    if (ecartees == 0) return '$generees, $ecart comme $mot';
    return '$generees, $ecart, dont $doublons $mot';
  }
}

/// Cause d'une génération échouée, montrée sous le nom du module dans la liste (maquette de la ligne de module, cas 4).
enum CauseEchec {
  connexion('pas de connexion'),
  cle('clé d’accès refusée'),
  service('service indisponible'),
  modele('modèle refusé'),
  reponse('réponse inutilisable');

  const CauseEchec(this.libelle);
  final String libelle;

  static CauseEchec de(Object erreur) => switch (erreur) {
    SansConnexion() => connexion,
    CleRefuseeParLeService() => cle,
    ServiceIndisponible() => service,
    ModeleRefuse() => modele,
    _ => reponse,
  };
}

class GenerationEchoueeEtat extends EtatGeneration {
  const GenerationEchoueeEtat(this.message, {this.versParametres = false});
  final String message;

  /// L'erreur se corrige dans les Paramètres (clé absente ou refusée) : l'écran y renvoie.
  final bool versParametres;
}

class GenerationArreteeEtat extends EtatGeneration {
  const GenerationArreteeEtat();
}

/// La demande est partie en lot chez le fournisseur, à [envoyee] (heure du téléphone) : on attend sa réponse (US-84).
class GenerationEnAttente extends EtatGeneration {
  const GenerationEnAttente(this.envoyee);
  final DateTime envoyee;
}

class Generateur {
  Generateur({
    required Database base,
    required this._service,
    required this._depotCle,
    this._travail,
    ServiceLot? lots,
    TacheDeFond? fond,
  }) : _base = base,
       _depot = DepotGenerations(base),
       _lots = lots,
       _suiviLots = lots == null ? null : SuiviLots(base: base, service: lots, depotCle: _depotCle, fond: fond),
       _fond = fond;

  /// Le service par lot de la génération en différé (US-84) ; absent : seulement « Maintenant ».
  final ServiceLot? _lots;
  final SuiviLots? _suiviLots;
  final TacheDeFond? _fond;

  /// La génération en différé est-elle proposée ? (US-84 CA-1)
  bool get differePropose => _lots != null;

  /// Un lot au moins attend sa réponse (US-84).
  bool get enAttente => _suivis.values.any((s) => s.value is GenerationEnAttente);

  final Database _base;

  /// La base, pour les écrans qui comptent ce qu'ils vont envoyer (mots en attente, US-51).
  Database get base => _base;
  final ServiceIa _service;
  final DepotCle _depotCle;

  /// Dit à Android qu'une génération est en cours (US-67) ; absent dans les tests.
  final Travail? _travail;
  var _generations = 0;

  /// Demande les mots d'un thème (US-75), avec le même service et la même clé.
  ProposeurTheme get proposeurTheme => ProposeurTheme(base: _base, service: _service, depotCle: _depotCle);

  /// Traduit un mot tapé dans sa langue (US-77), avec le même service et la même clé.
  Traducteur get traducteur => Traducteur(base: _base, service: _service, depotCle: _depotCle);

  /// Transcrit les photos d'un cours imprimé (US-82), avec le même service et la même clé.
  Transcripteur get transcripteur => Transcripteur(base: _base, service: _service, depotCle: _depotCle);

  /// Vrai si une clé d'accès est enregistrée : sans elle, l'assistant la demande avant de générer (US-40 CA-2).
  Future<bool> aUneCle() async => await _depotCle.lire() != null;
  final DepotGenerations _depot;
  final _suivis = <int, ValueNotifier<EtatGeneration?>>{};
  final _annulations = <int, Annulation>{};
  final _causes = <int, CauseEchec>{};
  final _chronos = <int, Stopwatch>{};

  /// Depuis quand la dernière génération d'un module est lancée (US-56 CA-10).
  Duration ecoule(int moduleId) => _chronos[moduleId]?.elapsed ?? Duration.zero;

  /// Cause du dernier échec d'un module, gardée après la fermeture du message, tant que l'application tourne ;
  /// null après un redémarrage (la cause n'est pas enregistrée dans la base).
  CauseEchec? causeEchec(int moduleId) => _causes[moduleId];

  /// La cause du dernier échec, tous modules confondus, pour un signalement (US-41 CA-4) ; null s'il n'y en a pas eu
  /// depuis le lancement.
  CauseEchec? derniereCause;

  /// L'état de la génération d'un module, à écouter ; null s'il n'y en a pas (ou si elle a été oubliée).
  ValueListenable<EtatGeneration?> suivre(int moduleId) => _suivi(moduleId);

  ValueNotifier<EtatGeneration?> _suivi(int moduleId) => _suivis.putIfAbsent(moduleId, () => ValueNotifier(null));

  bool enCours(int moduleId) => _suivis[moduleId]?.value is GenerationEnCours;

  /// Oublie l'issue d'une génération une fois montrée (bandeau lu, erreur fermée).
  void oublier(int moduleId) {
    if (!enCours(moduleId)) _suivis[moduleId]?.value = null;
  }

  /// « Arrêter » (CA-10, RG-53).
  void arreter(int moduleId) => _annulations[moduleId]?.annuler();

  /// Lance la génération des cartes d'un module ; se termine quand elle est finie, quelle qu'en soit l'issue.
  Future<void> lancer(int moduleId) => _auTravail(moduleId, () => _lancer(moduleId));

  /// [generer], déclaré à Android tant qu'une génération au moins est en cours (US-67 CA-1).
  Future<void> _auTravail(int moduleId, Future<void> Function() generer) async {
    if (enCours(moduleId)) return;
    if (_generations++ == 0) _travail?.commencer();
    try {
      await generer();
    } finally {
      if (--_generations == 0) _travail?.terminer();
    }
  }

  /// Une connexion perdue alors que Strata n'était plus à l'écran vient d'Android, pas du réseau (US-67 CA-4).
  String _messageDe(ErreurServiceIa e) => e is SansConnexion && (_travail?.horsEcran ?? false)
      ? 'La génération a été coupée pendant que Strata n’était plus à l’écran. Relancez-la.'
      : e.message;

  Future<void> _lancer(int moduleId) async {
    final suivi = _suivi(moduleId);
    _causes.remove(moduleId);
    _chronos[moduleId] = Stopwatch()..start();
    suivi.value = const GenerationEnCours(EtapeGeneration.preparation);

    final cle = await _depotCle.pourAppeler();
    if (cle == null) {
      suivi.value = const GenerationEchoueeEtat(
        'Aucune clé d’accès au service d’IA n’est enregistrée. Ajoutez-la dans les Paramètres.',
        versParametres: true,
      );
      return;
    }
    final annulation = _annulations[moduleId] = Annulation();
    int? generationId;
    try {
      final demande = await DemandeModule.lire(_base, moduleId, cle.fournisseur);
      generationId = await _depot.commencer(
        moduleId: moduleId,
        serviceIa: cle.fournisseur == Fournisseur.claude ? 'claude' : 'mistral',
        sujet: demande.sujet,
      );

      suivi.value = const GenerationEnCours(EtapeGeneration.redaction);
      var redigees = 0;
      final reponse = await _service.generer(
        cle: cle.cle,
        fournisseur: cle.fournisseur,
        consigne: demande.consigne,
        message: demande.message,
        schema: demande.schema,
        modele: demande.modele,
        effort: demande.effort,
        annulation: annulation,
        progression: (recu) {
          final n = compterCartesRedigees(recu);
          if (n != redigees && !annulation.annulee) {
            redigees = n;
            suivi.value = GenerationEnCours(EtapeGeneration.redaction, cartesRedigees: n);
            _travail?.avancer(n);
          }
        },
      );
      if (annulation.annulee) throw const GenerationArretee();

      suivi.value = GenerationEnCours(EtapeGeneration.controles, cartesRedigees: redigees);
      final lues = demande.lireReponse(reponse.texte);
      await _depot.terminer(
        generationId,
        cartes: lues.cartes,
        serviceIa: reponse.modele,
        doublons: lues.doublons,
        jetonsEntree: reponse.jetonsEntree,
        jetonsSortie: reponse.jetonsSortie,
      );
      suivi.value = GenerationTerminee(
        cartes: lues.cartes.length,
        ecartees: lues.ecartees,
        doublons: lues.doublons,
        duree: ecoule(moduleId),
      );
    } on GenerationArretee {
      if (generationId != null) await _depot.abandonner(generationId, IssueGeneration.interrompue);
      suivi.value = const GenerationArreteeEtat();
    } on ErreurServiceIa catch (e) {
      _causes[moduleId] = derniereCause = CauseEchec.de(e);
      if (generationId != null) await _depot.abandonner(generationId, IssueGeneration.echouee);
      suivi.value = GenerationEchoueeEtat(
        _messageDe(e),
        versParametres: e is CleRefuseeParLeService || e is ModeleRefuse,
      );
    } on GenerationEchouee catch (e) {
      _causes[moduleId] = derniereCause = CauseEchec.reponse;
      if (generationId != null) await _depot.abandonner(generationId, IssueGeneration.echouee);
      suivi.value = GenerationEchoueeEtat(e.message);
    } catch (e, pile) {
      debugPrint('US-05 génération : erreur inattendue : $e\n$pile');
      _causes[moduleId] = derniereCause = CauseEchec.reponse;
      if (generationId != null) await _depot.abandonner(generationId, IssueGeneration.echouee);
      suivi.value = const GenerationEchoueeEtat('La génération a échoué. Relancez-la.');
    } finally {
      _annulations.remove(moduleId);
    }
  }

  // ------------------------------------------------------------------------------------- en différé (US-84)

  /// « En différé » : envoie la demande en lot et attend sa réponse, que [verifierLots] range (CA-2).
  Future<void> lancerEnDiffere(int moduleId) async {
    final lots = _lots!;
    if (enCours(moduleId) || _suivis[moduleId]?.value is GenerationEnAttente) return;
    final suivi = _suivi(moduleId);
    _causes.remove(moduleId);
    suivi.value = const GenerationEnCours(EtapeGeneration.preparation);
    final cle = await _depotCle.pourAppeler();
    if (cle == null) {
      suivi.value = const GenerationEchoueeEtat(
        'Aucune clé d’accès au service d’IA n’est enregistrée. Ajoutez-la dans les Paramètres.',
        versParametres: true,
      );
      return;
    }
    int? generationId;
    try {
      final demande = await DemandeModule.lire(_base, moduleId, cle.fournisseur);
      final id = generationId = await _depot.commencer(
        moduleId: moduleId,
        serviceIa: cle.fournisseur.code,
        sujet: demande.sujet,
      );
      final lotId = await lots.envoyer(
        cle: cle.cle,
        fournisseur: cle.fournisseur,
        modele: demande.modele,
        demandes: [
          DemandeLot(
            id: idDemande(id),
            consigne: demande.consigne,
            message: demande.message,
            schema: demande.schema,
            effort: demande.effort,
          ),
        ],
      );
      await _depot.attacherLot([id], lotId);
      generationId = null;
      await _fond?.suivre();
      suivi.value = GenerationEnAttente(DateTime.now());
    } on ErreurServiceIa catch (e) {
      if (generationId != null) await _depot.abandonner(generationId, IssueGeneration.echouee);
      _causes[moduleId] = derniereCause = CauseEchec.de(e);
      suivi.value = GenerationEchoueeEtat(e.message, versParametres: e is CleRefuseeParLeService || e is ModeleRefuse);
    } catch (e, pile) {
      if (generationId != null) await _depot.abandonner(generationId, IssueGeneration.echouee);
      debugPrint('US-84 envoi en lot : erreur inattendue : $e\n$pile');
      _causes[moduleId] = derniereCause = CauseEchec.reponse;
      suivi.value = const GenerationEchoueeEtat('La génération a échoué. Relancez-la.');
    }
  }

  /// Les lots partis avant un redémarrage : la fiche du module les retrouve (CA-4).
  Future<void> chargerAttentes() async {
    for (final lot in await _depot.lotsEnAttente()) {
      final suivi = _suivi(lot.moduleId);
      if (suivi.value == null) suivi.value = GenerationEnAttente(lot.envoye.toLocal());
    }
  }

  /// Vérifie les lots en attente (à l'ouverture, au retour sur l'application) ; ceux qui ont fini sont annoncés sur
  /// la fiche de leur module (CA-2).
  Future<void> verifierLots() async {
    final suivi = _suiviLots;
    if (suivi == null) return;
    for (final MapEntry(key: moduleId, value: issue) in (await suivi.verifier()).entries) {
      if (issue is GenerationEchoueeEtat) _causes[moduleId] = derniereCause = CauseEchec.reponse;
      _suivi(moduleId).value = issue;
    }
  }

  /// « Annuler » : arrête le lot chez le fournisseur ; le module reste en préparation (CA-4). Sans connexion, la
  /// demande d'arrêt n'arrive pas : le lot pourra encore être facturé, mais ses cartes ne seront pas rangées.
  Future<void> annulerDiffere(int moduleId) async {
    final lot = await _depot.lotDuModule(moduleId);
    if (lot == null) return;
    final cle = await _depotCle.pourAppeler();
    if (cle != null && cle.fournisseur.code == lot.fournisseur) {
      try {
        await _lots?.annuler(cle: cle.cle, fournisseur: cle.fournisseur, lotId: lot.lotId);
      } on ErreurServiceIa catch (e) {
        debugPrint('US-84 annulation du lot ${lot.lotId} : $e');
      }
    }
    for (final demande in await _depot.lotsEnAttente(moduleId: moduleId)) {
      if (demande.lotId == lot.lotId) await _depot.abandonner(demande.generationId, IssueGeneration.interrompue);
    }
    if ((await _depot.lotsEnAttente()).isEmpty) await _fond?.arreter();
    _suivi(moduleId).value = const GenerationArreteeEtat();
  }

  /// « En différé » pour les mots et les sujets de grammaire (US-87) : toutes les demandes de la génération directe
  /// partent dans un seul lot, une génération par demande, que [verifierLots] range.
  Future<void> lancerMotsEnDiffere(int moduleId) async {
    final lots = _lots!;
    if (enCours(moduleId) || _suivis[moduleId]?.value is GenerationEnAttente) return;
    final suivi = _suivi(moduleId);
    _causes.remove(moduleId);
    suivi.value = const GenerationEnCours(EtapeGeneration.preparation);
    final cle = await _depotCle.pourAppeler();
    if (cle == null) {
      suivi.value = const GenerationEchoueeEtat(
        'Aucune clé d’accès au service d’IA n’est enregistrée. Ajoutez-la dans les Paramètres.',
        versParametres: true,
      );
      return;
    }
    final generations = <int>[];
    try {
      final d = await DemandesMots.lire(_base, moduleId, cle.fournisseur);
      Future<int> commencer(String sujet) async {
        final id = await _depot.commencer(moduleId: moduleId, serviceIa: cle.fournisseur.code, sujet: sujet);
        generations.add(id);
        return id;
      }

      final demandes = [
        for (final paquet in d.paquets)
          DemandeLot(
            id: idDemande(await commencer('mot')),
            consigne: d.consigneMots,
            message: d.messagePaquet(paquet),
            schema: schemaCartesMots,
          ),
        for (final sujet in d.sujets)
          DemandeLot(
            id: idDemande(await commencer('sujet'), sujet: sujet.id),
            consigne: d.consigneSujet,
            message: d.messageDuSujet(sujet),
            schema: schemaCartesSujet,
            effort: effortSujet,
          ),
      ];
      if (demandes.isEmpty) {
        suivi.value = null;
        return;
      }
      final lotId = await lots.envoyer(
        cle: cle.cle,
        fournisseur: cle.fournisseur,
        modele: d.modele,
        demandes: demandes,
      );
      await _depot.attacherLot(generations, lotId);
      await _fond?.suivre();
      suivi.value = GenerationEnAttente(DateTime.now());
    } catch (e, pile) {
      // Rien n'est parti : aucune génération ne reste en cours.
      for (final id in generations) {
        await _depot.abandonner(id, IssueGeneration.echouee);
      }
      if (e is ErreurServiceIa) {
        _causes[moduleId] = derniereCause = CauseEchec.de(e);
        suivi.value = GenerationEchoueeEtat(
          e.message,
          versParametres: e is CleRefuseeParLeService || e is ModeleRefuse,
        );
      } else {
        debugPrint('US-87 envoi en lot : erreur inattendue : $e\n$pile');
        _causes[moduleId] = derniereCause = CauseEchec.reponse;
        suivi.value = const GenerationEchoueeEtat('La génération a échoué. Relancez-la.');
      }
    }
  }

  /// Lance la génération des cartes des mots en attente d'un module d'un cours de langue (US-51), par lots de
  /// [motsParDemande] mots, les plus anciens d'abord ; se termine quand elle est finie, quelle qu'en soit l'issue.
  /// Les lots déjà reçus sont gardés si un lot suivant échoue ; les mots sans carte restent en attente (CA-5).
  /// Rien tant qu'un lot du module attend sa réponse : ses mots y sont déjà (US-87 CA-5).
  Future<void> lancerMots(int moduleId) async {
    if (_suivis[moduleId]?.value is GenerationEnAttente) return;
    await _auTravail(moduleId, () => _lancerMots(moduleId));
  }

  Future<void> _lancerMots(int moduleId) async {
    final suivi = _suivi(moduleId);
    _causes.remove(moduleId);
    _chronos[moduleId] = Stopwatch()..start();
    suivi.value = const GenerationEnCours(EtapeGeneration.preparation);

    final cle = await _depotCle.pourAppeler();
    if (cle == null) {
      suivi.value = const GenerationEchoueeEtat(
        'Aucune clé d’accès au service d’IA n’est enregistrée. Ajoutez-la dans les Paramètres.',
        versParametres: true,
      );
      return;
    }
    final annulation = _annulations[moduleId] = Annulation();
    int? generationId;
    try {
      final d = await DemandesMots.lire(_base, moduleId, cle.fournisseur);
      final cours = d.cours, enAttente = d.mots, sujets = d.sujets;
      var cartes = 0, ecartees = 0, servis = 0, redigeesAvant = 0;
      for (final lot in d.paquets) {
        generationId = await _depot.commencer(
          moduleId: moduleId,
          serviceIa: cle.fournisseur == Fournisseur.claude ? 'claude' : 'mistral',
          sujet: 'mot',
        );
        suivi.value = GenerationEnCours(EtapeGeneration.redaction, cartesRedigees: redigeesAvant);
        var redigees = 0;
        final reponse = await _service.generer(
          cle: cle.cle,
          fournisseur: cle.fournisseur,
          consigne: d.consigneMots,
          message: d.messagePaquet(lot),
          schema: schemaCartesMots,
          modele: d.modele,
          annulation: annulation,
          progression: (recu) {
            final n = compterCartesRedigees(recu);
            if (n != redigees && !annulation.annulee) {
              redigees = n;
              suivi.value = GenerationEnCours(EtapeGeneration.redaction, cartesRedigees: redigeesAvant + n);
              _travail?.avancer(cartes + n, total: d.prevues);
            }
          },
        );
        if (annulation.annulee) throw const GenerationArretee();
        suivi.value = GenerationEnCours(EtapeGeneration.controles, cartesRedigees: redigeesAvant + redigees);
        final lues = lireCartesMots(reponse.texte, mots: lot, types: cours.typesCarte, typesDe: d.typesDe);
        await _depot.terminer(
          generationId,
          cartes: lues.cartes,
          serviceIa: reponse.modele,
          jetonsEntree: reponse.jetonsEntree,
          jetonsSortie: reponse.jetonsSortie,
        );
        generationId = null;
        redigeesAvant += redigees;
        cartes += lues.cartes.length;
        ecartees += lues.ecartees;
        servis += lues.motsServis.length;
      }
      // Un appel court par sujet de grammaire (US-56 CA-2) ; un sujet trop vague ne donne aucune carte (CA-7).
      final aPreciser = <String>[];
      for (final sujet in sujets) {
        generationId = await _depot.commencer(
          moduleId: moduleId,
          serviceIa: cle.fournisseur == Fournisseur.claude ? 'claude' : 'mistral',
          sujet: 'sujet',
        );
        suivi.value = GenerationEnCours(EtapeGeneration.redaction, sujet: sujet.mot);
        var redigees = 0;
        final reponse = await _service.generer(
          cle: cle.cle,
          fournisseur: cle.fournisseur,
          consigne: d.consigneSujet,
          message: d.messageDuSujet(sujet),
          schema: schemaCartesSujet,
          modele: d.modele,
          effort: effortSujet,
          annulation: annulation,
          progression: (recu) {
            final n = compterCartesSujet(recu);
            if (n != redigees && !annulation.annulee) {
              redigees = n;
              suivi.value = GenerationEnCours(EtapeGeneration.redaction, cartesRedigees: n, sujet: sujet.mot);
              _travail?.avancer(cartes + n, total: d.prevues);
            }
          },
        );
        if (annulation.annulee) throw const GenerationArretee();
        final lues = d.lireSujet(reponse.texte, sujet);
        if (lues.precision case final precision?) {
          await _depot.abandonner(generationId, IssueGeneration.echouee);
          generationId = null;
          aPreciser.add('« ${sujet.mot} » : $precision');
          continue;
        }
        await _depot.terminer(
          generationId,
          cartes: lues.cartes,
          serviceIa: reponse.modele,
          jetonsEntree: reponse.jetonsEntree,
          jetonsSortie: reponse.jetonsSortie,
        );
        generationId = null;
        cartes += lues.cartes.length;
        ecartees += lues.ecartees;
      }
      final terminee = GenerationTerminee(
        cartes: cartes,
        ecartees: ecartees,
        motsEnAttente: enAttente.length - servis,
        duree: ecoule(moduleId),
      );
      suivi.value = issueDesMots(terminee, aPreciser);
    } on GenerationArretee {
      if (generationId != null) await _depot.abandonner(generationId, IssueGeneration.interrompue);
      suivi.value = const GenerationArreteeEtat();
    } on ErreurServiceIa catch (e) {
      _causes[moduleId] = derniereCause = CauseEchec.de(e);
      if (generationId != null) await _depot.abandonner(generationId, IssueGeneration.echouee);
      suivi.value = GenerationEchoueeEtat(
        _messageDe(e),
        versParametres: e is CleRefuseeParLeService || e is ModeleRefuse,
      );
    } on GenerationEchouee catch (e) {
      _causes[moduleId] = derniereCause = CauseEchec.reponse;
      if (generationId != null) await _depot.abandonner(generationId, IssueGeneration.echouee);
      suivi.value = GenerationEchoueeEtat(e.message);
    } catch (e, pile) {
      debugPrint('US-51 génération des mots : erreur inattendue : $e\n$pile');
      _causes[moduleId] = derniereCause = CauseEchec.reponse;
      if (generationId != null) await _depot.abandonner(generationId, IssueGeneration.echouee);
      suivi.value = const GenerationEchoueeEtat('La génération a échoué. Relancez-la.');
    } finally {
      _annulations.remove(moduleId);
    }
  }
}

/// Essai du 10/12 avec Sonnet : l'effort bas suffisait aux phrases d'un sujet de grammaire. Essais du 13/12 (US-66) :
/// il ne choisit pas sûrement entre les phrases seules et les QCM et traductions ; l'effort moyen, si (environ
/// 0,025 $ au lieu de 0,015 $ par sujet de mots opposés).
const effortSujet = 'medium';

/// L'issue d'une génération de mots : le bandeau de fin, ou les sujets trop vagues à préciser (US-56 CA-7).
EtatGeneration issueDesMots(GenerationTerminee terminee, List<String> aPreciser) => aPreciser.isEmpty
    ? terminee
    : GenerationEchoueeEtat(
        [
          if (terminee.cartes > 0) '${terminee.annonce}.',
          ...aPreciser,
          'Retirez ce sujet, puis ajoutez-en un plus précis.',
        ].join('\n'),
      );

/// Ce qu'envoie la génération des mots et des sujets d'un module, directe (US-51, US-56) ou en différé (US-87), et ce
/// qu'il faut pour lire les réponses : les mêmes demandes dans les deux cas.
class DemandesMots {
  DemandesMots._({
    required this.cours,
    required this.mots,
    required this.sujets,
    required this.consigneMots,
    required this.consigneSujet,
    required this.modele,
    required this._dejaAppris,
  });

  /// Avec les types de cartes du module (US-62).
  final Cours cours;

  /// Les mots en attente, les plus anciens d'abord.
  final List<Mot> mots;

  /// Les sujets de grammaire en attente, les plus anciens d'abord.
  final List<Mot> sujets;
  final String consigneMots;
  final String consigneSujet;
  final String modele;
  final List<String> _dejaAppris;

  static Future<DemandesMots> lire(Database base, int moduleId, Fournisseur fournisseur) async {
    final cours = await coursPourModule(base, moduleId);
    final depot = DepotGenerations(base);
    final tous = (await DepotMots(base).lister(moduleId)).reversed;
    return DemandesMots._(
      cours: cours,
      mots: [
        for (final m in tous)
          if (m.enAttente && !m.sujet) m,
      ],
      sujets: [
        for (final m in tous)
          if (m.enAttente && m.sujet) m,
      ],
      consigneMots: consigneSysteme((await depot.consigneEnVigueur(sujet: 'mot')).contenu, await depot.motifs()),
      consigneSujet: (await depot.consigneEnVigueur(sujet: 'sujet')).contenu,
      modele: cours.modele == null
          ? await DepotParametres(base).modele(fournisseur)
          : modelesProposes[fournisseur]![cours.modele!.index].id,
      dejaAppris: await DepotMots(base).motsAppris(cours.id),
    );
  }

  /// Les mots par paquets de [motsParDemande], une demande chacun.
  List<List<Mot>> get paquets => [
    for (var debut = 0; debut < mots.length; debut += motsParDemande) mots.skip(debut).take(motsParDemande).toList(),
  ];

  /// Les cartes attendues, pour l'avancement (US-67).
  int get prevues => [...mots, ...sujets].fold(0, (total, m) => total + m.prevues(cours.cartesParMot));

  /// Les types demandés : sans les exercices, que l'application fabrique (US-53) ; ceux du mot s'ils alternent (US-64).
  List<String> typesDe(int? motId) => [
    for (final c in motId == null ? cours.typesCarte : cours.typesPour(motId))
      if (codesCarteMot.contains(c)) c,
  ];

  /// Les exercices voulus d'un sujet : ceux du module, ou du cours (US-89 CA-1).
  ({bool qcm, bool traductions}) get exercices => exercicesDuSujet(cours.typesCarte);

  String messagePaquet(List<Mot> paquet) => messageMots(
    langueApprise: cours.langueApprise ?? 'en',
    langueApprenant: cours.langueApprenant,
    niveau: cours.niveau,
    mots: paquet,
    dejaAppris: _dejaAppris,
    types: typesDe(null),
    typesDe: cours.alternerTypes ? typesDe : null,
  );

  String messageDuSujet(Mot sujet) => messageSujet(
    langueApprise: cours.langueApprise ?? 'en',
    langueApprenant: cours.langueApprenant,
    niveau: cours.niveau,
    sujet: sujet.mot,
    qcm: exercices.qcm,
    traductions: exercices.traductions,
  );

  CartesDuSujet lireSujet(String texte, Mot sujet) =>
      lireCartesSujet(texte, sujet: sujet, qcm: exercices.qcm, traductions: exercices.traductions);
}
