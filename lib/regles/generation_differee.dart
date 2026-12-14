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
import '../donnees/depot_parametres.dart';
import '../donnees/modeles_ia.dart';
import '../donnees/service_ia.dart';
import '../donnees/service_lot.dart';
import 'generateur.dart';
import 'generation.dart';

/// Ce que la génération d'un module envoie au service, directe ou en différé (US-05, US-84), et ce qu'il faut pour
/// lire la réponse.
class DemandeModule {
  const DemandeModule({
    required this.consigne,
    required this.message,
    required this.modele,
    required this.sections,
    required this.plafond,
    required this.questionsDuCours,
  });

  final String consigne;
  final String message;
  final String modele;
  final List<SectionDuModule> sections;
  final int plafond;
  final List<String> questionsDuCours;

  /// Lit la base : sections, consigne en vigueur et motifs, plafond du cours, leçons, modèle du cours ou des
  /// Paramètres pour ce [fournisseur].
  static Future<DemandeModule> lire(Database base, int moduleId, Fournisseur fournisseur) async {
    final depot = DepotGenerations(base);
    final ligneModule = (await base.query('module', where: 'module_id = ?', whereArgs: [moduleId])).single;
    final sections = await depot.sections(moduleId);
    final plafond = await plafondDuModule(base, moduleId); // celui du cours (US-61 CA-6)
    // Le modèle du cours, dans la gamme de la clé, passe avant celui des Paramètres (US-49 CA-4).
    final gamme = (await DepotCours(base).lire(ligneModule['cours_id']! as int)).modele;
    return DemandeModule(
      consigne: consigneSysteme((await depot.consigneEnVigueur()).contenu, await depot.motifs()),
      message: messageModule(
        nomModule: ligneModule['nom']! as String,
        sections: sections,
        plafond: plafond,
        lecons: texteLecons(await depot.lecons(moduleId)),
      ),
      modele: gamme == null
          ? await DepotParametres(base).modele(fournisseur)
          : modelesProposes[fournisseur]![gamme.index].id,
      sections: sections,
      plafond: plafond,
      questionsDuCours: await depot.questionsDuCours(moduleId),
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
    for (final lot in enAttente) {
      // La clé a changé de fournisseur depuis l'envoi : ce lot ne peut plus être lu.
      if (cle == null || cle.fournisseur.code != lot.fournisseur) {
        await _depot.abandonner(lot.generationId, IssueGeneration.echouee);
        issues[lot.moduleId] = const GenerationEchoueeEtat(messageLotEchoue);
        continue;
      }
      try {
        switch (await _service.etat(cle: cle.cle, fournisseur: cle.fournisseur, lotId: lot.lotId)) {
          case LotEnCours():
            break;
          case LotEchoue(:final detail):
            debugPrint('US-84 lot ${lot.lotId} : $detail');
            await _depot.abandonner(lot.generationId, IssueGeneration.echouee);
            issues[lot.moduleId] = const GenerationEchoueeEtat(messageLotEchoue);
          case LotRecu(:final reponse):
            issues[lot.moduleId] = await _ranger(lot, reponse, cle.fournisseur);
        }
      } on ErreurServiceIa catch (e) {
        injoignable = true;
        debugPrint('US-84 lot ${lot.lotId} : pas vérifié ($e), essai suivant plus tard');
      }
    }
    if ((await _depot.lotsEnAttente()).isEmpty) await fond?.arreter();
    return issues;
  }

  Future<EtatGeneration> _ranger(LotEnAttente lot, ReponseIa reponse, Fournisseur fournisseur) async {
    final demande = await DemandeModule.lire(_base, lot.moduleId, fournisseur);
    final CartesLues lues;
    try {
      lues = lireCartes(
        reponse.texte,
        sections: demande.sections,
        plafond: demande.plafond,
        questionsDuCours: demande.questionsDuCours,
      );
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
    try {
      await DepotCouts(_base).noter(reponse, parLot: true); // à moitié prix (CA-5)
    } on DatabaseException {
      // Le coût n'est qu'une indication.
    }
    await fond?.annoncer(lot.nomModule);
    return terminee;
  }
}
