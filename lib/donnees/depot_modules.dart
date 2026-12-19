// Accès aux modules d'un cours (table module) pour les écrans : les lister, en créer, renommer, déplacer (US-02, EF-02).
// Aucune suppression (RG-14) ; l'archivage est prévu plus tard (V2-04).
import 'package:sqflite/sqflite.dart';

import 'depot_seances.dart' show resteDuJourDe;
import 'exercices_mot.dart' show sansExerciceImpossible;
import 'echelle_mot.dart' show echelonsDesMots;

import '../configuration.dart' as configuration;
import 'depot_cours.dart' show NomDejaPris, NomVide, seuilDuCours;
import '../regles/progression.dart' show CarteSuivie, Retention, etatApres;

export '../regles/progression.dart' show Retention;
import '../regles/repetition_espacee.dart' show MemoireCarte;
import 'schema.dart' show maintenant;

export 'depot_cours.dart' show NomDejaPris, NomVide;

/// Où en est la préparation d'un module (RG-05, RG-06).
enum EtatPreparation {
  enPreparation('en_preparation'),
  genere('genere'),
  valide('valide');

  const EtatPreparation(this.code);
  final String code;
  static EtatPreparation deCode(String code) => values.firstWhere((e) => e.code == code);
}

/// Où en est l'apprenant dans un module.
enum EtatProgression {
  bloque('bloque'),
  debloque('debloque'),
  maitrise('maitrise'),
  aConsolider('a_consolider');

  const EtatProgression(this.code);
  final String code;
  static EtatProgression deCode(String code) => values.firstWhere((e) => e.code == code);
}

/// Un module, tel que l'affichent les écrans.
class Module {
  const Module({
    required this.id,
    required this.coursId,
    required this.nom,
    required this.rang,
    required this.etatPreparation,
    required this.etatProgression,
    this.nbCartes = 0,
    this.nbCartesGenerees = 0,
    this.nbCartesNouvelles = 0,
    this.cartesDuJour = 0,
    this.nbRessources = 0,
    this.nbSections = 0,
    this.coursDeLangue = false,
    this.documents = false,
    this.nbMots = 0,
    this.nbSujets = 0,
    this.generationEchouee = false,
    this.retention = const Retention(),
    this.bloqueALaMain = false,
    this.seuilDeblocage = configuration.seuilDeblocage,
    this.nbAVerifier = 0,
  });

  /// Cartes encore à vérifier d'un module validé : celles de nouveaux mots (US-51 CA-4) ; « Vérifier » sur la fiche
  /// et « N à vérifier » sur la ligne.
  final int nbAVerifier;

  final int id;
  final int coursId;
  final String nom;

  /// Place dans le cours, à partir de 1.
  final int rang;
  final EtatPreparation etatPreparation;
  final EtatProgression etatProgression;

  /// Cartes à vérifier d'un module généré, cartes acceptées d'un module validé, 0 en préparation.
  final int nbCartes;

  /// Toutes les cartes du module, quelle que soit leur décision (ligne d'un module généré, US-07).
  final int nbCartesGenerees;

  /// Cartes actives jamais révisées d'un module validé.
  final int nbCartesNouvelles;

  /// Cartes du module dans la série du jour de son cours (ligne de module, « N à réviser aujourd'hui », US-11) :
  /// cartes à revoir et nouvelles, le plafond de la série étant partagé entre les modules (RG-25).
  final int cartesDuJour;

  /// Cartes déjà vérifiées d'un module généré (pastille de la ligne, US-07).
  int get nbCartesVerifiees => etatPreparation == EtatPreparation.genere ? nbCartesGenerees - nbCartes : 0;

  /// Ressources du module et sections tirées de ces ressources (ligne d'un module en préparation, US-03 CA-18).
  final int nbRessources;
  final int nbSections;

  /// Module d'un cours de langue : il contient des mots, ou des [documents] (US-97).
  final bool coursDeLangue;
  final bool documents;

  /// Module de mots : sa ligne compte ses mots, ou ses sujets de grammaire s'il n'a pas de mot, à la place de ses
  /// ressources et de ses sections (US-50 CA-10).
  bool get deMots => coursDeLangue && !documents;

  /// Son contenu se change tant qu'il n'a ni mot ni document (US-97 CA-1).
  bool get contenuModifiable => coursDeLangue && modifiable && nbRessources == 0 && nbCartesGenerees == 0;
  final int nbMots;
  final int nbSujets;

  /// La dernière génération du module a échoué et il est resté en préparation (bande rouge de la ligne, US-05).
  final bool generationEchouee;

  /// Rétention du module, sur ses cartes actives (US-17, RG-35) ; non mesurable sans carte active.
  final Retention retention;

  /// Le seuil de déblocage de son cours, en pour cent ; 0 : dès ses cartes acceptées (US-61).
  final int seuilDeblocage;

  /// Le module a atteint le seuil de son cours : le suivant se débloque (RG-39, US-61 CA-4).
  bool get debloqueLeSuivant => retention.atteint(seuilDeblocage);

  /// Bloqué par l'apprenant (US-47) : la règle ne le débloque plus ; ses cartes à revoir restent dans la série.
  final bool bloqueALaMain;

  /// « Débloquer » dans le volet (US-47 CA-1) : un module validé et bloqué, par la règle ou à la main.
  bool get deblocable =>
      etatPreparation == EtatPreparation.valide && !sansCarte && etatProgression == EtatProgression.bloque;

  /// « Bloquer » dans le volet (US-47 CA-2) : un module validé, débloqué, pas encore maîtrisé ni à consolider.
  bool get blocable =>
      etatPreparation == EtatPreparation.valide && !sansCarte && etatProgression == EtatProgression.debloque;

  /// Seul un module en préparation reçoit ou perd des ressources (RG-06). Le nom et la place, eux, changent à tout
  /// moment (US-80, version 2, revient sur RG-05) ; pendant une génération, l'écran les fige (CA-5).
  bool get modifiable => etatPreparation == EtatPreparation.enPreparation;

  /// Sa poignée le déplace (US-80 CA-1) : tout module actif, sauf un module validé et bloqué.
  bool get deplacable => !(etatPreparation == EtatPreparation.valide && etatProgression == EtatProgression.bloque);

  /// Module validé dont toutes les cartes ont été rejetées (US-10 CA-5, RG-23) : il ne bloque pas le suivant.
  bool get sansCarte => etatPreparation == EtatPreparation.valide && nbCartes == 0 && nbCartesGenerees > 0;

  /// Fiabilité des cartes d'un module validé (US-10 CA-4, RG-22) : acceptées sur vérifiées ; null sinon.
  Fiabilite? get fiabilite => etatPreparation == EtatPreparation.valide && nbCartesGenerees > 0
      ? Fiabilite(acceptees: nbCartes, verifiees: nbCartesGenerees)
      : null;
}

/// Fiabilité des cartes (C2, RG-22) : cartes acceptées ÷ cartes vérifiées.
class Fiabilite {
  const Fiabilite({required this.acceptees, required this.verifiees});
  final int acceptees;
  final int verifiees;

  /// Pourcentage arrondi à l'unité.
  int get pourcentage => (acceptees * 100 / verifiees).round();

  /// « 24 sur 28 · 86 % » (US-10 CA-9). Espace insécable devant « % ».
  String get texte => '$acceptees sur $verifiees · $pourcentage\u00a0%';
}

/// Refus : le module est généré ou validé, ses ressources ne changent plus (RG-06).
class ModuleFige implements Exception {
  const ModuleFige();
  @override
  String toString() => 'Ce module est généré ou validé : ses documents ne changent plus.';
}

/// Refus : un module qui a déjà un mot ou un document garde son contenu (US-97 CA-1).
class ContenuFixe implements Exception {
  const ContenuFixe();
  @override
  String toString() => 'Ce module a déjà un contenu : il ne change plus de sorte.';
}

/// Refus : un module validé et bloqué garde sa place (US-80 CA-1).
class ModuleImmobile implements Exception {
  const ModuleImmobile();
  @override
  String toString() => 'Un module bloqué garde sa place.';
}

/// Refus : le module ne peut pas être débloqué (ou bloqué) à la main dans son état (US-47 CA-1, CA-2).
class ChoixManuelImpossible implements Exception {
  const ChoixManuelImpossible(this.voulu);
  final EtatProgression voulu;
  @override
  String toString() => voulu == EtatProgression.debloque
      ? 'Seul un module validé et bloqué se débloque à la main.'
      : 'Seul un module débloqué, pas encore maîtrisé, se bloque à la main.';
}

/// Ce qu'il faut pour annuler un blocage ou un déblocage à la main (US-47 CA-9) : l'état d'avant et la ligne du
/// journal écrite.
class ChoixManuel {
  const ChoixManuel({
    required this.moduleId,
    required this.etat,
    required this.choix,
    required this.dateDeblocage,
    required this.journal,
  });
  final int moduleId;
  final String etat;
  final String? choix;
  final String? dateDeblocage;
  final int journal;
}

/// Ce que montre le bloc « Informations » de la fiche du module (US-03 CA-10) : dates qui existent, cartes.
class InformationsModule {
  const InformationsModule({
    required this.module,
    required this.creation,
    this.deblocage,
    this.validation,
    this.premiereMaitrise,
    this.generation,
  });

  final Module module;

  /// Fin de la génération terminée qui a produit les cartes (« Généré le », US-05).
  final DateTime? generation;
  final DateTime creation;
  final DateTime? deblocage;
  final DateTime? validation;
  final DateTime? premiereMaitrise;
}

class DepotModules {
  /// [horloge] donne l'instant présent, pour la série du jour : l'heure du téléphone, ou une heure fixe en test.
  DepotModules(this._base, {DateTime Function()? horloge}) : _horloge = horloge ?? DateTime.now;

  final Database _base;
  final DateTime Function() _horloge;

  /// La base, pour les autres dépôts qu'ouvrent les écrans des modules (ressources, US-03).
  Database get base => _base;

  /// Le module et ses dates, pour sa fiche.
  Future<InformationsModule> informations(int moduleId) async {
    final module = await _lire(moduleId);
    final l = (await _base.query('module', where: 'module_id = ?', whereArgs: [moduleId])).single;
    DateTime? date(String colonne) => l[colonne] == null ? null : DateTime.parse(l[colonne]! as String);
    return InformationsModule(
      module: module,
      creation: date('date_creation')!,
      deblocage: date('date_deblocage'),
      validation: date('date_validation'),
      premiereMaitrise: date('date_premiere_maitrise'),
      generation: await _finDeGeneration(moduleId),
    );
  }

  Future<DateTime?> _finDeGeneration(int moduleId) async {
    final l = await _base.query(
      'generation',
      columns: ['date_fin'],
      where: "module_id = ? AND issue = 'terminee'",
      whereArgs: [moduleId],
      orderBy: 'generation_id DESC',
      limit: 1,
    );
    return l.isEmpty || l.first['date_fin'] == null ? null : DateTime.parse(l.first['date_fin']! as String);
  }

  /// Les modules non archivés du cours, dans l'ordre, avec leurs nombres de cartes, de ressources et de sections ;
  /// avec [archives], les modules archivés à la place (US-32 CA-6).
  Future<List<Module>> lister(int coursId, {DatabaseExecutor? executeur, bool archives = false}) async {
    final lignes = await (executeur ?? _base).rawQuery(
      '''
      SELECT m.*,
        (SELECT COUNT(*) FROM carte c WHERE c.module_id = m.module_id AND c.decision =
           CASE m.etat_preparation WHEN 'genere' THEN 'a_verifier' WHEN 'valide' THEN 'acceptee' END) AS nb_cartes,
        (SELECT COUNT(*) FROM carte c WHERE c.module_id = m.module_id) AS nb_cartes_generees,
        (SELECT COUNT(*) FROM carte c WHERE c.module_id = m.module_id AND c.decision = 'a_verifier')
          AS nb_a_verifier,
        (SELECT COUNT(*) FROM carte c WHERE c.module_id = m.module_id AND c.decision = 'acceptee'
           AND c.etat_memorisation = 'nouvelle') AS nb_cartes_nouvelles,
        (SELECT COUNT(*) FROM ressource r WHERE r.module_id = m.module_id) AS nb_ressources,
        (SELECT COUNT(*) FROM section s JOIN ressource r USING (ressource_id) WHERE r.module_id = m.module_id)
          AS nb_sections,
        (SELECT COUNT(*) FROM ressource r JOIN type_ressource t USING (type_ressource_id)
           WHERE r.module_id = m.module_id AND t.code = 'mot') AS nb_mots,
        (SELECT COUNT(*) FROM ressource r JOIN type_ressource t USING (type_ressource_id)
           WHERE r.module_id = m.module_id AND t.code = 'sujet') AS nb_sujets,
        (SELECT g.issue FROM generation g WHERE g.module_id = m.module_id ORDER BY g.generation_id DESC LIMIT 1)
          AS derniere_issue
      FROM module m WHERE m.cours_id = ? AND m.archive = ? ORDER BY m.rang''',
      [coursId, archives ? 1 : 0],
    );
    final duJour = (await resteDuJourDe(executeur ?? _base, coursId, _horloge())).parModule;
    final retentions = await retentionsDe(executeur ?? _base, coursId);
    final seuil = await seuilDuCours(executeur ?? _base, coursId);
    // Toutes les colonnes : une base d'avant les cours de langue se lit aussi.
    final cours = await (executeur ?? _base).query('cours', where: 'cours_id = ?', whereArgs: [coursId]);
    final deLangue = cours.firstOrNull?['langue_apprise'] != null;
    return [
      for (final l in lignes)
        Module(
          id: l['module_id'] as int,
          coursId: l['cours_id'] as int,
          nom: l['nom'] as String,
          rang: l['rang'] as int,
          etatPreparation: EtatPreparation.deCode(l['etat_preparation'] as String),
          etatProgression: EtatProgression.deCode(l['etat_progression'] as String),
          nbCartes: l['nb_cartes'] as int,
          nbCartesGenerees: l['nb_cartes_generees'] as int,
          nbCartesNouvelles: l['nb_cartes_nouvelles'] as int,
          cartesDuJour: duJour[l['module_id']] ?? 0,
          nbRessources: l['nb_ressources'] as int,
          nbSections: l['nb_sections'] as int,
          coursDeLangue: deLangue,
          documents: l['contenu'] == 'documents',
          nbMots: l['nb_mots'] as int,
          nbSujets: l['nb_sujets'] as int,
          generationEchouee: l['etat_preparation'] == 'en_preparation' && l['derniere_issue'] == 'echouee',
          retention: retentions[l['module_id']] ?? const Retention(),
          bloqueALaMain: l['choix_manuel'] == 'bloque',
          seuilDeblocage: seuil,
          nbAVerifier: l['etat_preparation'] == 'valide' ? l['nb_a_verifier'] as int : 0,
        ),
    ];
  }

  /// Les modules archivés du cours, dans l'ordre (US-32 CA-6).
  Future<List<Module>> listerArchives(int coursId) => lister(coursId, archives: true);

  /// Archive un module (US-32, RG-14) : il sort de la liste, des séries et de la rétention du cours ; ses cartes et
  /// leur mémoire restent. Une séance ayant eu lieu dans le cours, s'il n'était pas bloqué, le module qui le suit
  /// prend sa place : bloqué, il est débloqué, au journal (CA-5).
  Future<void> archiver(int moduleId) => _base.transaction((txn) async {
    final m = (await txn.query('module', where: 'module_id = ? AND archive = 0', whereArgs: [moduleId])).firstOrNull;
    if (m == null) return;
    final coursId = m['cours_id']! as int;
    await txn.rawUpdate(
      'UPDATE module SET archive = 1, date_archivage = $maintenant, date_modification = $maintenant WHERE module_id = ?',
      [moduleId],
    );
    final seance = await txn.rawQuery('SELECT 1 FROM seance WHERE cours_id = ? LIMIT 1', [coursId]);
    if (seance.isNotEmpty && m['etat_progression'] != EtatProgression.bloque.code) {
      final suivant = (await txn.query(
        'module',
        columns: ['module_id', 'etat_progression', 'choix_manuel'],
        where: 'cours_id = ? AND archive = 0 AND rang > ?',
        whereArgs: [coursId, m['rang']],
        orderBy: 'rang',
        limit: 1,
      )).firstOrNull;
      // Un module bloqué à la main ne prend pas la place (US-47 CA-5).
      if (suivant != null &&
          suivant['etat_progression'] == EtatProgression.bloque.code &&
          suivant['choix_manuel'] != 'bloque') {
        final id = suivant['module_id']! as int;
        final r = (await retentionsDe(txn, coursId))[id] ?? const Retention();
        await txn.rawUpdate(
          "UPDATE module SET etat_progression = 'debloque', date_deblocage = $maintenant, "
          'date_modification = $maintenant WHERE module_id = ?',
          [id],
        );
        await txn.rawInsert(
          'INSERT INTO changement_etat (module_id, seance_id, ancien_etat, nouvel_etat, retention, date_creation) '
          "VALUES (?, NULL, 'bloque', 'debloque', ?, $maintenant)",
          [id, r.mesurable ? r.retenu * 100 / r.total : 0.0],
        );
      }
    }
    await ajusterDeblocage(txn, coursId);
  });

  /// « Débloquer » (US-47 CA-1) : un module validé et bloqué, par la règle ou à la main, est débloqué aussitôt, et
  /// le reste ; le journal le note fait à la main, hors séance (CA-8). Rend de quoi l'annuler (CA-9).
  Future<ChoixManuel> debloquerALaMain(int moduleId) => _choisir(moduleId, EtatProgression.debloque);

  /// « Bloquer » (US-47 CA-2) : un module débloqué, pas encore maîtrisé, est bloqué ; la règle ne le débloque plus
  /// (CA-5) ; ses cartes à revoir restent dans la série du jour (CA-4). Rend de quoi l'annuler (CA-9).
  Future<ChoixManuel> bloquerALaMain(int moduleId) => _choisir(moduleId, EtatProgression.bloque);

  Future<ChoixManuel> _choisir(int moduleId, EtatProgression voulu) => _base.transaction((txn) async {
    final m = (await lister(
      (await txn.query(
            'module',
            columns: ['cours_id'],
            where: 'module_id = ?',
            whereArgs: [moduleId],
          )).single['cours_id']!
          as int,
      executeur: txn,
    )).where((m) => m.id == moduleId).firstOrNull;
    final permis = voulu == EtatProgression.debloque ? m?.deblocable : m?.blocable;
    if (m == null || permis != true) throw ChoixManuelImpossible(voulu);
    final avant = (await txn.query('module', where: 'module_id = ?', whereArgs: [moduleId])).single;
    final date = _horloge().toUtc().toIso8601String();
    await txn.rawUpdate(
      'UPDATE module SET etat_progression = ?, choix_manuel = ?, date_deblocage = ?, date_modification = ? '
      'WHERE module_id = ?',
      [voulu.code, voulu.code, voulu == EtatProgression.debloque ? date : null, date, moduleId],
    );
    final r = m.retention;
    final journal = await txn.insert('changement_etat', {
      'module_id': moduleId,
      'ancien_etat': avant['etat_progression'],
      'nouvel_etat': voulu.code,
      'retention': r.mesurable ? r.retenu * 100 / r.total : 0.0,
      'a_la_main': 1,
      'date_creation': date,
    });
    return ChoixManuel(
      moduleId: moduleId,
      etat: avant['etat_progression']! as String,
      choix: avant['choix_manuel'] as String?,
      dateDeblocage: avant['date_deblocage'] as String?,
      journal: journal,
    );
  });

  /// « Annuler » (US-47 CA-9) : le module revient à son état d'avant le choix, et la ligne du journal est effacée.
  Future<void> annulerChoix(ChoixManuel choix) => _base.transaction((txn) async {
    await txn.rawUpdate(
      'UPDATE module SET etat_progression = ?, choix_manuel = ?, date_deblocage = ?, date_modification = $maintenant '
      'WHERE module_id = ?',
      [choix.etat, choix.choix, choix.dateDeblocage, choix.moduleId],
    );
    await txn.delete('changement_etat', where: 'changement_etat_id = ?', whereArgs: [choix.journal]);
  });

  /// Réactive un module archivé (US-32 CA-7) : il reprend sa place (son rang, que les autres ont contourné), avec ses
  /// cartes et leur mémoire ; aucun déblocage n'est retiré.
  Future<void> reactiver(int moduleId) => _base.transaction((txn) async {
    await txn.rawUpdate(
      'UPDATE module SET archive = 0, date_archivage = NULL, date_modification = $maintenant WHERE module_id = ?',
      [moduleId],
    );
    final cours = await txn.query('module', columns: ['cours_id'], where: 'module_id = ?', whereArgs: [moduleId]);
    await ajusterDeblocage(txn, cours.single['cours_id']! as int);
  });

  /// Crée un module à la fin du cours, « en préparation ». Le nom est obligatoire et unique dans le cours,
  /// aux majuscules et aux espaces près.
  Future<Module> creer({required int coursId, required String nom, bool documents = false}) async {
    final propre = await _nomLibre(coursId, nom);
    final id = await _base.transaction((txn) async {
      final dernier = await txn.rawQuery('SELECT MAX(rang) AS r FROM module WHERE cours_id = ?', [coursId]);
      final rang = ((dernier.single['r'] as int?) ?? 0) + 1;
      final id = await txn.insert('module', {
        'cours_id': coursId,
        'nom': propre,
        'rang': rang,
        if (documents) 'contenu': 'documents',
      });
      await ajusterDeblocage(txn, coursId);
      return id;
    });
    return (await lister(coursId)).firstWhere((m) => m.id == id);
  }

  /// Renomme un module, quel que soit son état (US-80 CA-4) : son nom n'entre pas dans les cartes.
  Future<void> renommer(int moduleId, String nom) async {
    final module = await _lire(moduleId);
    final propre = await _nomLibre(module.coursId, nom, sauf: moduleId);
    await _base.rawUpdate('UPDATE module SET nom = ?, date_modification = $maintenant WHERE module_id = ?', [
      propre,
      moduleId,
    ]);
  }

  /// Change ce que contient un module encore vide d'un cours de langue (US-97 CA-1) : des mots, ou des [documents]. Leurs
  /// types de cartes ne sont pas les mêmes : ceux déjà choisis sont oubliés.
  Future<void> reglerContenu(int moduleId, {required bool documents}) async {
    if (!(await _lire(moduleId)).contenuModifiable) throw const ContenuFixe();
    await _base.rawUpdate(
      'UPDATE module SET contenu = ?, types_carte = NULL, date_modification = $maintenant WHERE module_id = ?',
      [documents ? 'documents' : null, moduleId],
    );
  }

  /// Place un module à la position [place] (0 = premier) parmi les modules actifs du cours (US-80 CA-1). Un module
  /// débloqué le reste : le nouvel ordre ne vaut que pour les déblocages à venir (CA-2).
  Future<void> deplacer(int moduleId, int place) async {
    final module = await _lire(moduleId);
    if (!module.deplacable) throw const ModuleImmobile();
    await _base.transaction((txn) async {
      final liste = await lister(module.coursId, executeur: txn);
      final ordre = [...liste]..removeWhere((m) => m.id == moduleId);
      ordre.insert(place.clamp(0, ordre.length), module);
      // Les modules actifs se répartissent les rangs qu'ils occupent déjà : un module archivé garde le sien, pour
      // reprendre sa place une fois réactivé (US-32 CA-7). Rangs uniques dans un cours : on passe par des rangs
      // négatifs pour éviter les collisions.
      final rangs = [for (final m in liste) m.rang]..sort();
      for (final (i, m) in ordre.indexed) {
        await txn.update('module', {'rang': -(i + 1)}, where: 'module_id = ?', whereArgs: [m.id]);
      }
      for (final (i, m) in ordre.indexed) {
        final date = m.rang != rangs[i] ? ', date_modification = $maintenant' : '';
        await txn.rawUpdate('UPDATE module SET rang = ?$date WHERE module_id = ?', [rangs[i], m.id]);
      }
      await ajusterDeblocage(txn, module.coursId);
    });
  }

  Future<String> _nomLibre(int coursId, String nom, {int? sauf}) async {
    final propre = nom.trim();
    if (propre.isEmpty) throw const NomVide();
    final autres = await _base.query(
      'module',
      columns: ['nom', 'archive'],
      where: 'cours_id = ? AND module_id != ?',
      whereArgs: [coursId, sauf ?? -1],
    );
    for (final l in autres) {
      // Un module archivé garde son nom : le refus invite à le réactiver (US-32 CA-8).
      if ((l['nom'] as String).trim().toLowerCase() == propre.toLowerCase()) {
        throw NomDejaPris(propre, archive: l['archive'] == 1);
      }
    }
    return propre;
  }

  Future<Module> _lire(int moduleId) async {
    final ligne = await _base.query('module', columns: ['cours_id'], where: 'module_id = ?', whereArgs: [moduleId]);
    final coursId = ligne.single['cours_id'] as int;
    return (await lister(coursId)).firstWhere((m) => m.id == moduleId);
  }
}

/// Déblocage et progression des modules du cours [coursId], à rappeler après chaque changement qui peut les
/// toucher : carte notée (US-17 CA-3, RG-36), module créé, déplacé, rangé ou validé (CA-12).
///
/// Avant toute séance dans le cours (US-02 CA-2), le premier module validé est débloqué et les autres sont bloqués.
/// Un module qui n'est pas validé, ou validé « sans carte », ne compte pas : il reste bloqué et le suivant prend sa
/// place (US-80 CA-3, US-10 CA-5, RG-23). Un module débloqué le reste (US-80 CA-2).
///
/// Ensuite, la progression décide ([_progresser]). [seanceId] est la séance pendant laquelle un changement a lieu,
/// gardée dans le journal (CA-8) ; [quand] en donne l'heure (l'horloge du dépôt), l'heure réelle à défaut.
Future<void> ajusterDeblocage(DatabaseExecutor txn, int coursId, {int? seanceId, DateTime? quand}) async {
  final liste = await txn.rawQuery(
    '''
    SELECT module_id, etat_progression, choix_manuel, etat_preparation = 'valide' AS valide,
      etat_preparation = 'valide' AND EXISTS (SELECT 1 FROM carte c WHERE c.module_id = m.module_id)
        AND NOT EXISTS (SELECT 1 FROM carte c WHERE c.module_id = m.module_id AND c.decision = 'acceptee')
        AS sans_carte
    FROM module m WHERE cours_id = ? AND archive = 0 ORDER BY rang''',
    [coursId],
  );
  final seuil = await seuilDuCours(txn, coursId);
  final seances = await txn.rawQuery('SELECT 1 FROM seance WHERE cours_id = ? LIMIT 1', [coursId]);
  if (seances.isNotEmpty) return _progresser(txn, coursId, liste, seuil, seanceId, quand);
  bool compte(Map<String, Object?> m) => m['valide'] == 1 && m['sans_carte'] == 0;
  final premier = liste.indexWhere(compte);
  // « Dès ses cartes acceptées » (US-61) : avant toute séance, un module suit le précédent s'il est débloqué et a des
  // cartes acceptées ; sinon, seul le premier est débloqué (US-02 CA-2).
  final retentions = seuil == 0 ? await retentionsDe(txn, coursId) : const <int, Retention>{};
  EtatProgression? precedent;
  int? idPrecedent;
  for (final (i, m) in liste.indexed) {
    final suit = seuil == 0 && precedent == EtatProgression.debloque && (retentions[idPrecedent]?.atteint(0) ?? false);
    // Le choix de l'apprenant passe avant la règle (US-47 CA-5).
    final voulu = switch (m['choix_manuel']) {
      'bloque' => EtatProgression.bloque,
      'debloque' => EtatProgression.debloque,
      _ when compte(m) && m['etat_progression'] == EtatProgression.debloque.code => EtatProgression.debloque,
      _ when m['valide'] == 0 => EtatProgression.bloque,
      _ => i == premier || suit ? EtatProgression.debloque : EtatProgression.bloque,
    };
    if (compte(m)) (precedent, idPrecedent) = (voulu, m['module_id'] as int?);
    if (m['etat_progression'] == voulu.code) continue;
    await txn.rawUpdate(
      'UPDATE module SET etat_progression = ?, date_deblocage = ${voulu == EtatProgression.debloque ? maintenant : 'NULL'}, '
      'date_modification = $maintenant WHERE module_id = ?',
      [voulu.code, m['module_id']],
    );
  }
}

/// Progression, une fois une séance commencée dans le cours (US-17) : dans l'ordre, un module bloqué dont le
/// précédent est débloqué et à 50 % de rétention ou plus est débloqué, définitivement (RG-39, CA-4, CA-12) ; puis
/// chaque module révisable prend l'état que donne sa rétention (maîtrisé, à consolider : RG-37, RG-38). Un module
/// « sans carte » ou pas encore validé est sauté : celui qui le suit prend sa place (RG-23, CA-7, US-80 CA-3).
/// Chaque changement va au journal (CA-8).
/// Un module bloqué à la main n'est jamais débloqué par la règle (US-47 CA-5).
Future<void> _progresser(
  DatabaseExecutor txn,
  int coursId,
  List<Map<String, Object?>> liste,
  int seuil,
  int? seanceId,
  DateTime? quand,
) async {
  final retentions = await retentionsDe(txn, coursId);
  Retention de(int? id) => retentions[id] ?? const Retention();
  final date = quand == null ? maintenant : "'${quand.toUtc().toIso8601String()}'";
  Future<void> changer(int moduleId, EtatProgression ancien, EtatProgression nouvel) async {
    final r = de(moduleId);
    await txn.rawUpdate(
      'UPDATE module SET etat_progression = ?, date_modification = $date'
      '${nouvel == EtatProgression.debloque ? ', date_deblocage = $date' : ''}'
      '${nouvel == EtatProgression.maitrise ? ', date_premiere_maitrise = COALESCE(date_premiere_maitrise, $date)' : ''}'
      ' WHERE module_id = ?',
      [nouvel.code, moduleId],
    );
    await txn.rawInsert(
      'INSERT INTO changement_etat (module_id, seance_id, ancien_etat, nouvel_etat, retention, date_creation) '
      'VALUES (?, ?, ?, ?, ?, $date)',
      [moduleId, seanceId, ancien.code, nouvel.code, r.mesurable ? r.retenu * 100 / r.total : 0.0],
    );
  }

  EtatProgression? precedent;
  int? idPrecedent;
  for (final m in liste) {
    if (m['sans_carte'] == 1 || m['valide'] == 0) continue;
    final id = m['module_id']! as int;
    var etat = EtatProgression.deCode(m['etat_progression']! as String);
    if (etat == EtatProgression.bloque &&
        m['choix_manuel'] != 'bloque' &&
        precedent != null &&
        precedent != EtatProgression.bloque &&
        de(idPrecedent).atteint(seuil)) {
      await changer(id, etat, EtatProgression.debloque);
      etat = EtatProgression.debloque;
    }
    final apres = etatApres(etat, de(id));
    if (apres != etat) {
      await changer(id, etat, apres);
      etat = apres;
    }
    precedent = etat;
    idPrecedent = id;
  }
}

/// La rétention de chaque module non archivé du cours [coursId] (RG-35), calculée sur ses cartes actives
/// (acceptées), par identifiant de module. Un module sans carte active n'y figure pas.
Future<Map<int, Retention>> retentionsDe(DatabaseExecutor base, int coursId) async {
  final lignes = await base.rawQuery(
    '''
    SELECT c.carte_id, c.module_id, t.poids, c.etat_memorisation, c.date_echeance, c.date_revision, c.stabilite, c.difficulte,
      c.etape
    FROM carte c JOIN type_carte t USING (type_carte_id) JOIN module m USING (module_id)
    WHERE m.cours_id = ? AND m.archive = 0 AND c.decision = 'acceptee' $sansExerciceImpossible''',
    [coursId],
  );
  final echelons = await echelonsDesMots(base, coursId: coursId);
  final parModule = <int, List<CarteSuivie>>{};
  for (final l in lignes) {
    (parModule[l['module_id']! as int] ??= []).add(
      CarteSuivie(
        poids: l['poids']! as int,
        memoire: MemoireCarte.deLigne(l),
        acquise: echelons[l['carte_id']]?.acquise ?? false,
      ),
    );
  }
  return {for (final e in parModule.entries) e.key: Retention.de(e.value)};
}

/// Un module maîtrisé qui reçoit au moins une carte acceptée encore jamais vue (carte écrite à la main, mot) redevient
/// débloqué (T-17 CA-5) : il n'est plus « fini ». Le journal le note hors séance, sans annonce (US-47 CA-8) ; le module
/// suivant reste débloqué (RG-39). Rend vrai si le module a changé d'état. À appeler après chaque apport accepté.
Future<bool> rouvrirApresApport(DatabaseExecutor txn, int moduleId, {DateTime? quand}) async {
  final m = (await txn.rawQuery(
    '''
    SELECT m.cours_id FROM module m
    WHERE m.module_id = ? AND m.etat_progression = 'maitrise'
      AND EXISTS (SELECT 1 FROM carte c WHERE c.module_id = m.module_id AND c.decision = 'acceptee'
                    AND c.etat_memorisation = 'nouvelle')''',
    [moduleId],
  )).firstOrNull;
  if (m == null) return false;
  final date = (quand ?? DateTime.now()).toUtc().toIso8601String();
  final r = (await retentionsDe(txn, m['cours_id']! as int))[moduleId] ?? const Retention();
  await txn.rawUpdate("UPDATE module SET etat_progression = 'debloque', date_modification = ? WHERE module_id = ?", [
    date,
    moduleId,
  ]);
  await txn.insert('changement_etat', {
    'module_id': moduleId,
    'ancien_etat': 'maitrise',
    'nouvel_etat': 'debloque',
    'retention': r.mesurable ? r.retenu * 100 / r.total : 0.0,
    'date_creation': date,
  });
  return true;
}
