// Accès aux séances : la série du jour d'un cours et ce que la carte du jour de l'accueil en dit (US-11, EF-14) ;
// la séance elle-même et l'enregistrement des réponses : QCM (US-12, EF-15) et question ouverte (US-13, EF-16).
// La séance du jour enregistre sa série au lancement : la pause, la reprise et la fin de séance (US-15).
import 'dart:convert';
import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../configuration.dart' show essaiExercices, grammaireParJour;
import '../regles/flammes.dart';
import '../regles/repetition_espacee.dart';
import '../regles/serie_du_jour.dart';
import 'depot_cours.dart' show rythmeDuJourDuCours;
import 'depot_modules.dart' show EtatProgression, ajusterDeblocage;
import 'depot_parametres.dart' show ReglageVoix, reglageVoixDe;
import 'depot_verification.dart' show SectionOrigine;
import 'exercices_mot.dart' show sansExerciceImpossible;
import '../regles/exercices_mot.dart' show etiquettesMelangees, trou;
import 'echelle_mot.dart';
import 'valeurs_depart.dart' show exercicesDocuments;

export '../regles/serie_du_jour.dart' show CarteCandidate, SerieDuJour;
export 'depot_verification.dart' show SectionOrigine;

/// La prochaine révision prévue d'un cours à jour : son jour (date locale) et son nombre de cartes (US-11 CA-6).
class ProchaineRevision {
  const ProchaineRevision({required this.jour, required this.nbCartes});
  final DateTime jour;
  final int nbCartes;
}

/// Une carte telle que la séance l'affiche : la carte de la vérification, sans les décisions (US-12 CA-6).
class CarteDeSeance {
  const CarteDeSeance({
    required this.id,
    required this.question,
    required this.qcm,
    this.type = '',
    this.phrase,
    this.autresReponses = const [],
    this.indice,
    this.deDocument = false,
    this.sujet,
    this.module = '',
    this.reponse = '',
    this.propositions = const [],
    this.palier = 'simple',
    this.eclaircissement = '',
    this.section,
    this.approfondissement,
  });

  final int id;
  final String question;
  final bool qcm;

  /// Le code du type de carte (`type_carte`), pour savoir ce que « Écouter » lit (US-52).
  final String type;

  /// La phrase à compléter, son mot remplacé par `___` (US-53) ; null pour un autre type.
  final String? phrase;

  /// Les autres réponses admises d'une phrase à compléter (US-56 CA-3).
  final List<String> autresReponses;

  /// Le sens, dans votre langue, de ce qui manque dans la phrase (US-97 CA-3) ; null pour une autre carte.
  final String? indice;

  /// La carte vient d'un module de documents d'un cours de langue (US-97).
  final bool deDocument;

  /// Le sujet de grammaire de la carte (US-56) ; null pour une autre carte.
  final String? sujet;

  /// La réponse se tape : phrase à trous ou dictée (US-53), phrase à compléter (US-56).
  bool get saisie => type == 'phrase_a_trous' || aCompleter || dictee;
  bool get aCompleter => type == 'phrase_a_completer';
  bool get dictee => type == 'dictee';

  /// L'exercice d'une carte sans traduction (US-97 CA-4) : sa question est la phrase elle-même, à ne pas montrer.
  bool get sansTraduction => question == reponse && (dictee || aReconstruire || aVoixHaute);

  /// La phrase se lit à voix haute (US-65).
  bool get aVoixHaute => type == 'lecture';

  /// Les mots d'une phrase à remettre dans l'ordre (US-54).
  bool get aReconstruire => type == 'phrase_a_reconstruire';

  /// La phrase entière d'un exercice, celle que la voix lit.
  String get texteComplet => phraseSansIndice?.replaceFirst(trou, reponse) ?? reponse;

  /// La phrase sans le verbe entre parenthèses d'une phrase à compléter : celle de la correction.
  String? get phraseSansIndice => phrase?.replaceFirst(_indice, trou);

  /// Une question ouverte, que l'apprenant note lui-même.
  bool get ouverte => !qcm && !saisie && !aReconstruire && !aVoixHaute;

  /// Le nom du module de la carte, pour la ligne de contexte (US-12 CA-9).
  final String module;
  final String reponse;

  /// Les quatre propositions d'un QCM, dont la réponse, ou les étiquettes mélangées d'une phrase à reconstruire
  /// ([melangee]) ; vide pour un autre type.
  final List<String> propositions;

  /// Le palier affiché : le palier corrigé s'il existe, sinon le palier proposé (RG-47).
  final String palier;
  final String eclaircissement;
  final SectionOrigine? section;

  /// L'approfondissement demandé au service d'IA (US-48) ; null tant qu'il n'y en a pas.
  final String? approfondissement;

  /// La même carte, ses propositions dans un ordre tiré au [hasard] (US-12 CA-10) : l'IA met presque toujours la
  /// bonne réponse en premier (17 fois sur 17 aux essais de T-09), et un ordre fixe s'apprendrait à la place de la
  /// réponse. Une question ouverte reste telle quelle.
  CarteDeSeance melangee(Random hasard) => !qcm && !aReconstruire
      ? this
      : CarteDeSeance(
          id: id,
          question: question,
          qcm: qcm,
          type: type,
          phrase: phrase,
          deDocument: deDocument,
          module: module,
          reponse: reponse,
          propositions: aReconstruire ? etiquettesMelangees(reponse, hasard) : ([...propositions]..shuffle(hasard)),
          palier: palier,
          eclaircissement: eclaircissement,
          section: section,
          approfondissement: approfondissement,
        );
}

/// Le verbe à l'infinitif qui suit le trou : « ___ (live) ».
final _indice = RegExp(trou + r'\s*\([^)]*\)');

/// La séance du jour d'un cours, en cours ou terminée (US-15) : sa série, enregistrée au lancement, et ce qui en a
/// déjà été noté. « Reprendre » continue cette séance à la première carte non notée (CA-6).
class SeanceOuverte {
  const SeanceOuverte({
    required this.id,
    required this.serie,
    required this.resultats,
    required this.restantes,
    required this.terminee,
    required this.duree,
    this.derniereActivite,
    this.changements = const [],
  });

  final int id;

  /// Les identifiants des cartes de la série, dans l'ordre de la séance (RG-26).
  final List<int> serie;

  /// Le résultat de chaque carte notée, dans l'ordre : juste (true) ou fausse (false).
  final List<bool> resultats;

  /// Les cartes pas encore notées, avec leur part à revoir et nouvelles (US-15 CA-8).
  final SerieDuJour restantes;
  final bool terminee;

  /// Somme des durées des cartes notées, pauses exclues (RG-32).
  final Duration duree;

  /// La dernière carte notée, en temps universel : « Arrêtée à 8 h 12 » (cas A5 de la maquette de l'accueil).
  final DateTime? derniereActivite;

  /// Les modules dont l'état a changé pendant la séance, dans l'ordre d'arrivée, chacun avec son état de fin de
  /// séance (US-16 CA-2, CA-4).
  final List<ChangementEtat> changements;

  int get justes => resultats.where((r) => r).length;
}

/// Ce qu'une réponse a donné : juste ou fausse, et la prochaine révision prévue par FSRS (RG-29).
/// Une séance passée dans le fil des séances (US-26) : un jour et un cours. Deux séances du même jour sur le même
/// cours n'en font qu'une (CA-4, RG-33).
class SeanceDuFil {
  const SeanceDuFil({
    required this.jour,
    required this.coursId,
    required this.cours,
    required this.resultats,
    this.debut,
    this.duree = Duration.zero,
  });

  /// Le jour de la séance, en date locale (minuit).
  final DateTime jour;
  final int coursId;
  final String cours;

  /// Le résultat de chaque carte révisée, dans l'ordre : juste (true) ou fausse (false).
  final List<bool> resultats;

  /// Le début de la première séance du jour sur le cours, en heure locale (US-88 CA-1, CA-3) ; null si inconnu.
  final DateTime? debut;

  /// Le temps passé : la somme des temps de réponse, sans les pauses (US-88 CA-2, CA-3).
  final Duration duree;

  int get justes => resultats.where((r) => r).length;
  int get revisees => resultats.length;
}

/// L'heure et le temps passé d'une séance passée (US-88).
typedef HoraireSeance = ({DateTime? debut, Duration duree});

/// Une carte d'une séance passée, telle qu'elle a été notée (US-31) : son rang dans la séance, la carte entière, la
/// note et, pour un QCM, la réponse choisie.
class CarteRevue {
  const CarteRevue({required this.rang, required this.carte, required this.note, this.choix, this.explication});

  /// 1 pour la première carte notée de la séance.
  final int rang;
  final CarteDeSeance carte;
  final Note note;

  /// La proposition choisie (QCM) ; null pour une question ouverte.
  final String? choix;

  /// L'explication de la réponse fausse, demandée ce jour-là au service d'IA (US-68 CA-4) ; null sinon.
  final String? explication;

  /// « À revoir » (★, ou un QCM faux) compte faux ; les autres notes, juste (US-13 CA-7).
  bool get juste => note != Note.aRevoir;

  /// Le niveau donné à une question ouverte, de 1 (★, « Non acquis ») à 4 (★★★★) (RG-28).
  int get etoiles => note.index + 1;
}

class Verdict {
  const Verdict({required this.juste, required this.echeance, this.changements = const []});
  final bool juste;
  final DateTime echeance;

  /// Les changements d'état de modules que la carte notée a provoqués, dans l'ordre (US-20 CA-1, CA-2).
  final List<ChangementEtat> changements;
}

/// Un module qui a changé d'état : débloqué, maîtrisé ou à consolider (US-20, US-16).
class ChangementEtat {
  const ChangementEtat({required this.module, required this.etat});

  /// Le nom du module.
  final String module;

  /// Son nouvel état.
  final EtatProgression etat;

  /// « Logistic regression débloqué », la même phrase dans la séance et sur la carte du jour (maquette, cas SA1, JA1).
  String get phrase =>
      '$module ${switch (etat) {
        EtatProgression.bloque => 'bloqué',
        EtatProgression.debloque => 'débloqué',
        EtatProgression.maitrise => 'maîtrisé',
        EtatProgression.aConsolider => 'à consolider',
      }}';

  /// Un progrès, que salue le feu d'artifice (US-20 CA-4) ; « à consolider » n'en est pas un.
  bool get progres => etat == EtatProgression.debloque || etat == EtatProgression.maitrise;
}

/// Les cartes actives des modules validés et débloqués du cours (RG-25), avec le rang de leur module. D'un module
/// bloqué, seules les cartes déjà vues restent : celles d'un module bloqué à la main, qui continuent de revenir
/// (US-47 CA-4) ; un module bloqué par la règle n'en a pas, le déblocage étant définitif.
const _cartesActives = '''
  SELECT c.carte_id, c.module_id, c.ressource_id, c.generation_id, c.etat_memorisation, c.date_echeance, c.date_revision,
    m.rang
  FROM carte c JOIN module m ON m.module_id = c.module_id
  WHERE m.cours_id = ? AND m.archive = 0 AND m.etat_preparation = 'valide'
    AND (m.etat_progression <> 'bloque' OR c.etat_memorisation <> 'nouvelle')
    AND c.decision = 'acceptee' ''';

/// Les mêmes, dans un cours de langue, sans les cartes d'un mot qui ne sont pas actives (US-59, US-74). Avec
/// [maintenant], un mot dont une carte a été révisée aujourd'hui n'en donne pas d'autre (US-59 CA-2), et un mot n'en
/// donne qu'une : la carte à revoir la plus en retard, sinon une carte nouvelle tirée au hasard, la même toute la
/// journée (US-74 CA-3).
Future<List<Map<String, Object?>>> _lireActives(DatabaseExecutor base, int coursId, {DateTime? maintenant}) async {
  final lignes = await _uneParPhrase(
    base,
    coursId,
    await base.rawQuery('$_cartesActives $sansExerciceImpossible', [coursId]),
    maintenant: maintenant,
  );
  final echelons = await echelonsDesMots(base, coursId: coursId);
  if (echelons.isEmpty) return lignes;
  final motsDuJour = {
    if (maintenant != null && !essaiExercices)
      for (final l in lignes)
        if (echelons.containsKey(l['carte_id']) && revueAujourdhui(_date(l['date_revision']), maintenant))
          l['ressource_id'],
  };
  final actives = [
    for (final l in lignes)
      if (echelons[l['carte_id']] case final e when e == null || (e.active && !motsDuJour.contains(l['ressource_id'])))
        l,
  ];
  if (maintenant == null) return actives;
  final parMot = <Object?, List<Map<String, Object?>>>{};
  for (final l in actives) {
    if (echelons.containsKey(l['carte_id'])) (parMot[l['ressource_id']] ??= []).add(l);
  }
  final ecartees = <Object?>{
    for (final cartes in parMot.values)
      if (cartes.length > 1)
        if (_carteDuJour(cartes, maintenant) case final garde)
          for (final l in cartes)
            if (l != garde) l['carte_id'],
  };
  return [
    for (final l in actives)
      if (!ecartees.contains(l['carte_id'])) l,
  ];
}

/// Les cartes tirées d'un cours écrit et les exercices de leur phrase (US-97 CA-4) : un exercice attend que sa carte ait
/// été vue, la dictée donnerait sinon la réponse de la phrase à trous ; avec [maintenant], une seule carte par phrase et
/// par jour, comme pour un mot. Les autres cartes passent telles quelles.
Future<List<Map<String, Object?>>> _uneParPhrase(
  DatabaseExecutor base,
  int coursId,
  List<Map<String, Object?>> lignes, {
  DateTime? maintenant,
}) async {
  // Les modules lus en entier : une base d'avant la version 43 (tests) n'a pas la colonne.
  final documents = [
    for (final m in await base.query('module', where: 'cours_id = ?', whereArgs: [coursId]))
      if (m['contenu'] == 'documents') m['module_id'],
  ];
  if (documents.isEmpty) return lignes;
  // La phrase de chaque carte et de chaque exercice ; [exercices] : ceux qui ont leur carte dans le module.
  final phrases = <Object?, (Object?, Object?)>{};
  final exercices = <Object?, (Object?, Object?)>{};
  for (final l in await base.rawQuery('''
    SELECT c.carte_id, c.module_id, c.phrase_exemple, c.reponse FROM carte c JOIN type_carte t USING (type_carte_id)
    WHERE c.module_id IN (${documents.join(', ')}) AND c.decision = 'acceptee'
      AND (c.phrase_exemple IS NOT NULL OR t.code IN (${exercicesDocuments.map((c) => "'$c'").join(', ')}))''')) {
    final phrase = l['phrase_exemple'];
    (phrase == null ? exercices : phrases)[l['carte_id']] = (l['module_id'], phrase ?? l['reponse']);
  }
  final connues = {...phrases.values};
  exercices.removeWhere((_, p) => !connues.contains(p));
  final vues = {
    for (final l in lignes)
      if (l['etat_memorisation'] != 'nouvelle') ?phrases[l['carte_id']],
  };
  final gardees = [
    for (final l in lignes)
      if (l['etat_memorisation'] != 'nouvelle' ||
          switch (exercices[l['carte_id']]) {
            null => true,
            final p => vues.contains(p),
          })
        l,
  ];
  if (maintenant == null) return gardees;
  final parPhrase = <Object, List<Map<String, Object?>>>{};
  for (final l in gardees) {
    if (phrases[l['carte_id']] ?? exercices[l['carte_id']] case final p?) (parPhrase[p] ??= []).add(l);
  }
  final ecartees = <Object?>{};
  for (final cartes in parPhrase.values) {
    if (cartes.length < 2) continue;
    final garde = cartes.any((l) => revueAujourdhui(_date(l['date_revision']), maintenant))
        ? null
        : _carteDuJour(cartes, maintenant);
    ecartees.addAll([
      for (final l in cartes)
        if (l != garde) l['carte_id'],
    ]);
  }
  return [
    for (final l in gardees)
      if (!ecartees.contains(l['carte_id'])) l,
  ];
}

/// La carte du jour d'un mot qui en a plusieurs d'actives (US-74 CA-3) : la carte à revoir la plus en retard ; sinon
/// une carte nouvelle, tirée au hasard d'après le mot et le jour, pour que la série ne change pas dans la journée ;
/// sinon aucune (elles ne sont pas dues).
Map<String, Object?>? _carteDuJour(List<Map<String, Object?>> cartes, DateTime maintenant) {
  final dues = [
    for (final l in cartes)
      if (l['etat_memorisation'] != 'nouvelle')
        if (_date(l['date_echeance']) case final e? when aRevoirAujourdhui(e, maintenant)) (l, e),
  ]..sort((a, b) => a.$2 != b.$2 ? a.$2.compareTo(b.$2) : (a.$1['carte_id']! as int) - (b.$1['carte_id']! as int));
  if (dues.isNotEmpty) return dues.first.$1;
  final nouvelles = [
    for (final l in cartes)
      if (l['etat_memorisation'] == 'nouvelle' || l['date_echeance'] == null) l,
  ]..sort((a, b) => (a['carte_id']! as int) - (b['carte_id']! as int));
  if (nouvelles.isEmpty) return null;
  final jour = debutDuJour(maintenant);
  final graine =
      ((cartes.first['ressource_id'] as int?) ?? 0) * 40009 +
      DateTime.utc(jour.year, jour.month, jour.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  return nouvelles[Random(graine).nextInt(nouvelles.length)];
}

DateTime? _date(Object? texte) => texte == null ? null : DateTime.parse(texte as String);

/// Compose la série du jour du cours [coursId] à l'instant [maintenant] (RG-25) : les cartes à revoir, de la plus
/// en retard à la plus récente, puis les cartes nouvelles à tour de rôle entre les modules, dans leur ordre et celui
/// de la génération (US-47 CA-6) ; d'un mot, la seule carte de son échelon (US-59). Une carte
/// déjà révisée aujourd'hui n'y revient pas avant demain (décision du 29/11/2026). [enPlus] : la série d'une séance
/// de plus, sans plafond de cartes nouvelles autre que les 20 cartes (US-43 CA-2). Un cours de langue a son rythme
/// (US-58 CA-2, CA-3).
Future<SerieDuJour> serieDuJourDe(
  DatabaseExecutor base,
  int coursId,
  DateTime maintenant, {
  bool enPlus = false,
}) async {
  final lignes = await _lireActives(base, coursId, maintenant: maintenant);
  final aRevoir = <CarteCandidate>[];
  final nouvelles = <(CarteCandidate, int)>[];
  // L'ajout de chaque carte nouvelle : sa génération, puis son mot (US-81 CA-4).
  final ajout = <int, (int, int)>{};
  for (final l in lignes) {
    if (revueAujourdhui(_date(l['date_revision']), maintenant)) continue;
    final id = l['carte_id']! as int;
    final moduleId = l['module_id']! as int;
    final echeance = _date(l['date_echeance']);
    if (l['etat_memorisation'] == 'nouvelle' || echeance == null) {
      nouvelles.add((CarteCandidate(id: id, moduleId: moduleId), l['rang']! as int));
      ajout[id] = (
        (l['generation_id'] as int?) ?? 0,
        (l['ressource_id'] as int?) ?? 0,
      ); // sans mot : à la main, reçue (US-86)
    } else if (aRevoirAujourdhui(echeance, maintenant)) {
      aRevoir.add(CarteCandidate(id: id, moduleId: moduleId, echeance: echeance));
    }
  }
  aRevoir.sort((a, b) {
    final parDate = a.echeance!.compareTo(b.echeance!);
    return parDate != 0 ? parDate : a.id.compareTo(b.id);
  });
  nouvelles.sort((a, b) => a.$2 != b.$2 ? a.$2.compareTo(b.$2) : a.$1.id.compareTo(b.$1.id));
  // À tour de rôle entre les modules débloqués (US-47 CA-6).
  final rythme = await rythmeDuJourDuCours(base, coursId);
  if (rythme == null) {
    return composerSerie(aRevoir: aRevoir, nouvelles: aTourDeRole([for (final c in nouvelles) c.$1]), enPlus: enPlus);
  }
  // Un mot déjà commencé : sa carte nouvelle est un échelon suivant, qui passe avant les mots nouveaux (US-58, US-81).
  final commencees = {
    for (final l in await base.rawQuery(
      """
      SELECT c.carte_id FROM carte c JOIN module m USING (module_id)
        JOIN ressource r ON r.ressource_id = c.ressource_id JOIN type_ressource t USING (type_ressource_id)
      WHERE m.cours_id = ? AND t.code = 'mot' AND EXISTS (
        SELECT 1 FROM carte v WHERE v.ressource_id = c.ressource_id AND v.etat_memorisation <> 'nouvelle')""",
      [coursId],
    ))
      l['carte_id'],
  };
  // Les cartes d'un sujet de grammaire, à part des mots : quelques-unes par jour, celles
  // déjà commencées aujourd'hui comprises (US-56 CA-6).
  final duSujet = {
    for (final l in await base.rawQuery(
      """
      SELECT c.carte_id FROM carte c JOIN module m USING (module_id)
        JOIN ressource r ON r.ressource_id = c.ressource_id JOIN type_ressource t USING (type_ressource_id)
      WHERE m.cours_id = ? AND t.code = 'sujet'""",
      [coursId],
    ))
      l['carte_id']! as int,
  };
  final commenceesCeJour = {
    for (final l in await base.rawQuery(
      'SELECT r.carte_id, MIN(s.date_jour) AS premier FROM revision r JOIN seance s USING (seance_id) '
      'WHERE s.cours_id = ? GROUP BY r.carte_id',
      [coursId],
    ))
      if (l['premier'] == _jourLocal(maintenant)) l['carte_id']! as int,
  }.intersection(duSujet).length;
  // Les mots nouveaux : dans chaque module, l'ajout le plus récent d'abord, chaque ajout dans son ordre (US-81 CA-4).
  final parAjout = [...nouvelles]
    ..sort((a, b) {
      if (a.$2 != b.$2) return a.$2.compareTo(b.$2);
      final (ga, ra) = ajout[a.$1.id]!;
      final (gb, rb) = ajout[b.$1.id]!;
      if (ga != gb) return gb.compareTo(ga);
      return ra != rb ? ra.compareTo(rb) : a.$1.id.compareTo(b.$1.id);
    });
  List<CarteCandidate> tour({required bool commence}) => aTourDeRole([
    for (final (c, _) in commence ? nouvelles : parAjout)
      if (!duSujet.contains(c.id) && commencees.contains(c.id) == commence) c,
  ]);
  return composerSerieLangue(
    aRevoir: aRevoir,
    suivantes: tour(commence: true),
    grammaire: aTourDeRole([
      for (final (c, _) in nouvelles)
        if (duSujet.contains(c.id)) c,
    ]).take(max(0, grammaireParJour - commenceesCeJour)).toList(),
    nouvelles: tour(commence: false),
    cartesParJour: rythme.cartes,
    motsParJour: rythme.mots,
    deDocuments: {
      for (final m in await base.query('module', where: 'cours_id = ?', whereArgs: [coursId]))
        if (m['contenu'] == 'documents') m['module_id']! as int,
    },
    enPlus: enPlus,
  );
}

/// Les cartes du cours [coursId] encore à réviser aujourd'hui, pour les lignes « N à réviser aujourd'hui » du cours et
/// de ses modules (US-30 CA-1, US-10 CA-10) : la série du jour avant la séance ; ce qui en reste pendant une séance en
/// pause ; après elle, les seules cartes à revoir encore dues, les nouvelles étant facultatives (US-43).
Future<SerieDuJour> resteDuJourDe(DatabaseExecutor base, int coursId, DateTime maintenant) async {
  final seances = await base.query(
    'seance',
    where: 'cours_id = ? AND date_jour = ? AND serie IS NOT NULL',
    whereArgs: [coursId, _jourLocal(maintenant)],
    orderBy: 'seance_id',
  );
  if (seances.isEmpty) return serieDuJourDe(base, coursId, maintenant);
  Set<int>? enPause;
  for (final s in seances) {
    final notees = {
      for (final r in await base.query(
        'revision',
        columns: ['carte_id'],
        where: 'seance_id = ?',
        whereArgs: [s['seance_id']],
      ))
        r['carte_id']! as int,
    };
    final restantes = {...List<int>.from(jsonDecode(s['serie']! as String) as List)}.difference(notees);
    if (notees.isNotEmpty && (s['date_fin'] != null || restantes.isEmpty)) {
      final plus = await serieDuJourDe(base, coursId, maintenant, enPlus: true);
      return SerieDuJour(aRevoir: plus.aRevoir);
    }
    enPause = restantes;
  }
  final actives = [
    for (final l in await _lireActives(base, coursId))
      if (enPause!.contains(l['carte_id']))
        CarteCandidate(
          id: l['carte_id']! as int,
          moduleId: l['module_id']! as int,
          echeance: _date(l['date_echeance']),
        ),
  ];
  return SerieDuJour(
    aRevoir: [
      for (final c in actives)
        if (!c.nouvelle) c,
    ],
    nouvelles: [
      for (final c in actives)
        if (c.nouvelle) c,
    ],
  );
}

String _jourLocal(DateTime d) {
  final l = d.toLocal();
  String deux(int n) => n.toString().padLeft(2, '0');
  return '${l.year}-${deux(l.month)}-${deux(l.day)}';
}

/// Ce qu'une réponse change dans une carte.
const _memoireCarte = ['etat_memorisation', 'date_echeance', 'date_revision', 'stabilite', 'difficulte', 'etape'];

class DepotSeances {
  /// [horloge] donne l'instant présent : l'heure du téléphone, ou une heure fixe dans les tests. [fsrs] calcule
  /// la prochaine révision (T-08) ; les tests peuvent lui enlever son léger hasard.
  DepotSeances(this._base, {DateTime Function()? horloge, RepetitionEspacee? fsrs})
    : _horloge = horloge ?? DateTime.now,
      _fsrs = fsrs ?? RepetitionEspacee();

  final Database _base;
  final DateTime Function() _horloge;
  final RepetitionEspacee _fsrs;

  /// L'instant présent, tel que le voit le dépôt.
  DateTime get maintenant => _horloge();

  /// La voix réglée dans Paramètres, pour « Écouter » et la dictée (US-69).
  Future<ReglageVoix> reglageVoix() => reglageVoixDe(_base);

  /// La série du jour du cours, composée maintenant (US-11, RG-25).
  Future<SerieDuJour> serieDuJour(int coursId) => serieDuJourDe(_base, coursId, _horloge());

  /// La série d'une séance de plus, la séance du jour terminée (US-43 CA-2) : 20 cartes au plus, toutes nouvelles
  /// s'il le faut.
  Future<SerieDuJour> serieDePlus(int coursId) => serieDuJourDe(_base, coursId, _horloge(), enPlus: true);

  /// Le cours a-t-il des cartes actives dans un module débloqué (même si aucune n'est à réviser aujourd'hui) ?
  Future<bool> revisable(int coursId) async =>
      (await _base.rawQuery('$_cartesActives $sansExerciceImpossible LIMIT 1', [coursId])).isNotEmpty;

  /// La prochaine révision prévue après aujourd'hui, ou null s'il n'y en a pas (US-11 CA-6).
  Future<ProchaineRevision?> prochaineRevision(int coursId) async {
    final demain = finDuJour(_horloge());
    final dates = [
      for (final l in await _lireActives(_base, coursId))
        if (l['date_echeance'] != null && l['etat_memorisation'] != 'nouvelle')
          (_date(l['date_echeance'])!.toLocal()).isBefore(demain) ? demain : _date(l['date_echeance'])!.toLocal(),
    ];
    if (dates.isEmpty) return null;
    dates.sort();
    final jour = DateTime(dates.first.year, dates.first.month, dates.first.day);
    final lendemain = DateTime(jour.year, jour.month, jour.day + 1);
    return ProchaineRevision(jour: jour, nbCartes: dates.where((d) => d.isBefore(lendemain)).length);
  }

  /// Le fil des séances (US-26) : les jours passés où une séance a compté (au moins une carte révisée, RG-33), par
  /// jour et par cours, du plus récent au plus ancien ; aujourd'hui reste sur la carte du jour, sauf pour les cours
  /// [finisDuJour], dont elle ne montre pas la séance terminée (CA-5). Par pages de
  /// [limite], à partir de la [depuis]-ième (CA-2, chargées au fil du défilement).
  Future<List<SeanceDuFil>> fil({int depuis = 0, int limite = 20, Set<int> finisDuJour = const {}}) async {
    final aujourdhui = _jourLocal(_horloge());
    final jours = await _base.rawQuery(
      '''
      SELECT s.date_jour, s.cours_id, c.nom, MIN(s.date_debut) AS debut FROM seance s JOIN cours c USING (cours_id)
      WHERE (s.date_jour < ? OR (s.date_jour = ? AND s.cours_id IN (${finisDuJour.join(', ')})))
        AND s.nb_cartes_revisees > 0
      GROUP BY s.date_jour, s.cours_id ORDER BY s.date_jour DESC, c.nom LIMIT ? OFFSET ?''',
      [aujourdhui, aujourdhui, limite, depuis],
    );
    return [
      for (final j in jours)
        await _seanceDuFil(
          jour: j['date_jour']! as String,
          coursId: j['cours_id']! as int,
          cours: j['nom']! as String,
          debut: j['debut'],
        ),
    ];
  }

  Future<SeanceDuFil> _seanceDuFil({
    required String jour,
    required int coursId,
    required String cours,
    required Object? debut,
  }) async {
    final revisions = await _base.rawQuery(
      'SELECT r.resultat, r.duree_secondes FROM revision r JOIN seance s USING (seance_id) '
      'WHERE s.date_jour = ? AND s.cours_id = ? ORDER BY r.revision_id',
      [jour, coursId],
    );
    return SeanceDuFil(
      jour: DateTime.parse(jour),
      coursId: coursId,
      cours: cours,
      resultats: [for (final r in revisions) r['resultat'] != Note.aRevoir.code],
      debut: _date(debut)?.toLocal(),
      duree: Duration(seconds: revisions.fold(0, (n, r) => n + (r['duree_secondes'] as int? ?? 0))),
    );
  }

  /// L'heure et le temps passé de la séance du [jour] sur le cours, comme dans le fil (US-88 CA-4) : deux séances du
  /// même jour n'en font qu'une.
  Future<HoraireSeance> horaire({required DateTime jour, required int coursId}) async {
    final date = _jourLocal(jour);
    final [l] = await _base.rawQuery(
      'SELECT MIN(date_debut) AS debut FROM seance WHERE date_jour = ? AND cours_id = ?',
      [date, coursId],
    );
    final s = await _seanceDuFil(jour: date, coursId: coursId, cours: '', debut: l['debut']);
    return (debut: s.debut, duree: s.duree);
  }

  /// Les cartes de la séance du [jour] sur le cours, dans l'ordre où elles ont été notées, avec leur note et la
  /// réponse choisie (US-31 CA-2, CA-3). Comme dans le fil, deux séances du même jour sur le même cours n'en font
  /// qu'une. Lecture seule : rien n'est écrit (CA-7).
  Future<List<CarteRevue>> cartesRevues({required DateTime jour, required int coursId}) async {
    final revisions = await _base.rawQuery(
      'SELECT r.carte_id, r.resultat, r.reponse_choisie, r.explication FROM revision r JOIN seance s USING (seance_id) '
      'WHERE s.date_jour = ? AND s.cours_id = ? ORDER BY r.revision_id',
      [_jourLocal(jour), coursId],
    );
    final lues = await cartes([for (final r in revisions) r['carte_id']! as int]);
    return [
      for (final (i, r) in revisions.indexed)
        CarteRevue(
          rang: i + 1,
          carte: lues[i],
          note: Note.deCode(r['resultat']! as String),
          choix: r['reponse_choisie'] as String?,
          explication: r['explication'] as String?,
        ),
    ];
  }

  /// Les séances avec au moins une carte révisée, terminées ou non, avec la somme des paliers de leurs cartes
  /// révisées, chacune comptée une fois (US-92 CA-1, CA-9) : tout l'historique. Une séance dont toutes les cartes ont
  /// été révisées compte comme terminée (CA-2).
  Future<List<SeanceComptee>> seancesComptees() async {
    final lignes = await _base.rawQuery('''
      SELECT s.seance_id, s.cours_id, s.date_jour, c.palier, c.palier_corrige,
        (s.date_fin IS NOT NULL OR s.nb_cartes_revisees >= s.nb_cartes_prevues) AS terminee FROM seance s
      JOIN (SELECT DISTINCT seance_id, carte_id FROM revision) r USING (seance_id) JOIN carte c USING (carte_id)
      WHERE s.nb_cartes_revisees > 0
      ORDER BY s.seance_id''');
    final parSeance = <int, SeanceComptee>{};
    for (final l in lignes) {
      final id = l['seance_id']! as int;
      final p = pointsDuPalier((l['palier_corrige'] ?? l['palier'])! as String);
      final avant = parSeance[id];
      parSeance[id] = SeanceComptee(
        id: id,
        coursId: l['cours_id']! as int,
        jour: DateTime.parse(l['date_jour']! as String),
        points: (avant?.points ?? 0) + p,
        terminee: l['terminee'] == 1,
      );
    }
    return parSeance.values.toList();
  }

  /// Les flammes d'aujourd'hui (US-92).
  Future<Flammes> flammes() async => calculerFlammes(await seancesComptees(), aujourdhui: _horloge().toLocal());

  /// La somme des paliers des cartes [ids], chacune comptée une fois : ce que vaut une série (US-92 CA-5).
  Future<int> points(Iterable<int> ids) async => (await paliersDe(ids)).values.fold<int>(0, (n, p) => n + p);

  /// Les points du palier de chaque carte [ids], par identifiant (US-92 CA-5).
  Future<Map<int, int>> paliersDe(Iterable<int> ids) async {
    final uniques = ids.toSet();
    if (uniques.isEmpty) return const {};
    final lignes = await _base.rawQuery(
      'SELECT carte_id, palier, palier_corrige FROM carte WHERE carte_id IN (${uniques.join(', ')})',
    );
    return {
      for (final l in lignes) l['carte_id']! as int: pointsDuPalier((l['palier_corrige'] ?? l['palier'])! as String),
    };
  }

  /// Les séances des 7 derniers jours, aujourd'hui compris, tous cours confondus (bandeau, US-18 CA-5) : une par
  /// jour et par cours, si au moins une carte a été révisée (RG-33).
  Future<int> seancesSur7Jours() async {
    final h = _horloge().toLocal();
    final debut = _jourLocal(DateTime(h.year, h.month, h.day - 6));
    final l = (await _base.rawQuery(
      'SELECT COUNT(*) AS n FROM (SELECT DISTINCT date_jour, cours_id FROM seance '
      'WHERE date_jour >= ? AND date_jour <= ? AND nb_cartes_revisees > 0)',
      [debut, _jourLocal(h)],
    )).single;
    return l['n']! as int;
  }

  /// Les cartes révisées les 7 derniers jours, aujourd'hui compris, tous cours confondus, et les justes parmi elles
  /// (bandeau de l'onglet Progression, US-19 CA-7).
  Future<({int cartes, int justes})> revisionsSur7Jours() async {
    final h = _horloge().toLocal();
    final l = (await _base.rawQuery(
      "SELECT COUNT(*) AS n, TOTAL(r.resultat <> 'a_revoir') AS justes FROM revision r JOIN seance s USING (seance_id) "
      'WHERE s.date_jour >= ? AND s.date_jour <= ?',
      [_jourLocal(DateTime(h.year, h.month, h.day - 6)), _jourLocal(h)],
    )).single;
    return (cartes: l['n']! as int, justes: (l['justes']! as num).toInt());
  }

  /// Les mêmes, par cours (carte d'un cours de l'onglet Progression, US-19 CA-3) : un cours sans révision ces 7
  /// jours n'y est pas.
  Future<Map<int, ({int cartes, int justes})>> revisionsSur7JoursParCours() async {
    final h = _horloge().toLocal();
    final lignes = await _base.rawQuery(
      "SELECT s.cours_id AS cours, COUNT(*) AS n, TOTAL(r.resultat <> 'a_revoir') AS justes "
      'FROM revision r JOIN seance s USING (seance_id) WHERE s.date_jour >= ? AND s.date_jour <= ? GROUP BY s.cours_id',
      [_jourLocal(DateTime(h.year, h.month, h.day - 6)), _jourLocal(h)],
    );
    return {
      for (final l in lignes) l['cours']! as int: (cartes: l['n']! as int, justes: (l['justes']! as num).toInt()),
    };
  }

  /// La durée moyenne d'une carte dans les séances passées, pour estimer celle de la séance du jour (US-26 CA-7) ;
  /// null avant la première carte révisée.
  Future<Duration?> dureeParCarte() async {
    final l = (await _base.rawQuery(
      'SELECT AVG(r.duree_secondes) AS moyenne FROM revision r JOIN seance s USING (seance_id) WHERE s.date_jour < ?',
      [_jourLocal(_horloge())],
    )).single;
    final moyenne = l['moyenne'] as num?;
    return moyenne == null ? null : Duration(milliseconds: (moyenne * 1000).round());
  }

  /// Commence une séance sur le cours, à l'appui sur « Réviser » (US-12, choix du 29/11/2026) : la série vient d'être
  /// composée et ne changera plus ; elle est enregistrée avec la séance (RG-26, US-15 CA-6). Renvoie l'identifiant
  /// de la séance.
  Future<int> commencer(int coursId, SerieDuJour serie) => _base.insert('seance', {
    'cours_id': coursId,
    'date_jour': _jourLocal(_horloge()),
    'nb_cartes_prevues': serie.taille,
    'serie': jsonEncode(serie.ids),
  });

  /// La séance d'aujourd'hui sur le cours, en date locale, ou null s'il n'y en a pas encore (US-15 CA-6 à CA-10) :
  /// une séance d'un jour précédent n'est pas reprise.
  /// Avec des séances de plus (US-43), c'est la dernière commencée.
  Future<SeanceOuverte?> seanceDuJour(int coursId) async {
    final lignes = await _base.query(
      'seance',
      where: 'cours_id = ? AND date_jour = ? AND serie IS NOT NULL',
      whereArgs: [coursId, _jourLocal(_horloge())],
      orderBy: 'seance_id DESC',
      limit: 1,
    );
    return lignes.isEmpty ? null : _ouverte(lignes.single);
  }

  /// Le cumul des séances terminées aujourd'hui sur le cours (US-43 CA-5) : leurs résultats dans l'ordre, la somme
  /// de leurs durées et leurs changements d'état (le dernier état d'un module l'emporte) ; null s'il n'y en a pas.
  /// Comme le fil des séances, plusieurs séances d'un même jour n'en font qu'une.
  Future<SeanceOuverte?> journee(int coursId) async {
    final lignes = await _base.query(
      'seance',
      where: 'cours_id = ? AND date_jour = ? AND serie IS NOT NULL',
      whereArgs: [coursId, _jourLocal(_horloge())],
      orderBy: 'seance_id',
    );
    final finies = [
      for (final l in lignes)
        if (await _ouverte(l) case final s when (s.terminee || s.restantes.estVide) && s.resultats.isNotEmpty) s,
    ];
    if (finies.isEmpty) return null;
    if (finies.length == 1) return finies.single;
    final changements = <String, ChangementEtat>{
      for (final s in finies)
        for (final c in s.changements) c.module: c,
    };
    return SeanceOuverte(
      id: finies.last.id,
      serie: [for (final s in finies) ...s.serie],
      resultats: [for (final s in finies) ...s.resultats],
      restantes: SerieDuJour.vide,
      terminee: true,
      duree: finies.fold(Duration.zero, (d, s) => d + s.duree),
      derniereActivite: finies.last.derniereActivite,
      changements: changements.values.toList(),
    );
  }

  Future<SeanceOuverte> _ouverte(Map<String, Object?> l) async {
    final id = l['seance_id']! as int;
    final serie = List<int>.from(jsonDecode(l['serie']! as String) as List);
    final revisions = await _base.query(
      'revision',
      columns: ['carte_id', 'resultat', 'duree_secondes', 'date_creation'],
      where: 'seance_id = ?',
      whereArgs: [id],
      orderBy: 'revision_id',
    );
    final notees = {for (final r in revisions) r['carte_id']! as int};
    final restantes = [
      for (final c in serie)
        if (!notees.contains(c)) c,
    ];
    final etats = restantes.isEmpty
        ? const <Map<String, Object?>>[]
        : await _base.rawQuery(
            'SELECT carte_id, module_id, etat_memorisation, date_echeance FROM carte '
            'WHERE carte_id IN (${restantes.join(', ')})',
          );
    final parId = {for (final e in etats) e['carte_id']! as int: e};
    final aRevoir = <CarteCandidate>[];
    final nouvelles = <CarteCandidate>[];
    for (final c in restantes) {
      final e = parId[c];
      if (e == null) continue;
      final echeance = _date(e['date_echeance']);
      final candidate = CarteCandidate(
        id: c,
        moduleId: e['module_id']! as int,
        echeance: e['etat_memorisation'] == 'nouvelle' ? null : echeance,
      );
      (candidate.nouvelle ? nouvelles : aRevoir).add(candidate);
    }
    return SeanceOuverte(
      id: id,
      serie: serie,
      resultats: [for (final r in revisions) r['resultat'] != Note.aRevoir.code],
      restantes: SerieDuJour(aRevoir: aRevoir, nouvelles: nouvelles),
      terminee: l['date_fin'] != null,
      duree: Duration(seconds: revisions.fold(0, (n, r) => n + (r['duree_secondes']! as int))),
      derniereActivite: revisions.isEmpty ? null : _date(revisions.last['date_creation']),
      changements: await changementsDe(id),
    );
  }

  /// Le bilan des changements d'état de la séance [seanceId], lu dans le journal (US-16 CA-2) : un module par ligne,
  /// dans l'ordre de son premier changement ; seul compte son état de fin de séance, comparé à celui du début, et un
  /// module revenu à son état de départ n'a pas de ligne (CA-4).
  Future<List<ChangementEtat>> changementsDe(int seanceId) async {
    final lignes = await _base.rawQuery(
      '''SELECT j.module_id, m.nom, j.ancien_etat, j.nouvel_etat
         FROM changement_etat j JOIN module m ON m.module_id = j.module_id
         WHERE j.seance_id = ? ORDER BY j.changement_etat_id''',
      [seanceId],
    );
    final debut = <int, String>{};
    final fin = <int, String>{};
    final noms = <int, String>{};
    for (final l in lignes) {
      final id = l['module_id']! as int;
      debut.putIfAbsent(id, () => l['ancien_etat']! as String);
      fin[id] = l['nouvel_etat']! as String;
      noms[id] = l['nom']! as String;
    }
    return [
      for (final id in debut.keys)
        if (debut[id] != fin[id]) ChangementEtat(module: noms[id]!, etat: EtatProgression.deCode(fin[id]!)),
    ];
  }

  /// Termine la séance : sa fin est enregistrée, avec sa durée, somme des durées de ses cartes (US-15 CA-4, RG-32).
  Future<void> terminer(int seanceId) => _base.rawUpdate(
    '''UPDATE seance SET date_fin = ?, date_modification = ?,
         duree_secondes = (SELECT COALESCE(SUM(duree_secondes), 0) FROM revision WHERE seance_id = seance.seance_id)
       WHERE seance_id = ?''',
    [_horloge().toUtc().toIso8601String(), _horloge().toUtc().toIso8601String(), seanceId],
  );

  /// Retire de la séance des cartes pas encore notées (« Passer », US-65 CA-6) : la série n'a plus que [restent]. Une
  /// séance vide disparaît.
  Future<void> reduire(int seanceId, List<int> restent) => restent.isEmpty
      ? _base.delete('seance', where: 'seance_id = ?', whereArgs: [seanceId])
      : _base.rawUpdate('UPDATE seance SET serie = ?, date_modification = ? WHERE seance_id = ?', [
          jsonEncode(restent),
          _horloge().toUtc().toIso8601String(),
          seanceId,
        ]);

  /// Les cartes [ids], dans cet ordre, telles que la séance les affiche.
  Future<List<CarteDeSeance>> cartes(List<int> ids) async {
    if (ids.isEmpty) return const [];
    final lignes = await _base.rawQuery('''
      SELECT c.carte_id, m.nom AS module, t.forme_reponse AS type, t.code AS type_carte, c.question, c.phrase, c.indice, (m.contenu = 'documents' AND c.origine <> 'main') AS de_document, c.autres_reponses, c.reponse, c.propositions, c.palier, c.palier_corrige,
             c.eclaircissement, c.approfondissement, s.titre AS section_titre, s.contenu AS section_contenu,
             COALESCE(r.nom_fichier, r.titre) AS fichier, tr.code AS type_ressource
      FROM carte c
        JOIN module m ON m.module_id = c.module_id
        JOIN type_carte t ON t.type_carte_id = c.type_carte_id
        LEFT JOIN ressource r ON r.ressource_id = c.ressource_id
        LEFT JOIN type_ressource tr ON tr.type_ressource_id = r.type_ressource_id
        LEFT JOIN section s ON s.section_id = c.section_id
      WHERE c.carte_id IN (${ids.join(', ')})''');
    final parId = {
      for (final l in lignes)
        l['carte_id']! as int: CarteDeSeance(
          id: l['carte_id']! as int,
          question: l['question']! as String,
          qcm: l['type'] == 'qcm',
          type: l['type_carte']! as String,
          phrase: l['phrase'] as String?,
          indice: l['indice'] as String?,
          deDocument: l['de_document'] == 1,
          sujet: l['type_ressource'] == 'sujet' ? l['fichier']! as String : null,
          autresReponses: l['autres_reponses'] == null
              ? const []
              : List<String>.from(jsonDecode(l['autres_reponses']! as String) as List),
          module: l['module']! as String,
          reponse: l['reponse']! as String,
          propositions: l['propositions'] == null
              ? const []
              : List<String>.from(jsonDecode(l['propositions']! as String) as List),
          palier: (l['palier_corrige'] ?? l['palier'])! as String,
          eclaircissement: l['eclaircissement']! as String,
          // Ni une carte écrite à la main (US-46 CA-5), ni celle d'un mot n'ont de section d'origine : le nom du mot,
          // affiché avec elle, donnerait la réponse.
          section: l['fichier'] == null || l['type_ressource'] == 'mot' || l['type_ressource'] == 'sujet'
              ? null
              : SectionOrigine(
                  titre: l['section_titre'] as String?,
                  contenu: l['section_contenu'] as String? ?? '',
                  fichier: l['fichier']! as String,
                  typeRessource: l['type_ressource']! as String,
                ),
          approfondissement: l['approfondissement'] as String?,
        ),
    };
    return [for (final id in ids) parId[id]!];
  }

  /// Enregistre la réponse [choix] au QCM [carte] dans la séance [seanceId] (US-12 CA-2, CA-3, CA-5) : la note est
  /// jugée par l'application (juste → « bien », faux → « à revoir », T-08 CA-2).
  Future<Verdict> repondreQcm({
    required int seanceId,
    required CarteDeSeance carte,
    required String choix,
    required Duration duree,
  }) => _noter(seanceId, carte, Note.deQcm(juste: choix == carte.reponse), choix, duree);

  /// Ce qu'il faut pour revenir sur la dernière réponse tapée, refusée : « Compter juste » (US-53 CA-4).
  ({int seanceId, int carteId, Map<String, Object?> carte, List<Map<String, Object?>> modules, int journal})? _refusee;

  /// Enregistre la réponse tapée, ou la phrase reconstruite, [saisie] (US-53 CA-5, US-54 CA-5), jugée [juste] ou non par l'application, notée comme un QCM.
  Future<Verdict> repondreSaisie({
    required int seanceId,
    required CarteDeSeance carte,
    required String saisie,
    required bool juste,
    required Duration duree,
  }) async {
    _refusee = juste
        ? null
        : (
            seanceId: seanceId,
            carteId: carte.id,
            carte: (await _base.query('carte', where: 'carte_id = ?', whereArgs: [carte.id])).single,
            modules: await _base.rawQuery(
              'SELECT * FROM module WHERE cours_id = (SELECT cours_id FROM seance WHERE seance_id = ?)',
              [seanceId],
            ),
            journal: Sqflite.firstIntValue(
              await _base.rawQuery('SELECT COALESCE(MAX(changement_etat_id), 0) FROM changement_etat'),
            )!,
          );
    return _noter(seanceId, carte, Note.deQcm(juste: juste), saisie, duree);
  }

  /// « Compter juste » (US-53 CA-4) : la dernière réponse tapée, refusée, devient juste. Sa révision, la mémoire de la
  /// carte et les états des modules reviennent à ce qu'ils étaient, puis la réponse est notée juste, d'un seul coup.
  /// Null si ce n'est pas la dernière réponse refusée : une carte ne se rattrape qu'une fois.
  Future<Verdict?> compterJuste({
    required int seanceId,
    required CarteDeSeance carte,
    required String saisie,
    required Duration duree,
  }) async {
    final avant = _refusee;
    if (avant == null || avant.seanceId != seanceId || avant.carteId != carte.id) return null;
    _refusee = null;
    return _base.transaction((txn) async {
      await txn.rawDelete(
        'DELETE FROM revision WHERE revision_id = '
        '(SELECT MAX(revision_id) FROM revision WHERE carte_id = ? AND seance_id = ?)',
        [carte.id, seanceId],
      );
      await txn.rawUpdate('UPDATE seance SET nb_cartes_revisees = nb_cartes_revisees - 1 WHERE seance_id = ?', [
        seanceId,
      ]);
      await txn.delete('changement_etat', where: 'changement_etat_id > ?', whereArgs: [avant.journal]);
      // Seulement la mémoire : un approfondissement a pu arriver entre-temps (US-48).
      await txn.update(
        'carte',
        {for (final c in _memoireCarte) c: avant.carte[c]},
        where: 'carte_id = ?',
        whereArgs: [carte.id],
      );
      for (final m in avant.modules) {
        await txn.update('module', m, where: 'module_id = ?', whereArgs: [m['module_id']]);
      }
      return _noterDans(txn, seanceId, carte, Note.deQcm(juste: true), saisie, duree);
    });
  }

  /// Enregistre le niveau [etoiles] (1 à 4) que l'apprenant donne à la question ouverte [carte] (US-13 CA-3) :
  /// ★ → « à revoir », ★★ → « difficile », ★★★ → « bien », ★★★★ → « facile » (RG-28). Pas de réponse choisie.
  Future<Verdict> repondreOuverte({
    required int seanceId,
    required CarteDeSeance carte,
    required int etoiles,
    required Duration duree,
  }) => _noter(seanceId, carte, Note.deEtoiles(etoiles), null, duree);

  /// FSRS calcule la prochaine révision (RG-29), et la révision garde sa date, son résultat, la réponse choisie et sa
  /// durée (RG-31) ; qui l'a jugée se lit sur le type de la carte. Tout ou rien. Une carte notée « à revoir » est
  /// fausse, les autres justes (US-13 CA-7).
  Future<Verdict> _noter(int seanceId, CarteDeSeance carte, Note note, String? choix, Duration duree) =>
      _base.transaction((txn) => _noterDans(txn, seanceId, carte, note, choix, duree));

  Future<Verdict> _noterDans(
    Transaction txn,
    int seanceId,
    CarteDeSeance carte,
    Note note,
    String? choix,
    Duration duree,
  ) async {
    final ligne = (await txn.query('carte', where: 'carte_id = ?', whereArgs: [carte.id])).single;
    var memoire = _fsrs.reviser(MemoireCarte.deLigne(ligne), note, le: _horloge());
    // Une carte juste revient au plus tôt dans 2 jours (T-08 CA-6).
    if (note != Note.aRevoir) memoire = memoire.auPlusTot(_horloge().add(plancherCarteJuste));
    await txn.update('carte', memoire.versLigne(), where: 'carte_id = ?', whereArgs: [carte.id]);
    await txn.insert('revision', {
      'carte_id': carte.id,
      'seance_id': seanceId,
      'resultat': note.code,
      'reponse_choisie': choix,
      'duree_secondes': duree.inSeconds,
      // L'heure du dépôt, comme FSRS : « Arrêtée à 8 h 12 » (US-15 CA-8) se lit sur la dernière révision.
      'date_creation': _horloge().toUtc().toIso8601String(),
    });
    // Dès la première carte notée, la séance compte pour C1 (US-15 CA-5, RG-33).
    await txn.rawUpdate(
      'UPDATE seance SET nb_cartes_revisees = nb_cartes_revisees + 1, comptee = 1 WHERE seance_id = ?',
      [seanceId],
    );
    // La rétention du module est recalculée, son état et le déblocage du suivant avec (US-17 CA-3, RG-36).
    final cours = await txn.query('seance', columns: ['cours_id'], where: 'seance_id = ?', whereArgs: [seanceId]);
    final dernier =
        (await txn.rawQuery('SELECT COALESCE(MAX(changement_etat_id), 0) AS n FROM changement_etat')).single['n']!
            as int;
    await ajusterDeblocage(txn, cours.single['cours_id']! as int, seanceId: seanceId, quand: _horloge());
    // Ce que cette carte a changé : les lignes du journal écrites à l'instant (US-20 CA-1, CA-2).
    final nouveaux = await txn.rawQuery(
      '''SELECT m.nom, j.nouvel_etat FROM changement_etat j JOIN module m ON m.module_id = j.module_id
             WHERE j.changement_etat_id > ? ORDER BY j.changement_etat_id''',
      [dernier],
    );
    return Verdict(
      juste: note != Note.aRevoir,
      echeance: memoire.dateEcheance!,
      changements: [
        for (final l in nouveaux)
          ChangementEtat(module: l['nom']! as String, etat: EtatProgression.deCode(l['nouvel_etat']! as String)),
      ],
    );
  }
}
