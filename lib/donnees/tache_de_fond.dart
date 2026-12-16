// US-84 : la tâche de fond d'Android qui suit les lots de la génération en différé, par WorkManager (outil d'Android
// qui lance une tâche même quand l'application est fermée). Elle tourne environ tous les quarts d'heure, avec une
// connexion, tant qu'un lot attend ; Android peut la retarder pour économiser la batterie. Elle n'appelle que l'état
// du lot, gratuit : aucun coût d'IA de plus.
import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import '../regles/generation_differee.dart';
import 'base_strata.dart';
import 'cle_acces.dart';
import 'depot_generations.dart';
import 'notifieur_android.dart';
import 'service_lot.dart';

/// Le nom de la tâche périodique, unique : une seule suit tous les lots.
const _nomTache = 'lots-en-differe';

/// La vérification rapprochée (une seule à la fois), qui se reprogramme : 3 min après l'envoi, puis 5 et 10 min plus tard.
const _nomBientot = 'lots-bientot';

Future<void> _programmerBientot(int essai) async {
  final delai = delaiRapproche(essai);
  if (delai == null) return;
  await Workmanager().registerOneOffTask(
    _nomBientot,
    _nomBientot,
    initialDelay: delai,
    inputData: {'essai': essai},
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingWorkPolicy.replace,
  );
}

class TacheDeFondAndroid implements TacheDeFond {
  const TacheDeFondAndroid();

  /// À l'ouverture de l'application : dit à WorkManager quel code lancer.
  static Future<void> preparer() async {
    try {
      await Workmanager().initialize(suivreLesLots);
    } catch (e) {
      debugPrint('US-84 tâche de fond non préparée : $e');
    }
  }

  /// La tâche de chaque quart d'heure (le minimum d'Android pour une tâche périodique), et une vérification
  /// rapprochée 3 min après l'envoi.
  @override
  Future<void> suivre() async {
    // La notification des cartes prêtes (CA-3) demande l'autorisation d'Android, que Strata ne demandait qu'au réglage
    // du rappel du matin : sans elle, Android la bloque sans rien dire (essai du 14/12/2026). Demandée ici, à l'envoi,
    // l'application à l'écran.
    const notifieur = NotifieurAndroid();
    try {
      if (!await notifieur.autorise()) await notifieur.demanderAutorisation();
    } catch (e) {
      debugPrint('US-84 autorisation des notifications : $e');
    }
    await Workmanager().registerPeriodicTask(
      _nomTache,
      _nomTache,
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
    await _programmerBientot(1);
  }

  @override
  Future<void> arreter() async {
    await Workmanager().cancelByUniqueName(_nomTache);
    await Workmanager().cancelByUniqueName(_nomBientot);
  }

  @override
  Future<void> annoncer(String nomModule) => annoncerCartesPretes(nomModule);
}

/// Le code de la tâche de fond, lancé par Android dans un processus sans écran.
@pragma('vm:entry-point')
void suivreLesLots() {
  Workmanager().executeTask((nom, donnees) async {
    final base = await ouvrirBase(connexionAPart: true);
    try {
      final suivi = SuiviLots(
        base: base,
        service: ServiceLotHttp(),
        depotCle: DepotCle(coffre: const CoffreAndroid(), base: base, verificateur: VerificateurHttp()),
        fond: const TacheDeFondAndroid(),
      );
      await suivi.verifier();
      // Fournisseur injoignable : faux demande à WorkManager un nouvel essai, 30 s puis de plus en plus espacé.
      if (suivi.injoignable) return false;
      // Un lot attend encore : la vérification rapprochée suivante, plus espacée.
      if (nom == _nomBientot && (await DepotGenerations(base).lotsEnAttente()).isNotEmpty) {
        await _programmerBientot(((donnees?['essai'] as int?) ?? 1) + 1);
      }
      return true;
    } catch (e, pile) {
      debugPrint('US-84 tâche de fond : $e\n$pile');
      return false;
    } finally {
      await base.close();
    }
  });
}
