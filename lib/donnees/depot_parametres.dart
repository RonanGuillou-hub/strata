// Les réglages de l'application (table parametres, une seule ligne) : le plafond de cartes par module (US-22) et
// le bandeau de l'onglet Révisions, réduit ou déplié (US-18).
import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../configuration.dart';
import 'cle_acces.dart';
import 'depot_modules.dart' show ajusterDeblocage;
import '../theme/theme_strata.dart' show ChoixTheme;
import 'echelle_mot.dart' show RythmeMots;
import 'modeles_ia.dart';
import 'schema.dart' show maintenant;

/// Refus : le plafond doit rester entre 5 et 100 (RG-44).
class PlafondHorsBornes implements Exception {
  const PlafondHorsBornes();
  @override
  String toString() => 'Choisissez un nombre de $plafondCartesMin à $plafondCartesMax.';
}

/// La voix choisie pour chaque langue (identifiant d'une voix installée, par code de langue), et sa vitesse (US-69).
class ReglageVoix {
  const ReglageVoix({this.parLangue = const {}, this.lente = false});
  final Map<String, String> parLangue;
  final bool lente;

  /// Le même, avec la voix [id] pour la [langue] ; null : celle du téléphone.
  ReglageVoix avecVoix(String langue, String? id) => ReglageVoix(
    parLangue: {...parLangue, langue: ?id}..removeWhere((l, _) => l == langue && id == null),
    lente: lente,
  );

  ReglageVoix avecVitesse({required bool lente}) => ReglageVoix(parLangue: parLangue, lente: lente);
}

/// Lu sur toute la ligne : une base d'avant la version 32 (mise à jour, tests) n'a pas encore les colonnes.
Future<ReglageVoix> reglageVoixDe(DatabaseExecutor base) async {
  final l = (await base.query('parametres')).single;
  final voix = l['voix'] as String?;
  return ReglageVoix(
    parLangue: voix == null ? const {} : (jsonDecode(voix) as Map<String, Object?>).cast(),
    lente: l['vitesse_voix'] == 'lente',
  );
}

class DepotParametres {
  DepotParametres(this._base);

  final Database _base;

  /// Plafond de cartes par module (RG-12, 30 au départ).
  Future<int> plafondCartes() async =>
      (await _base.query('parametres', columns: ['plafond_cartes'])).single['plafond_cartes']! as int;

  /// Règle le plafond ; seules les valeurs de 5 à 100 sont acceptées (RG-44). Les modules déjà générés gardent
  /// leurs cartes (RG-45) : le plafond ne sert qu'aux générations suivantes (US-05).
  Future<void> reglerPlafond(int valeur) async {
    if (valeur < plafondCartesMin || valeur > plafondCartesMax) throw const PlafondHorsBornes();
    await _base.rawUpdate(
      'UPDATE parametres SET plafond_cartes = ?, date_modification = $maintenant WHERE parametres_id = 1',
      [valeur],
    );
  }

  /// Le bandeau de l'onglet Révisions est-il réduit, au choix de l'apprenant (US-18 CA-6) ?
  Future<bool> bandeauReduit() async =>
      (await _base.query('parametres', columns: ['bandeau_reduit'])).single['bandeau_reduit'] == 1;

  /// Garde le choix de l'apprenant pour les ouvertures suivantes (US-18 CA-6).
  Future<void> reglerBandeau({required bool reduit}) => _base.rawUpdate(
    'UPDATE parametres SET bandeau_reduit = ?, date_modification = $maintenant WHERE parametres_id = 1',
    [reduit ? 1 : 0],
  );

  /// Le dernier choix entre « Maintenant » et « En différé » pour générer les cartes d'un module (US-84 CA-1).
  Future<bool> generationDifferee() async =>
      (await _base.query('parametres', columns: ['generation_differee'])).single['generation_differee'] == 1;

  /// Garde le choix pour la génération suivante (US-84 CA-1).
  Future<void> reglerGenerationDifferee({required bool differee}) => _base.rawUpdate(
    'UPDATE parametres SET generation_differee = ?, date_modification = $maintenant WHERE parametres_id = 1',
    [differee ? 1 : 0],
  );

  /// Le modèle de la génération pour ce fournisseur : celui choisi, sinon celui de la construction (US-39 CA-4, CA-5).
  Future<String> modele(Fournisseur fournisseur) async {
    final colonne = 'modele_${fournisseur.code}';
    final choisi = (await _base.query('parametres', columns: [colonne])).single[colonne] as String?;
    return choisi ?? modeleParDefaut(fournisseur);
  }

  /// Le thème de l'application (US-91 CA-1), « Comme le téléphone » au départ.
  Future<ChoixTheme> theme() async {
    final code = (await _base.query('parametres', columns: ['theme'])).single['theme'];
    return ChoixTheme.values.firstWhere((t) => t.name == code, orElse: () => ChoixTheme.telephone);
  }

  /// Enregistre le thème choisi.
  Future<void> reglerTheme(ChoixTheme theme) => _base.rawUpdate(
    'UPDATE parametres SET theme = ?, date_modification = $maintenant WHERE parametres_id = 1',
    [theme.name],
  );

  /// Le rythme des mots des cours de langue qui n'en ont pas choisi (US-59 CA-2), « Normal » au départ.
  Future<RythmeMots> rythmeMots() async =>
      RythmeMots.deCode((await _base.query('parametres')).single['rythme_mots']) ?? RythmeMots.normal;

  /// Règle ce rythme ; l'état des modules des cours de langue suit aussitôt, car les cartes acquises changent.
  Future<void> reglerRythmeMots(RythmeMots rythme) => _base.transaction((txn) async {
    await txn.rawUpdate(
      'UPDATE parametres SET rythme_mots = ?, date_modification = $maintenant WHERE parametres_id = 1',
      [rythme.name],
    );
    for (final c in await txn.query('cours', columns: ['cours_id'], where: 'langue_apprise IS NOT NULL')) {
      await ajusterDeblocage(txn, c['cours_id']! as int);
    }
  });

  /// La voix de chaque langue et leur vitesse (US-69).
  Future<ReglageVoix> voix() => reglageVoixDe(_base);

  Future<void> reglerVoix(ReglageVoix reglage) => _base.rawUpdate(
    'UPDATE parametres SET voix = ?, vitesse_voix = ?, date_modification = $maintenant WHERE parametres_id = 1',
    [reglage.parLangue.isEmpty ? null : jsonEncode(reglage.parLangue), reglage.lente ? 'lente' : null],
  );

  /// Les langues des cours de langue non archivés : celles dont la voix se règle (US-69 CA-1).
  Future<List<String>> languesDesCours() async => [
    for (final l in await _base.rawQuery(
      'SELECT DISTINCT langue_apprise AS l FROM cours WHERE langue_apprise IS NOT NULL AND archive = 0 ORDER BY 1',
    ))
      l['l']! as String,
  ];

  /// Garde le modèle choisi pour ce fournisseur ; il sert à la prochaine génération (US-39 CA-3).
  Future<void> reglerModele(Fournisseur fournisseur, String id) => _base.rawUpdate(
    'UPDATE parametres SET modele_${fournisseur.code} = ?, date_modification = $maintenant WHERE parametres_id = 1',
    [id],
  );
}
