// US-84 : générer les cartes d'un module en différé, à moitié prix. La demande part en lot chez le fournisseur ; Strata
// vérifie où il en est à l'ouverture, au retour sur l'application et par la tâche de fond d'Android, même fermée,
// puis range les cartes comme une génération normale et l'annonce par une notification.
//
// La réception vit ici, sans écran, pour servir à l'application ([Generateur.verifierLots]) comme à la tâche de fond
// (tache_de_fond.dart), qui tourne sans elle. Les deux peuvent recevoir le même lot : la base ne range ses cartes
// qu'une fois (DepotGenerations.terminer).
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../donnees/cle_acces.dart';
import '../donnees/depot_cours.dart';
import '../donnees/depot_couts.dart';
import '../donnees/depot_generations.dart';
import '../donnees/depot_mots.dart';
import '../donnees/depot_parametres.dart';
import '../donnees/modeles_ia.dart';
import '../donnees/service_ia.dart';
import '../donnees/service_lot.dart';
import 'generateur.dart';
import 'generation.dart';
import 'generation_langue.dart';
import 'generation_mots.dart';

/// Ce que la génération d'un module envoie au service, directe ou en différé (US-05, US-84), et ce qu'il faut pour
/// lire la réponse. Un module de documents d'un cours de langue a sa consigne, sa forme de réponse et ses types de
/// cartes (US-97 CA-3).
class DemandeModule {
  const DemandeModule._({
    required this.sujet,
    required this.consigne,
    required this.message,
    required this.schema,
    required this.modele,
    this.effort,
    required this.lireReponse,
  });

  /// La consigne qui sert : « module », ou « langue » (US-97).
  final String sujet;
  final String consigne;
  final String message;
  final Map<String, Object> schema;
  final String modele;

  /// L'effort de Claude ; null : le réglage commun.
  final String? effort;

  /// Les cartes gardées d'une réponse ; lève [GenerationEchouee].
  final CartesLues Function(String texte) lireReponse;

  /// Lit la base : sections, consigne en vigueur et motifs, plafond du module, leçons, modèle du cours ou des
  /// Paramètres pour ce [fournisseur].
  static Future<DemandeModule> lire(Database base, int moduleId, Fournisseur fournisseur) async {
    final depot = DepotGenerations(base);
    final ligneModule = (await base.query('module', where: 'module_id = ?', whereArgs: [moduleId])).single;
    final sections = await depot.sections(moduleId);
    final plafond = await plafondDuModule(base, moduleId);
    final cours = await DepotCours(base).lire(ligneModule['cours_id']! as int);
    // Le modèle du cours, dans la gamme de la clé, passe avant celui des Paramètres (US-49 CA-4).
    final gamme = cours.modele;
    final modele = gamme == null
        ? await DepotParametres(base).modele(fournisseur)
        : modelesProposes[fournisseur]![gamme.index].id;
    if (cours.deLangue) {
      final types = await typesDuModuleDeDocuments(base, moduleId);
      final dejaLa = await depot.questionsDuCours(moduleId, avecReponse: true);
      // Ni motifs ni leçons : la demande reste celle des essais, et les cartes des mots n'apprendraient rien à celles
      // d'un cours écrit.
      return DemandeModule._(
        sujet: 'langue',
        consigne: (await depot.consigneEnVigueur(sujet: 'langue')).contenu,
        message: messageLangue(
          langueApprise: cours.langueApprise!,
          langueApprenant: cours.langueApprenant,
          niveau: cours.niveau,
          types: types,
          plafond: plafond,
          sections: sections,
        ),
        schema: schemaCartesLangue,
        modele: modele,
        effort: effortLangue,
        lireReponse: (texte) =>
            lireCartesLangue(texte, sections: sections, types: types, plafond: plafond, dejaLa: dejaLa),
      );
    }
    final questions = await depot.questionsDuCours(moduleId);
    return DemandeModule._(
      sujet: 'module',
      consigne: consigneSysteme((await depot.consigneEnVigueur()).contenu, await depot.motifs()),
      message: messageModule(
        nomModule: ligneModule['nom']! as String,
        sections: sections,
        plafond: plafond,
        lecons: texteLecons(await depot.lecons(moduleId)),
      ),
      schema: schemaCartes,
      modele: modele,
      lireReponse: (texte) => lireCartes(texte, sections: sections, plafond: plafond, questionsDuCours: questions),
    );
  }
}

/// Ce que fait Android pour les lots : la tâche de fond qui les suit, la notification des cartes prêtes.
abstract interface class TacheDeFond {
  /// Suit les lots en attente, environ tous les quarts d'heure, même Strata fermée (CA-2).
  Future<void> suivre();

  /// Plus aucun lot à suivre.
  Future<void> arreter();

  /// « Cartes de « module » prêtes à vérifier » (CA-3).
  Future<void> annoncer(String nomModule);
}

/// Délai de la vérification rapprochée numéro [essai] après l'envoi (1, 2, 3…) ; null : plus de vérification
/// rapprochée. Les lots essayés le 14/12/2026 ont fini en 1,4 à 2,4 min, et la tâche périodique d'Android ne tourne
/// qu'au plus tous les quarts d'heure : sans elles, les cartes attendraient jusqu'à 15 min pour rien.
Duration? delaiRapproche(int essai) => switch (essai) {
  1 => const Duration(minutes: 3),
  2 => const Duration(minutes: 5),
  3 => const Duration(minutes: 10),
  _ => null,
};

/// L'identifiant d'une demande dans son lot : « g » et sa génération, et le sujet de grammaire qu'elle demande
/// (« g12-s45 », US-87), seul moyen de le retrouver à la réception.
String idDemande(int generationId, {int? sujet}) => 'g$generationId${sujet == null ? '' : '-s$sujet'}';

/// La génération et le sujet d'un identifiant de demande ; null s'il n'est pas de cette forme.
({int generation, int? sujet})? lireIdDemande(String id) {
  final m = RegExp(r'^g(\d+)(?:-s(\d+))?$').firstMatch(id);
  if (m == null) return null;
  return (generation: int.parse(m[1]!), sujet: m[2] == null ? null : int.parse(m[2]!));
}

/// Message d'un lot qui n'aboutit pas : le module reste en préparation (CA-2).
const messageLotEchoue =
    'La génération en différé n’a pas abouti. Relancez-la « Maintenant » : les cartes arrivent en une à deux minutes.';

/// Vérifie les lots en attente et range ceux qui sont prêts.
class SuiviLots {
  SuiviLots({required Database base, required this._service, required this._depotCle, this.fond})
    : _base = base,
      _depot = DepotGenerations(base);

  final Database _base;
  final ServiceLot _service;
  final DepotCle _depotCle;
  final DepotGenerations _depot;
  final TacheDeFond? fond;

  /// Vrai si la dernière vérification n'a pas pu joindre le fournisseur pour un lot : la tâche de fond demande alors
  /// à Android de réessayer peu après. Essai du 14/12/2026 : Android avait coupé internet à la tâche, lancée hors de
  /// sa fenêtre après la fermeture de Strata ; sans nouvel essai, le lot attendait le quart d'heure suivant.
  var injoignable = false;

  /// Vérifie chaque lot en attente ; rend l'issue de ceux qui ont fini, par module. Un lot injoignable (pas de
  /// connexion, service occupé) reste en attente pour la vérification suivante.
  Future<Map<int, EtatGeneration>> verifier() async {
    final issues = <int, EtatGeneration>{};
    injoignable = false;
    final enAttente = await _depot.lotsEnAttente();
    if (enAttente.isEmpty) return issues;
    final cle = await _depotCle.pourAppeler();
    // Un lot de mots porte une génération par demande (US-87).
    final parLot = <String, List<LotEnAttente>>{};
    for (final d in enAttente) {
      (parLot[d.lotId] ??= []).add(d);
    }
    for (final demandes in parLot.values) {
      final lot = demandes.first;
      // La clé a changé de fournisseur depuis l'envoi : ce lot ne peut plus être lu.
      if (cle == null || cle.fournisseur.code != lot.fournisseur) {
        await _abandonner(demandes);
        issues[lot.moduleId] = const GenerationEchoueeEtat(messageLotEchoue);
        continue;
      }
      try {
        switch (await _service.etat(cle: cle.cle, fournisseur: cle.fournisseur, lotId: lot.lotId)) {
          case LotEnCours():
            break;
          case LotEchoue(:final detail):
            debugPrint('US-84 lot ${lot.lotId} : $detail');
            await _abandonner(demandes);
            issues[lot.moduleId] = const GenerationEchoueeEtat(messageLotEchoue);
          case final LotRecu recu:
            for (final MapEntry(:key, :value) in recu.echecs.entries) {
              debugPrint('US-87 lot ${lot.lotId}, demande $key : $value');
            }
            issues[lot.moduleId] = lot.sujet == 'module' || lot.sujet == 'langue'
                ? await _ranger(lot, _reponse(recu, lot)?.value, cle.fournisseur)
                : await _rangerMots(demandes, recu);
        }
      } on ErreurServiceIa catch (e) {
        injoignable = true;
        debugPrint('US-84 lot ${lot.lotId} : pas vérifié ($e), essai suivant plus tard');
      }
    }
    if ((await _depot.lotsEnAttente()).isEmpty) await fond?.arreter();
    return issues;
  }

  Future<void> _abandonner(List<LotEnAttente> demandes) async {
    for (final d in demandes) {
      await _depot.abandonner(d.generationId, IssueGeneration.echouee);
    }
  }

  /// La réponse de la demande de [d], sous son identifiant ; un lot envoyé avant US-87 n'a qu'une demande, « module ».
  MapEntry<String, ReponseIa>? _reponse(LotRecu recu, LotEnAttente d) {
    for (final e in recu.reponses.entries) {
      if (lireIdDemande(e.key)?.generation == d.generationId || e.key == 'module') return e;
    }
    return null;
  }

  /// Range les cartes de chaque paquet de mots et de chaque sujet, comme la génération directe (US-87 CA-3) ; une
  /// demande sans réponse laisse ses mots en attente de la génération suivante (CA-4).
  Future<EtatGeneration> _rangerMots(List<LotEnAttente> demandes, LotRecu recu) async {
    final moduleId = demandes.first.moduleId;
    final d = await DemandesMots.lire(_base, moduleId, Fournisseur.claude);
    final tous = await DepotMots(_base).lister(moduleId);
    // Seulement ceux qui attendent encore leurs cartes : un mot servi depuis n'en reçoit pas de nouvelles.
    final mots = [
      for (final m in tous)
        if (!m.sujet && m.enAttente) m,
    ];
    var cartes = 0, ecartees = 0, nouvelles = false;
    final aPreciser = <String>[];
    for (final demande in demandes) {
      final entree = _reponse(recu, demande);
      if (entree == null) {
        await _depot.abandonner(demande.generationId, IssueGeneration.echouee);
        continue;
      }
      final reponse = entree.value;
      try {
        final List<CarteGeneree> lues;
        if (demande.sujet == 'sujet') {
          final id = lireIdDemande(entree.key)?.sujet;
          final sujet = tous.where((m) => m.id == id).firstOrNull;
          if (sujet == null) {
            // Retiré pendant l'attente.
            await _depot.abandonner(demande.generationId, IssueGeneration.echouee);
            continue;
          }
          final l = d.lireSujet(reponse.texte, sujet);
          if (l.precision case final precision?) {
            await _depot.abandonner(demande.generationId, IssueGeneration.echouee);
            aPreciser.add('« ${sujet.mot} » : $precision');
            await _noter(reponse);
            continue;
          }
          lues = l.cartes;
          ecartees += l.ecartees;
        } else {
          final l = lireCartesMots(reponse.texte, mots: mots, types: d.cours.typesCarte, typesDe: d.typesDe);
          lues = l.cartes;
          ecartees += l.ecartees;
        }
        cartes += lues.length;
        final rangees = await _depot.terminer(
          demande.generationId,
          cartes: lues,
          serviceIa: reponse.modele,
          jetonsEntree: reponse.jetonsEntree,
          jetonsSortie: reponse.jetonsSortie,
        );
        // Rangé par l'autre côté (application ou tâche de fond) : coût et notification sont déjà faits.
        if (!rangees) continue;
        nouvelles = true;
        await _noter(reponse);
      } on GenerationEchouee catch (e) {
        debugPrint('US-87 demande ${entree.key} : ${e.message}');
        await _depot.abandonner(demande.generationId, IssueGeneration.echouee);
      }
    }
    if (cartes == 0 && aPreciser.isEmpty) return const GenerationEchoueeEtat(messageLotEchoue);
    if (nouvelles) await fond?.annoncer(demandes.first.nomModule);
    final restants = (await DepotMots(_base).lister(moduleId)).where((m) => m.enAttente && !m.sujet).length;
    return issueDesMots(GenerationTerminee(cartes: cartes, ecartees: ecartees, motsEnAttente: restants), aPreciser);
  }

  /// Le coût d'une réponse, à moitié prix (US-84 CA-5) ; il n'est qu'une indication.
  Future<void> _noter(ReponseIa reponse) async {
    try {
      await DepotCouts(_base).noter(reponse, parLot: true);
    } on DatabaseException {
      // Le coût n'est qu'une indication.
    }
  }

  Future<EtatGeneration> _ranger(LotEnAttente lot, ReponseIa? reponse, Fournisseur fournisseur) async {
    if (reponse == null) {
      await _depot.abandonner(lot.generationId, IssueGeneration.echouee);
      return const GenerationEchoueeEtat(messageLotEchoue);
    }
    final demande = await DemandeModule.lire(_base, lot.moduleId, fournisseur);
    final CartesLues lues;
    try {
      lues = demande.lireReponse(reponse.texte);
    } on GenerationEchouee catch (e) {
      await _depot.abandonner(lot.generationId, IssueGeneration.echouee);
      return GenerationEchoueeEtat(e.message);
    }
    final rangees = await _depot.terminer(
      lot.generationId,
      cartes: lues.cartes,
      serviceIa: reponse.modele,
      doublons: lues.doublons,
      jetonsEntree: reponse.jetonsEntree,
      jetonsSortie: reponse.jetonsSortie,
    );
    final terminee = GenerationTerminee(cartes: lues.cartes.length, ecartees: lues.ecartees, doublons: lues.doublons);
    // Rangé par l'autre côté (application ou tâche de fond) : coût et notification sont déjà faits.
    if (!rangees) return terminee;
    await _noter(reponse);
    await fond?.annoncer(lot.nomModule);
    return terminee;
  }
}
