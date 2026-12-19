import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../configuration.dart' show leconsExemplesMax, leconsPaliersMax, leconsRejetsMax;
import 'depot_modules.dart' show ajusterDeblocage;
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
    this.section,
    this.motId,
    required this.type,
    required this.question,
    required this.reponse,
    required this.propositions,
    required this.palier,
    required this.eclaircissement,
    this.phrase,
    this.autresReponses = const [],
    this.indice,
    this.phraseExemple,
  });

  /// La section d'origine d'une carte de module ; null pour une carte d'un mot.
  final SectionDuModule? section;

  /// Le mot (sa ressource) d'une carte d'un cours de langue (US-51) ; null pour une carte de module.
  final int? motId;

  /// Code du type de carte : `qcm` ou `question_ouverte` (RG-01) ; pour un mot, `reconnaissance`, `sens`,
  /// `definition` ou `formes` (US-51).
  final String type;
  final String question;
  final String reponse;

  /// Les quatre propositions d'un QCM ; null pour une question ouverte.
  final List<String>? propositions;

  /// Palier proposé : `simple`, `intermediaire` ou `expert` (RG-47).
  final String palier;
  final String eclaircissement;

  /// La phrase à compléter d'un sujet de grammaire, et les autres réponses admises (US-56).
  final String? phrase;
  final List<String> autresReponses;

  /// Le sens de ce qui manque dans une phrase à compléter, et la phrase complète dont l'application tire la dictée, la
  /// phrase à reconstruire et la lecture (US-97 CA-3, CA-4) ; null sinon.
  final String? indice;
  final String? phraseExemple;
}

/// Ce que la vérification des autres modules du cours apprend à la génération suivante (RG-09, US-06 CA-1).
class LeconsDuCours {
  const LeconsDuCours({
    required this.acceptees,
    required this.rejetees,
    required this.regles,
    required this.rejets,
    required this.exemples,
    required this.paliers,
  });

  static const vides = LeconsDuCours(acceptees: 0, rejetees: 0, regles: [], rejets: [], exemples: [], paliers: []);

  /// Nombre de cartes acceptées et rejetées dans le cours, en tout.
  final int acceptees;
  final int rejetees;

  /// Règle de consigne de chaque motif utilisé (`motif_rejet.regle_consigne`), dans l'ordre des motifs.
  final List<String> regles;

  /// Les cartes rejetées les plus récentes, avec le libellé de leur motif.
  final List<({String question, String reponse, String motif})> rejets;

  /// Les cartes acceptées les plus récentes.
  final List<({String question, String reponse})> exemples;

  /// Les paliers corrigés les plus récents (codes : `simple`, `intermediaire`, `expert`).
  final List<({String question, String propose, String corrige})> paliers;

  bool get estVide => acceptees == 0 && rejetees == 0 && paliers.isEmpty;
}

/// Issue d'une génération qui ne s'est pas terminée (table generation, champ issue).
enum IssueGeneration { interrompue, echouee }

/// Une génération en différé envoyée en lot au fournisseur, pas encore reçue (US-84). Un lot de mots en porte
/// plusieurs, une par demande, sous le même [lotId] (US-87).
class LotEnAttente {
  const LotEnAttente({
    required this.generationId,
    this.sujet = 'module',
    required this.moduleId,
    required this.nomModule,
    required this.lotId,
    required this.fournisseur,
    required this.envoye,
  });

  final int generationId;
  final int moduleId;
  final String nomModule;

  /// Ce que la demande génère : « module » (ses ressources), « langue » (les mêmes, dans un cours de
  /// langue, US-97), « mot » (un paquet de mots) ou « sujet » (US-87).
  final String sujet;

  /// L'identifiant du lot chez le fournisseur.
  final String lotId;

  /// Code du fournisseur qui a reçu le lot (« claude » ou « mistral »).
  final String fournisseur;

  /// Heure d'envoi, en temps universel.
  final DateTime envoye;
}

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

  /// La consigne en vigueur pour un module, des mots (« mot », US-51), un sujet de grammaire (« sujet », US-56) ou un
  /// cours écrit d'un cours de langue (« langue », US-97) : la dernière version non archivée.
  Future<Consigne> consigneEnVigueur({String sujet = 'module'}) async {
    // Le sujet est lu sur la ligne : une base d'avant la version 16 (tests de mise à jour) n'a que des consignes de
    // module.
    final l = (await _base.query(
      'consigne',
      where: 'archive = 0',
      orderBy: 'consigne_id DESC',
    )).firstWhere((c) => (c['sujet'] ?? 'module') == sujet);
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

  /// Les leçons des cartes décidées des autres modules du même cours (RG-09, US-06 CA-1), les plus récentes d'abord.
  Future<LeconsDuCours> lecons(int moduleId) async {
    const duCours =
        'FROM carte c JOIN module m USING (module_id) '
        'WHERE m.cours_id = (SELECT cours_id FROM module WHERE module_id = ?) AND c.module_id <> ? AND c.origine <> \'exercice\'';
    const recentes = 'ORDER BY c.date_decision DESC, c.carte_id DESC';
    final args = [moduleId, moduleId];
    final compte = (await _base.rawQuery(
      "SELECT TOTAL(c.decision = 'acceptee') AS acceptees, TOTAL(c.decision = 'rejetee') AS rejetees $duCours",
      args,
    )).single;
    final rejets = await _base.rawQuery(
      'SELECT c.question, c.reponse, r.libelle FROM carte c JOIN module m USING (module_id) '
      'JOIN motif_rejet r USING (motif_rejet_id) '
      'WHERE m.cours_id = (SELECT cours_id FROM module WHERE module_id = ?) AND c.module_id <> ? AND c.origine <> \'exercice\' '
      "AND c.decision = 'rejetee' $recentes LIMIT $leconsRejetsMax",
      args,
    );
    final regles = await _base.rawQuery(
      'SELECT r.regle_consigne FROM motif_rejet r WHERE r.motif_rejet_id IN '
      "(SELECT c.motif_rejet_id $duCours AND c.decision = 'rejetee') ORDER BY r.motif_rejet_id",
      args,
    );
    final exemples = await _base.rawQuery(
      "SELECT c.question, c.reponse $duCours AND c.decision = 'acceptee' $recentes LIMIT $leconsExemplesMax",
      args,
    );
    final paliers = await _base.rawQuery(
      'SELECT c.question, c.palier, c.palier_corrige $duCours AND c.palier_corrige IS NOT NULL '
      '$recentes LIMIT $leconsPaliersMax',
      args,
    );
    return LeconsDuCours(
      acceptees: (compte['acceptees']! as num).toInt(),
      rejetees: (compte['rejetees']! as num).toInt(),
      regles: [for (final l in regles) l['regle_consigne']! as String],
      rejets: [
        for (final l in rejets)
          (question: l['question']! as String, reponse: l['reponse']! as String, motif: l['libelle']! as String),
      ],
      exemples: [for (final l in exemples) (question: l['question']! as String, reponse: l['reponse']! as String)],
      paliers: [
        for (final l in paliers)
          (
            question: l['question']! as String,
            propose: l['palier']! as String,
            corrige: l['palier_corrige']! as String,
          ),
      ],
    );
  }

  /// Les questions des cartes des autres modules du même cours, quelle que soit leur décision : la génération écarte
  /// une carte trop proche de l'une d'elles (RG-10, US-06 CA-2). [avecReponse] : leur réponse à la suite (US-97).
  Future<List<String>> questionsDuCours(int moduleId, {bool avecReponse = false}) async => [
    for (final l in await _base.rawQuery(
      'SELECT ${avecReponse ? "c.question || ' ' || c.reponse AS question" : 'c.question'} FROM carte c JOIN module m USING (module_id) '
      'WHERE m.cours_id = (SELECT cours_id FROM module WHERE module_id = ?) AND c.module_id <> ? AND c.origine <> \'exercice\' ORDER BY c.carte_id',
      [moduleId, moduleId],
    ))
      l['question']! as String,
  ];

  /// Enregistre le lancement d'une génération (issue « en_cours ») et rend son identifiant. [lotId] : la demande
  /// envoyée en lot au fournisseur (US-84 CA-2), qui reste en attente jusqu'à sa réception.
  Future<int> commencer({
    required int moduleId,
    required String serviceIa,
    String sujet = 'module',
    String? lotId,
  }) async {
    final consigne = await consigneEnVigueur(sujet: sujet);
    return _base.insert('generation', {
      'module_id': moduleId,
      'consigne_id': consigne.id,
      'service_ia': serviceIa,
      'lot_id': ?lotId,
    });
  }

  /// Les générations en différé dont le lot n'est pas encore reçu (US-84 CA-2), les plus anciennes d'abord.
  Future<List<LotEnAttente>> lotsEnAttente({int? moduleId}) async => [
    for (final l in await _base.rawQuery(
      'SELECT g.generation_id, g.module_id, m.nom, g.lot_id, g.service_ia, g.date_debut, c.sujet '
      'FROM generation g JOIN module m USING (module_id) JOIN consigne c USING (consigne_id) '
      "WHERE g.issue = 'en_cours' AND g.lot_id IS NOT NULL ${moduleId == null ? '' : 'AND g.module_id = ?'} "
      'ORDER BY g.generation_id',
      [?moduleId],
    ))
      LotEnAttente(
        generationId: l['generation_id']! as int,
        sujet: l['sujet']! as String,
        moduleId: l['module_id']! as int,
        nomModule: l['nom']! as String,
        lotId: l['lot_id']! as String,
        fournisseur: l['service_ia']! as String,
        envoye: DateTime.parse(l['date_debut']! as String),
      ),
  ];

  /// Les générations [ids], commencées avant l'envoi, attendent le lot [lotId] (US-87 CA-2).
  Future<void> attacherLot(List<int> ids, String lotId) => _base.update(
    'generation',
    {'lot_id': lotId, 'date_modification': _maintenant},
    where: 'generation_id IN (${List.filled(ids.length, '?').join(', ')})',
    whereArgs: ids,
  );

  /// Le lot en attente d'un module, s'il y en a un (US-84 CA-4).
  Future<LotEnAttente?> lotDuModule(int moduleId) async => (await lotsEnAttente(moduleId: moduleId)).firstOrNull;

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

  /// Termine une génération : écrit ses cartes et passe le module à « généré », tout ou rien. Rend faux, sans rien
  /// écrire, si elle n'est plus en cours : un lot reçu deux fois, par l'application et la tâche de fond (US-84 CA-2).
  /// [serviceIa] est le modèle qui a vraiment répondu (il peut différer du modèle demandé après un repli).
  /// [doublons] : cartes écartées comme doublons (RG-10, US-06 CA-3), comptées dans la génération.
  /// [jetonsEntree], [jetonsSortie] : ce que la génération a coûté, si le service l'a dit (T-17 CA-7).
  Future<bool> terminer(
    int generationId, {
    required List<CarteGeneree> cartes,
    required String serviceIa,
    int doublons = 0,
    int? jetonsEntree,
    int? jetonsSortie,
  }) => _base.transaction((txn) async {
    final g = (await txn.query('generation', where: 'generation_id = ?', whereArgs: [generationId])).single;
    if (g['issue'] != 'en_cours') return false;
    final types = {for (final t in await txn.query('type_carte')) t['code']! as String: t['type_carte_id']! as int};
    for (final c in cartes) {
      await txn.insert('carte', {
        'module_id': g['module_id'],
        'ressource_id': c.section?.ressourceId ?? c.motId,
        'section_id': c.section?.id,
        'generation_id': generationId,
        'type_carte_id': types[c.type],
        'question': c.question,
        'reponse': c.reponse,
        'propositions': c.propositions == null ? null : jsonEncode(c.propositions),
        'palier': c.palier,
        'eclaircissement': c.eclaircissement,
        'phrase': ?c.phrase,
        'indice': ?c.indice,
        'phrase_exemple': ?c.phraseExemple,
        if (c.autresReponses.isNotEmpty) 'autres_reponses': jsonEncode(c.autresReponses),
      });
    }
    await txn.update(
      'generation',
      {
        'issue': 'terminee',
        'service_ia': serviceIa,
        'nb_cartes_produites': cartes.length,
        'nb_doublons_ecartes': doublons,
        'jetons_entree': ?jetonsEntree,
        'jetons_sortie': ?jetonsSortie,
        'date_fin': _maintenant,
        'date_modification': _maintenant,
      },
      where: 'generation_id = ?',
      whereArgs: [generationId],
    );
    await txn.rawUpdate(
      // Un module déjà validé qui reçoit les cartes de nouveaux mots le reste (US-51 CA-4).
      "UPDATE module SET etat_preparation = 'genere', date_modification = $maintenant "
      "WHERE module_id = ? AND etat_preparation = 'en_preparation'",
      [g['module_id']],
    );
    // Généré, le module garde sa place : l'ordre est celui de l'apprenant (US-80 CA-1).
    final cours = await txn.query('module', columns: ['cours_id'], where: 'module_id = ?', whereArgs: [g['module_id']]);
    await ajusterDeblocage(txn, cours.single['cours_id']! as int);
    return true;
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
      // Un lot envoyé en différé n'est pas coupé par la fermeture : il attend sa réception (US-84 CA-2).
      for (final l in await txn.query(
        'generation',
        columns: ['generation_id'],
        where: "issue = 'en_cours' AND lot_id IS NULL",
      ))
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
