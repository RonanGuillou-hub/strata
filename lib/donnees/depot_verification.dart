// Vérification des cartes d'un module généré, une par une (US-07, EF-06 à EF-08, EF-29) : la carte suivante,
// l'avancement, accepter, rejeter avec un motif, corriger le palier. Chaque décision est enregistrée aussitôt
// (CA-2), si bien qu'une vérification interrompue reprend où elle en était (CA-6).
//
// Volontairement absent (CA-5, RG-02, RG-03, RG-17) : tout accepter d'un coup, modifier une carte (hors palier),
// la supprimer. Annuler la dernière décision : US-08 ; changer n'importe quelle décision viendra avec US-09.
import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'depot_generations.dart' show MotifRejet;
import 'depot_modules.dart' show ajusterDeblocage, rouvrirApresApport;
import 'schema.dart' show maintenant, paliers;
import '../regles/repetition_espacee.dart' show MemoireCarte;
import 'echelle_mot.dart';
import 'exercices_mot.dart';

export 'echelle_mot.dart' show Echelon;

export 'depot_generations.dart' show MotifRejet;

/// Refus : la décision n'est pas possible (carte déjà décidée, module validé, motif ou palier inconnu).
class DecisionImpossible implements Exception {
  const DecisionImpossible(this.raison);
  final String raison;
  @override
  String toString() => raison;
}

/// La section d'où vient une carte, et sa ressource (EF-06).
class SectionOrigine {
  const SectionOrigine({
    required this.titre,
    required this.contenu,
    required this.fichier,
    required this.typeRessource,
  });

  /// Titre de la section ; null pour le texte d'un document sans titre.
  final String? titre;
  final String contenu;

  /// Nom du fichier de la ressource (ou son titre, s'il n'y a pas de fichier).
  final String fichier;

  /// Code du type de ressource (`pdf`, `notebook`), pour l'icône.
  final String typeRessource;
}

/// Une carte à vérifier, telle que l'écran la montre en entier (CA-1).
/// La décision prise sur une carte générée (`carte.decision`).
enum Decision {
  aVerifier('a_verifier'),
  acceptee('acceptee'),
  rejetee('rejetee');

  const Decision(this.code);
  final String code;
  static Decision deCode(String code) => values.firstWhere((d) => d.code == code);
}

class CarteAVerifier {
  const CarteAVerifier({
    required this.id,
    required this.qcm,
    this.type = '',
    required this.question,
    required this.reponse,
    required this.propositions,
    required this.palier,
    required this.palierCorrige,
    required this.eclaircissement,
    required this.section,
    this.decision = Decision.aVerifier,
    this.motif,
    this.aLaMain = false,
    this.approfondissement,
    this.echelon,
    this.mot,
    this.sujet,
    this.retenue = false,
    String? enonce,
    String? reponseExacte,
    this.phrase,
    this.indice,
    this.autresReponses = const [],
    this.langue,
  }) : enonce = enonce ?? question,
       reponseExacte = reponseExacte ?? reponse;

  final int id;

  /// La décision prise sur la carte, et le libellé du motif d'un rejet (US-09 CA-1).
  final Decision decision;
  final String? motif;
  final bool qcm;

  /// Le code du type de carte (`type_carte`).
  final String type;

  /// En une fois, pour les listes : l'indice, la question et la phrase ; la réponse et les autres admises.
  final String question;
  final String reponse;

  /// Séparés, pour montrer la carte comme en séance (US-27 CA-3) : la question et la réponse seules, la phrase à
  /// compléter, le sens de ce qui manque, les autres réponses admises.
  final String enonce;
  final String reponseExacte;
  final String? phrase;
  final String? indice;
  final List<String> autresReponses;

  /// Le code de la langue apprise du cours, pour la consigne ; null dans un autre cours.
  final String? langue;

  /// Les quatre propositions d'un QCM, dont la réponse ; vide pour une question ouverte.
  final List<String> propositions;

  /// Palier proposé par la génération (RG-47) : `simple`, `intermediaire` ou `expert`.
  final String palier;

  /// Palier corrigé par l'auteur, gardé à part (CA-8) ; null s'il n'a pas été corrigé.
  final String? palierCorrige;

  /// Le palier que montre la carte : le corrigé s'il existe.
  String get palierAffiche => palierCorrige ?? palier;
  final String eclaircissement;

  /// La section d'origine ; null pour une carte écrite à la main (US-46 CA-5).
  final SectionOrigine? section;

  /// Carte écrite à la main par l'apprenant, sans génération (US-46, `carte.origine`).
  final bool aLaMain;

  /// L'approfondissement demandé en séance au service d'IA (US-48 CA-6) ; null tant qu'il n'y en a pas.
  final String? approfondissement;

  /// Sa place dans l'échelle de son mot (US-59 CA-3) ; null pour une carte qui ne vient pas d'un mot, ou rejetée. Lue
  /// seulement pour la liste des cartes d'un module.
  final Echelon? echelon;

  /// Le mot dont vient la carte ; null pour une autre carte.
  final ({int id, String texte})? mot;

  /// Le sujet de grammaire dont vient la carte (US-56) ; null pour une autre carte.
  final String? sujet;

  /// Carte retenue (US-09) : acceptée, et sa prochaine révision est à 21 jours ou plus (RG-34), ou, pour un mot,
  /// remplacée par sa carte suivante (US-59). Les mêmes cartes que « Retenues durablement » sur la fiche du module.
  final bool retenue;
}

/// Où en est la vérification d'un module (CA-4).
class Avancement {
  const Avancement({
    required this.total,
    required this.acceptees,
    required this.rejetees,
    this.moduleValide = false,
    this.apports = false,
  });
  final int total;

  /// Le module est validé : ses décisions sont définitives, plus d'annulation ni de validation (US-08 CA-3).
  final bool moduleValide;

  /// Les cartes de nouveaux mots d'un module validé (US-51 CA-4) : le compte ne porte que sur elles ; l'annulation
  /// reste possible sur elles, et la fin se passe de « Valider ».
  final bool apports;
  final int acceptees;
  final int rejetees;
  int get verifiees => acceptees + rejetees;
  bool get terminee => total > 0 && verifiees == total;

  /// « 12 cartes vérifiées sur 28 », et « dont 3 rejetées » s'il y en a (essai du 27/11) : « dont » dit que les
  /// rejetées sont comptées parmi les vérifiées.
  String get texte {
    final base = '$verifiees ${verifiees > 1 ? 'cartes vérifiées' : 'carte vérifiée'} sur $total';
    return rejetees == 0 ? base : '$base, dont $rejetees ${rejetees > 1 ? 'rejetées' : 'rejetée'}';
  }
}

class DepotVerification {
  DepotVerification(this._base);

  final Database _base;

  /// La première carte à vérifier du module, dans l'ordre de la génération ; null s'il n'en reste pas.
  Future<CarteAVerifier?> prochaine(int moduleId) async {
    final l = await _lire("c.module_id = ? AND c.decision = 'a_verifier'", [moduleId], limite: 1);
    return l.isEmpty ? null : l.single;
  }

  /// Toutes les cartes du module, dans l'ordre de la génération, avec leur décision (US-09 CA-1).
  Future<List<CarteAVerifier>> cartes(int moduleId) => _lire('c.module_id = ?', [moduleId], echelonsDe: moduleId);

  /// Une carte, avec sa décision (US-09 CA-2) ; null si elle n'existe pas.
  Future<CarteAVerifier?> carte(int carteId) async {
    final l = await _lire('c.carte_id = ?', [carteId]);
    return l.isEmpty ? null : l.single;
  }

  /// Les cartes qui répondent à [condition], dans l'ordre de la génération, au plus [limite].
  Future<List<CarteAVerifier>> _lire(String condition, List<Object?> arguments, {int? limite, int? echelonsDe}) async {
    final echelons = echelonsDe == null ? const <int, Echelon>{} : await echelonsDesMots(_base, moduleId: echelonsDe);
    final lignes = await _base.rawQuery('''
      SELECT c.carte_id, t.forme_reponse AS type, t.code AS type_carte, c.question, c.phrase, c.indice, c.autres_reponses, c.reponse, c.propositions, c.palier, c.palier_corrige,
             c.etat_memorisation, c.date_echeance, c.date_revision, c.stabilite, c.difficulte, c.etape,
             c.eclaircissement, s.titre AS section_titre, s.contenu AS section_contenu, c.origine, c.approfondissement,
             c.ressource_id, COALESCE(r.nom_fichier, r.titre) AS fichier, tr.code AS type_ressource, c.decision, mr.libelle AS motif, co.langue_apprise
      FROM carte c
        JOIN module m ON m.module_id = c.module_id
        JOIN cours co ON co.cours_id = m.cours_id
        JOIN type_carte t USING (type_carte_id)
        LEFT JOIN ressource r ON r.ressource_id = c.ressource_id
        LEFT JOIN type_ressource tr ON tr.type_ressource_id = r.type_ressource_id
        LEFT JOIN section s ON s.section_id = c.section_id
        LEFT JOIN motif_rejet mr ON mr.motif_rejet_id = c.motif_rejet_id
      WHERE $condition
      ORDER BY c.origine = 'main' DESC, CASE WHEN c.origine = 'main' THEN -c.carte_id ELSE c.carte_id END
      ${limite == null ? '' : 'LIMIT $limite'}''', arguments);
    return [
      for (final c in lignes)
        CarteAVerifier(
          id: c['carte_id']! as int,
          qcm: c['type'] == 'qcm',
          type: c['type_carte']! as String,
          // L'indice au-dessus de la phrase à compléter (US-97 CA-3).
          question: {?c['indice'] as String?, c['question']! as String, ?c['phrase'] as String?}.join('\n'),
          // Les autres réponses admises d'une phrase à compléter se vérifient avec elle (US-56 CA-3).
          reponse: [
            c['reponse']! as String,
            if (c['autres_reponses'] case final String autres)
              'Aussi admis : ${List<String>.from(jsonDecode(autres) as List).join(', ')}',
          ].join('\n'),
          enonce: c['question']! as String,
          reponseExacte: c['reponse']! as String,
          phrase: c['phrase'] as String?,
          indice: c['indice'] as String?,
          autresReponses: [
            if (c['autres_reponses'] case final String autres) ...List<String>.from(jsonDecode(autres) as List),
          ],
          langue: c['langue_apprise'] as String?,
          propositions: c['propositions'] == null
              ? const []
              : List<String>.from(jsonDecode(c['propositions']! as String) as List),
          palier: c['palier']! as String,
          palierCorrige: c['palier_corrige'] as String?,
          eclaircissement: c['eclaircissement']! as String,
          // La carte d'un mot n'a pas de section : le nom du mot, affiché avec elle, donnerait la réponse.
          section: c['fichier'] == null || c['type_ressource'] == 'mot' || c['type_ressource'] == 'sujet'
              ? null
              : SectionOrigine(
                  titre: c['section_titre'] as String?,
                  contenu: c['section_contenu'] as String? ?? '',
                  fichier: c['fichier']! as String,
                  typeRessource: c['type_ressource']! as String,
                ),
          decision: Decision.deCode(c['decision']! as String),
          motif: c['motif'] as String?,
          aLaMain: c['origine'] == 'main',
          approfondissement: c['approfondissement'] as String?,
          echelon: echelons[c['carte_id']],
          sujet: c['type_ressource'] == 'sujet' ? c['fichier']! as String : null,
          mot: c['type_ressource'] == 'mot' ? (id: c['ressource_id']! as int, texte: c['fichier']! as String) : null,
          retenue:
              c['decision'] == Decision.acceptee.code &&
              (MemoireCarte.deLigne(c).retenueDurablement || (echelons[c['carte_id']]?.acquise ?? false)),
        ),
    ];
  }

  /// Cartes du module, acceptées et rejetées (CA-4) ; avec [depuis], seulement celles des générations à partir de
  /// celle-là : les cartes de nouveaux mots d'un module validé (US-51 CA-4, [premiereGenerationAVerifier]).
  Future<Avancement> avancement(int moduleId, {int? depuis}) async {
    final l = (await _base.rawQuery(
      '''
      SELECT COUNT(*) AS total,
             COALESCE(SUM(decision = 'acceptee'), 0) AS acceptees,
             COALESCE(SUM(decision = 'rejetee'), 0) AS rejetees,
             (SELECT etat_preparation = 'valide' FROM module WHERE module_id = ?) AS valide
      FROM carte WHERE module_id = ? ${depuis == null ? '' : 'AND generation_id >= $depuis'}''',
      [moduleId, moduleId],
    )).single;
    return Avancement(
      total: l['total']! as int,
      acceptees: l['acceptees']! as int,
      rejetees: l['rejetees']! as int,
      moduleValide: l['valide'] == 1,
      apports: l['valide'] == 1 && depuis != null,
    );
  }

  /// La première génération dont des cartes restent à vérifier dans un module validé (US-51 CA-4) ; null pour un
  /// module généré, ou s'il ne reste rien à vérifier.
  Future<int?> premiereGenerationAVerifier(int moduleId) async =>
      (await _base.rawQuery(
            '''
    SELECT MIN(c.generation_id) AS g FROM carte c JOIN module m USING (module_id)
    WHERE c.module_id = ? AND c.decision = 'a_verifier' AND m.etat_preparation = 'valide' ''',
            [moduleId],
          )).single['g']
          as int?;

  /// Les motifs de rejet en vigueur, dans leur ordre (CA-3, RG-18).
  Future<List<MotifRejet>> motifs() async => [
    for (final l in await _base.query('motif_rejet', where: 'archive = 0', orderBy: 'motif_rejet_id'))
      MotifRejet(code: l['code']! as String, libelle: l['libelle']! as String, definition: l['definition']! as String),
  ];

  /// Enregistre une carte écrite à la main (US-46 CA-4) : acceptée d'office, nouvelle, sans ressource, génération
  /// ni section (T-17). Un module maîtrisé redevient débloqué (T-17 CA-5). Refusée pour un module en préparation
  /// (CA-1) et pour une carte incomplète (CA-3) : question ou réponse vide ; pour un QCM, quatre propositions
  /// différentes dont la réponse. Rend l'identifiant de la carte.
  Future<int> ajouterALaMain(
    int moduleId, {
    required bool qcm,
    required String question,
    required String reponse,
    List<String> propositions = const [],
    String palier = 'intermediaire',
    String eclaircissement = '',
  }) => _base.transaction((txn) async {
    final etat = (await txn.query(
      'module',
      columns: ['etat_preparation'],
      where: 'module_id = ?',
      whereArgs: [moduleId],
    )).single['etat_preparation'];
    if (etat == 'en_preparation') {
      throw const DecisionImpossible('Un module en préparation n’a pas encore de cartes : générez-les d’abord.');
    }
    final (q, r) = (question.trim(), reponse.trim());
    final props = [for (final p in propositions) p.trim()];
    final complet =
        q.isNotEmpty &&
        r.isNotEmpty &&
        paliers.contains(palier) &&
        (!qcm ||
            (props.length == 4 &&
                props.every((p) => p.isNotEmpty) &&
                props.map((p) => p.toLowerCase()).toSet().length == 4 &&
                props.contains(r)));
    if (!complet) throw const DecisionImpossible('La carte est incomplète.');
    final type = (await txn.query(
      'type_carte',
      columns: ['type_carte_id'],
      where: 'code = ?',
      whereArgs: [qcm ? 'qcm' : 'question_ouverte'],
    )).single['type_carte_id'];
    final id = await txn.insert('carte', {
      'module_id': moduleId,
      'origine': 'main',
      'type_carte_id': type,
      'question': q,
      'reponse': r,
      'propositions': qcm ? jsonEncode(props) : null,
      'palier': palier,
      'eclaircissement': eclaircissement.trim(),
      'decision': 'acceptee',
    });
    await txn.rawUpdate('UPDATE carte SET date_decision = $maintenant WHERE carte_id = ?', [id]);
    await rouvrirApresApport(txn, moduleId);
    return id;
  });

  /// « Accepter » (CA-2) ; avec [changer], une carte déjà décidée change d'avis, son motif de rejet effacé (US-09
  /// CA-2, RG-20).
  Future<void> accepter(int carteId, {bool changer = false}) =>
      _decider(carteId, {'decision': 'acceptee', 'motif_rejet_id': null}, changer: changer);

  /// « Rejeter », avec un motif obligatoire (CA-3, RG-18) ; avec [changer], une carte déjà décidée (US-09 CA-2).
  Future<void> rejeter(int carteId, String codeMotif, {bool changer = false}) async {
    final motif = await _base.query(
      'motif_rejet',
      columns: ['motif_rejet_id'],
      where: 'code = ? AND archive = 0',
      whereArgs: [codeMotif],
    );
    if (motif.isEmpty) throw const DecisionImpossible('Choisissez un motif de rejet.');
    await _decider(carteId, {
      'decision': 'rejetee',
      'motif_rejet_id': motif.single['motif_rejet_id'],
    }, changer: changer);
  }

  /// Corrige le palier d'une carte (CA-8, RG-47) : la correction est gardée à part du palier proposé ; revenir au
  /// palier proposé efface la correction. Possible tant que le module n'est pas validé, même après la décision.
  Future<void> corrigerPalier(int carteId, String palier) async {
    if (!paliers.contains(palier)) throw DecisionImpossible('Palier inconnu : $palier.');
    final n = await _base.rawUpdate(
      '''
      UPDATE carte SET palier_corrige = CASE WHEN palier = ? THEN NULL ELSE ? END, date_modification = $maintenant
      WHERE carte_id = ?
        AND ((SELECT etat_preparation FROM module m WHERE m.module_id = carte.module_id) = 'genere'
          OR ((SELECT etat_preparation FROM module m WHERE m.module_id = carte.module_id) = 'valide'
            AND decision = 'a_verifier'))''',
      [palier, palier, carteId],
    );
    if (n == 0) throw const DecisionImpossible('Le palier de cette carte ne peut plus changer.');
  }

  /// « Annuler la dernière décision » (US-08) : la carte décidée le plus récemment redevient « à vérifier », son
  /// motif de rejet effacé (CA-2) ; sa correction de palier, indépendante de la décision, est gardée. Répétée, elle
  /// remonte d'une décision à chaque fois. Refusée pour un module validé (CA-3, RG-20) ou sans décision. Rend
  /// l'identifiant de la carte remise à vérifier.
  /// Dans un module validé, seulement sur les cartes des générations à partir de [depuis] (cartes de nouveaux mots,
  /// US-51 CA-4), jamais révisées.
  Future<int> annulerDerniere(int moduleId, {int? depuis}) => _base.transaction((txn) async {
    final derniere = await txn.rawQuery(
      '''
      SELECT c.carte_id FROM carte c JOIN module m USING (module_id)
      WHERE c.module_id = ? AND c.decision <> 'a_verifier'
        AND (m.etat_preparation = 'genere'
          OR (m.etat_preparation = 'valide' AND c.generation_id >= ? AND c.etat_memorisation = 'nouvelle'
              AND NOT EXISTS (SELECT 1 FROM revision r WHERE r.carte_id = c.carte_id)))
      ORDER BY c.date_decision DESC, c.carte_id DESC
      LIMIT 1''',
      [moduleId, depuis ?? 1 << 62],
    );
    if (derniere.isEmpty) throw const DecisionImpossible('Aucune décision à annuler.');
    final id = derniere.single['carte_id']! as int;
    await txn.rawUpdate(
      "UPDATE carte SET decision = 'a_verifier', motif_rejet_id = NULL, date_decision = NULL, "
      'date_modification = $maintenant WHERE carte_id = ?',
      [id],
    );
    // Les exercices de son mot, jamais révisés, seront fabriqués de nouveau quand il sera décidé (US-53 CA-8).
    await txn.rawDelete(
      "DELETE FROM carte WHERE origine = 'exercice' AND etat_memorisation = 'nouvelle' "
      'AND ressource_id = (SELECT ressource_id FROM carte WHERE carte_id = ?) '
      'AND NOT EXISTS (SELECT 1 FROM revision r WHERE r.carte_id = carte.carte_id)',
      [id],
    );
    return id;
  });

  /// « Valider » (US-10 CA-3) : le module passe à « validé », ses décisions deviennent définitives et ses cartes
  /// acceptées deviennent des cartes actives, d'un seul coup (ENF-03). Refusé tant qu'une carte reste à vérifier
  /// (CA-2) ou si le module n'est pas généré. Rend le nombre de cartes actives.
  Future<int> valider(int moduleId) => _base.transaction((txn) async {
    final etat = await txn.rawQuery(
      '''
      SELECT m.etat_preparation, m.cours_id,
        (SELECT COUNT(*) FROM carte c WHERE c.module_id = m.module_id AND c.decision = 'a_verifier') AS restantes,
        (SELECT COUNT(*) FROM carte c WHERE c.module_id = m.module_id AND c.decision = 'acceptee') AS acceptees
      FROM module m WHERE m.module_id = ?''',
      [moduleId],
    );
    if (etat.isEmpty || etat.single['etat_preparation'] != 'genere') {
      throw const DecisionImpossible('Ce module n’est pas prêt à être validé.');
    }
    if ((etat.single['restantes']! as int) > 0) throw const DecisionImpossible('Il reste des cartes à vérifier.');
    await txn.rawUpdate(
      "UPDATE module SET etat_preparation = 'valide', date_validation = $maintenant, date_modification = $maintenant "
      'WHERE module_id = ?',
      [moduleId],
    );
    await fabriquerExercices(txn, moduleId: moduleId);
    await ajusterDeblocage(txn, etat.single['cours_id']! as int);
    return etat.single['acceptees']! as int;
  });

  /// Une décision ne porte que sur une carte d'un module généré (RG-20) : encore à vérifier à la vérification
  /// (RG-19), ou déjà décidée quand on la change depuis la liste des cartes ([changer], US-09 CA-2). Dans un module
  /// validé, seulement sur une carte encore à vérifier, celle d'un nouveau mot (US-51 CA-4) : acceptée, elle entre
  /// aussitôt en révision, et le déblocage est ajusté (un cours « dès ses cartes acceptées », US-61).
  Future<void> _decider(int carteId, Map<String, Object?> valeurs, {bool changer = false}) =>
      _base.transaction((txn) async {
        final colonnes = valeurs.keys.map((c) => '$c = ?').join(', ');
        final n = await txn.rawUpdate(
          '''
          UPDATE carte SET $colonnes, date_decision = $maintenant, date_modification = $maintenant
          WHERE carte_id = ? AND (
            ((SELECT etat_preparation FROM module m WHERE m.module_id = carte.module_id) = 'genere'
              ${changer ? '' : "AND decision = 'a_verifier'"})
            OR ((SELECT etat_preparation FROM module m WHERE m.module_id = carte.module_id) = 'valide'
              AND decision = 'a_verifier'))''',
          [...valeurs.values, carteId],
        );
        if (n == 0) throw const DecisionImpossible('Cette carte n’est plus à vérifier.');
        final m = (await txn.rawQuery(
          'SELECT m.module_id, m.cours_id, m.etat_preparation FROM carte c JOIN module m USING (module_id) '
          'WHERE c.carte_id = ?',
          [carteId],
        )).single;
        if (m['etat_preparation'] == 'valide') {
          // La dernière carte d'un mot décidée, ses exercices sont fabriqués (US-53 CA-8).
          await fabriquerExercices(txn, moduleId: m['module_id']! as int);
          await rouvrirApresApport(txn, m['module_id']! as int);
          await ajusterDeblocage(txn, m['cours_id']! as int);
        }
      });
}
