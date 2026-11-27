// Déroulement de la génération des cartes d'un module (US-05) : étapes, arrêt, erreurs.
//
// Le générateur vit aussi longtemps que l'application, pas qu'un écran : quitter la fiche du module ne coupe pas
// la génération (CA-11), et la fiche retrouve l'étape en cours en se rebranchant sur [Generateur.suivre].
// Si l'application est fermée, la génération restée « en cours » est nettoyée au lancement suivant (CA-7).
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../donnees/cle_acces.dart';
import '../donnees/depot_generations.dart';
import '../donnees/depot_parametres.dart';
import '../donnees/service_ia.dart';
import 'generation.dart';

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
  const GenerationEnCours(this.etape, {this.cartesRedigees = 0});
  final EtapeGeneration etape;

  /// Cartes déjà rédigées par le service (compteur de l'étape « Rédaction des cartes »).
  final int cartesRedigees;
}

class GenerationTerminee extends EtatGeneration {
  const GenerationTerminee({required this.cartes, required this.ecartees});
  final int cartes;
  final int ecartees;

  /// Bandeau de fin (CA-2) : « 28 cartes générées, 2 écartées ».
  String get annonce {
    final generees = cartes == 1 ? '1 carte générée' : '$cartes cartes générées';
    if (ecartees == 0) return generees;
    return '$generees, $ecartees ${ecartees == 1 ? 'écartée' : 'écartées'}';
  }
}

/// Cause d'une génération échouée, montrée sous le nom du module dans la liste (maquette de la ligne de module, cas 4).
enum CauseEchec {
  connexion('pas de connexion'),
  cle('clé d’accès refusée'),
  service('service indisponible'),
  reponse('réponse inutilisable');

  const CauseEchec(this.libelle);
  final String libelle;

  static CauseEchec de(Object erreur) => switch (erreur) {
    SansConnexion() => connexion,
    CleRefuseeParLeService() => cle,
    ServiceIndisponible() => service,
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

class Generateur {
  Generateur({required Database base, required this._service, required this._depotCle})
    : _base = base,
      _depot = DepotGenerations(base);

  final Database _base;
  final ServiceIa _service;
  final DepotCle _depotCle;
  final DepotGenerations _depot;
  final _suivis = <int, ValueNotifier<EtatGeneration?>>{};
  final _annulations = <int, Annulation>{};
  final _causes = <int, CauseEchec>{};

  /// Cause du dernier échec d'un module, gardée après la fermeture du message, tant que l'application tourne ;
  /// null après un redémarrage (la cause n'est pas enregistrée dans la base).
  CauseEchec? causeEchec(int moduleId) => _causes[moduleId];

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
  Future<void> lancer(int moduleId) async {
    if (enCours(moduleId)) return;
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
    final annulation = _annulations[moduleId] = Annulation();
    int? generationId;
    try {
      final nom = (await _base.query('module', where: 'module_id = ?', whereArgs: [moduleId])).single['nom']! as String;
      final sections = await _depot.sections(moduleId);
      final consigne = await _depot.consigneEnVigueur();
      final motifs = await _depot.motifs();
      final plafond = await DepotParametres(_base).plafondCartes();
      generationId = await _depot.commencer(
        moduleId: moduleId,
        serviceIa: cle.fournisseur == Fournisseur.claude ? 'claude' : 'mistral',
      );

      suivi.value = const GenerationEnCours(EtapeGeneration.redaction);
      var redigees = 0;
      final reponse = await _service.generer(
        cle: cle.cle,
        fournisseur: cle.fournisseur,
        consigne: consigneSysteme(consigne.contenu, motifs),
        message: messageModule(nomModule: nom, sections: sections, plafond: plafond),
        schema: schemaCartes,
        annulation: annulation,
        progression: (recu) {
          final n = compterCartesRedigees(recu);
          if (n != redigees && !annulation.annulee) {
            redigees = n;
            suivi.value = GenerationEnCours(EtapeGeneration.redaction, cartesRedigees: n);
          }
        },
      );
      if (annulation.annulee) throw const GenerationArretee();

      suivi.value = GenerationEnCours(EtapeGeneration.controles, cartesRedigees: redigees);
      final lues = lireCartes(reponse.texte, sections: sections, plafond: plafond);
      await _depot.terminer(generationId, cartes: lues.cartes, serviceIa: reponse.modele);
      suivi.value = GenerationTerminee(cartes: lues.cartes.length, ecartees: lues.ecartees);
    } on GenerationArretee {
      if (generationId != null) await _depot.abandonner(generationId, IssueGeneration.interrompue);
      suivi.value = const GenerationArreteeEtat();
    } on ErreurServiceIa catch (e) {
      _causes[moduleId] = CauseEchec.de(e);
      if (generationId != null) await _depot.abandonner(generationId, IssueGeneration.echouee);
      suivi.value = GenerationEchoueeEtat(e.message, versParametres: e is CleRefuseeParLeService);
    } on GenerationEchouee catch (e) {
      _causes[moduleId] = CauseEchec.reponse;
      if (generationId != null) await _depot.abandonner(generationId, IssueGeneration.echouee);
      suivi.value = GenerationEchoueeEtat(e.message);
    } catch (e, pile) {
      debugPrint('US-05 génération : erreur inattendue : $e\n$pile');
      _causes[moduleId] = CauseEchec.reponse;
      if (generationId != null) await _depot.abandonner(generationId, IssueGeneration.echouee);
      suivi.value = const GenerationEchoueeEtat('La génération a échoué. Relancez-la.');
    } finally {
      _annulations.remove(moduleId);
    }
  }
}
