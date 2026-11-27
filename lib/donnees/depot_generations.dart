import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'depot_modules.dart' show rangerModules;
import 'schema.dart';

/// Une section du module telle qu'elle est envoyée au service d'IA : numérotée de 1 à n dans tout le module
/// (ordre des ressources, puis rang dans la ressource). La carte cite ce numéro ; l'application le ramène à la section.
class SectionDuModule {
  const SectionDuModule({
    required this.numero,
    required this.id,
    required this.ressourceId,
    required this.titre,
    required this.contenu,
  });

  final int numero;
  final int id;
  final int ressourceId;
  final String? titre;
  final String contenu;
}

/// Consigne de génération (table consigne).
class Consigne {
  const Consigne({required this.id, required this.numeroVersion, required this.contenu});

  final int id;
  final String numeroVersion;
  final String contenu;
}

/// Motif de rejet, envoyé au service avec sa définition (cahier, 3.1).
class MotifRejet {
  const MotifRejet({required this.code, required this.libelle, required this.definition});

  final String code;
  final String libelle;
  final String definition;
}

/// Une carte produite par le service d'IA, contrôlée, rattachée à sa section, prête à enregistrer.
class CarteGeneree {
  const CarteGeneree({
    required this.section,
    required this.type,
    required this.question,
    required this.reponse,
    required this.propositions,
    required this.palier,
    required this.eclaircissement,
  });

  final SectionDuModule section;

  /// Code du type de carte : `qcm` ou `question_ouverte` (RG-01).
  final String type;
  final String question;
  final String reponse;

  /// Les quatre propositions d'un QCM ; null pour une question ouverte.
  final List<String>? propositions;

  /// Palier proposé : `simple`, `intermediaire` ou `expert` (RG-47).
  final String palier;
  final String eclaircissement;
}

/// Issue d'une génération qui ne s'est pas terminée (table generation, champ issue).
enum IssueGeneration { interrompue, echouee }

/// Générations des cartes d'un module (US-05) : début, fin, abandon, et cartes produites.
///
/// Les cartes ne sont écrites qu'à la fin, en une seule transaction avec le passage du module à « généré » :
/// une génération arrêtée, échouée ou coupée par la fermeture de l'application ne laisse aucune carte (CA-7, CA-10).
class DepotGenerations {
  DepotGenerations(this._base);

  final Database _base;

  /// Sections du module, numérotées de 1 à n.
  Future<List<SectionDuModule>> sections(int moduleId) async {
    final lignes = await _base.rawQuery(
      'SELECT s.section_id, s.ressource_id, s.titre, s.contenu FROM section s '
      'JOIN ressource r USING (ressource_id) WHERE r.module_id = ? ORDER BY r.ressource_id, s.rang',
      [moduleId],
    );
    return [
      for (final (i, l) in lignes.indexed)
        SectionDuModule(
          numero: i + 1,
          id: l['section_id']! as int,
          ressourceId: l['ressource_id']! as int,
          titre: l['titre'] as String?,
          contenu: l['contenu']! as String,
        ),
    ];
  }

  /// La consigne en vigueur : la plus récente des consignes non archivées.
  Future<Consigne> consigneEnVigueur() async {
    final l = (await _base.query('consigne', where: 'archive = 0', orderBy: 'consigne_id DESC', limit: 1)).single;
    return Consigne(
      id: l['consigne_id']! as int,
      numeroVersion: l['numero_version']! as String,
      contenu: l['contenu']! as String,
    );
  }

  /// Les motifs de rejet en vigueur, dans leur ordre de création.
  Future<List<MotifRejet>> motifs() async => [
    for (final l in await _base.query('motif_rejet', where: 'archive = 0', orderBy: 'motif_rejet_id'))
      MotifRejet(code: l['code']! as String, libelle: l['libelle']! as String, definition: l['definition']! as String),
  ];

  /// Enregistre le lancement d'une génération (issue « en_cours ») et rend son identifiant.
  Future<int> commencer({required int moduleId, required String serviceIa}) async {
    final consigne = await consigneEnVigueur();
    return _base.insert('generation', {'module_id': moduleId, 'consigne_id': consigne.id, 'service_ia': serviceIa});
  }

  /// La génération en cours d'un module, s'il y en a une.
  Future<int?> enCours(int moduleId) async {
    final l = await _base.query(
      'generation',
      columns: ['generation_id'],
      where: "module_id = ? AND issue = 'en_cours'",
      whereArgs: [moduleId],
    );
    return l.isEmpty ? null : l.first['generation_id']! as int;
  }

  /// Termine une génération : écrit ses cartes et passe le module à « généré », tout ou rien.
  /// [serviceIa] est le modèle qui a vraiment répondu (il peut différer du modèle demandé après un repli).
  Future<void> terminer(int generationId, {required List<CarteGeneree> cartes, required String serviceIa}) =>
      _base.transaction((txn) async {
        final g = (await txn.query('generation', where: 'generation_id = ?', whereArgs: [generationId])).single;
        final types = {for (final t in await txn.query('type_carte')) t['code']! as String: t['type_carte_id']! as int};
        for (final c in cartes) {
          await txn.insert('carte', {
            'module_id': g['module_id'],
            'ressource_id': c.section.ressourceId,
            'section_id': c.section.id,
            'generation_id': generationId,
            'type_carte_id': types[c.type],
            'question': c.question,
            'reponse': c.reponse,
            'propositions': c.propositions == null ? null : jsonEncode(c.propositions),
            'palier': c.palier,
            'eclaircissement': c.eclaircissement,
          });
        }
        await txn.update(
          'generation',
          {
            'issue': 'terminee',
            'service_ia': serviceIa,
            'nb_cartes_produites': cartes.length,
            'date_fin': _maintenant,
            'date_modification': _maintenant,
          },
          where: 'generation_id = ?',
          whereArgs: [generationId],
        );
        await txn.rawUpdate(
          "UPDATE module SET etat_preparation = 'genere', date_modification = $maintenant WHERE module_id = ?",
          [g['module_id']],
        );
        // Généré, le module rejoint les modules figés en tête du cours (décision du 27/11/2026).
        final cours = await txn.query(
          'module',
          columns: ['cours_id'],
          where: 'module_id = ?',
          whereArgs: [g['module_id']],
        );
        await rangerModules(txn, cours.single['cours_id']! as int);
      });

  /// Une génération arrêtée par l'auteur (RG-53) ou échouée : aucune carte, le module reste en préparation.
  Future<void> abandonner(int generationId, IssueGeneration issue) => _base.transaction((txn) async {
    await txn.delete('carte', where: 'generation_id = ?', whereArgs: [generationId]);
    await txn.update(
      'generation',
      {'issue': issue.name, 'date_fin': _maintenant, 'date_modification': _maintenant},
      where: 'generation_id = ?',
      whereArgs: [generationId],
    );
  });

  /// Au démarrage : les générations restées « en cours » ont été coupées par la fermeture de l'application (CA-7).
  /// Elles passent à « interrompue », sans carte. Rend leur nombre.
  Future<int> nettoyerInterrompues() => _base.transaction((txn) async {
    final ids = [
      for (final l in await txn.query('generation', columns: ['generation_id'], where: "issue = 'en_cours'"))
        l['generation_id']! as int,
    ];
    for (final id in ids) {
      await txn.delete('carte', where: 'generation_id = ?', whereArgs: [id]);
      await txn.update(
        'generation',
        {'issue': 'interrompue', 'date_fin': _maintenant, 'date_modification': _maintenant},
        where: 'generation_id = ?',
        whereArgs: [id],
      );
    }
    return ids.length;
  });

  static String get _maintenant => DateTime.now().toUtc().toIso8601String();
}
