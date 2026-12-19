// US-48, US-68 : approfondir une carte, ou expliquer une erreur, avec le service d'IA, pendant la révision. Strata envoie la carte, son
// éclaircissement et le texte de sa section d'origine (la carte seule si elle a été écrite à la main), sans recherche
// sur internet ; la réponse est enregistrée avec la carte, une demande par carte au plus.
//
// Demande courte : effort faible et réponse plafonnée, pour ne pas faire attendre l'apprenant en pleine séance.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../donnees/cle_acces.dart';
import '../donnees/depot_parametres.dart';
import '../donnees/service_ia.dart';

/// La consigne d'un approfondissement, fixée dans le code (remarque d'US-48).
const consigneApprofondissement = '''
Tu aides un apprenant francophone qui révise une carte de son cours et ne la comprend pas bien. Écris en français un
approfondissement de 150 mots au plus : pourquoi la réponse est juste, le mécanisme qui l'explique, un exemple concret
et, s'il y en a un, le piège à éviter. Ne répète pas l'éclaircissement : va plus loin.
Appuie-toi sur le texte du cours fourni, sans recherche sur internet. S'il n'y a pas de texte de cours, appuie-toi sur
la carte seule et sur des connaissances sûres ; si tu n'es pas sûr, dis-le en une phrase plutôt que d'inventer.
Pas de titre ni de liste à puces : un ou deux paragraphes. Le code, s'il y en a, entre accents graves.''';

/// La consigne de l'explication d'une erreur (US-68), fixée dans le code : courte, pour coûter peu.
const consigneExplication = '''
Un apprenant francophone s'est trompé sur une carte de révision. Explique-lui son erreur en français, en le vouvoyant,
en 80 mots au plus : ce qui ne va pas dans sa réponse, pourquoi la bonne réponse convient, et un moyen de ne plus s'y
tromper. La bonne réponse de la carte fait foi ; si la sienne est acceptable aussi, dis-le. Une simple faute de frappe
ou d'orthographe se signale en une phrase. Si tu n'es pas sûr, dis-le plutôt que d'inventer.
Pas de titre ni de liste à puces : un paragraphe. Le code, s'il y en a, entre accents graves.''';

/// La réponse attendue du service.
const schemaApprofondissement = <String, Object>{
  'type': 'object',
  'properties': {
    'approfondissement': {'type': 'string'},
  },
  'required': ['approfondissement'],
  'additionalProperties': false,
};

/// Effort et plafond de jetons d'un approfondissement : une réponse courte, vite rendue (US-48 CA-2).
const effortApprofondissement = 'low';
const maxJetonsApprofondissement = 6000;

/// L'approfondissement n'a pas abouti : le [message] est montré dans une notification rouge (US-48 CA-5).
class ApprofondissementImpossible implements Exception {
  const ApprofondissementImpossible(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Le message envoyé au service : la carte, avec la phrase d'un exercice, son éclaircissement, puis la réponse fausse à
/// expliquer (US-68), ou le texte de sa section, s'il y en a un.
@visibleForTesting
String messageApprofondissement({
  required String question,
  required String reponse,
  List<String> propositions = const [],
  String? type,
  String? phrase,
  String? indice,
  String? reponseFausse,
  String eclaircissement = '',
  String? titreSection,
  String? texteSection,
}) {
  final m = StringBuffer()
    ..writeln(reponseFausse == null ? 'Carte à approfondir' : 'Carte')
    ..writeln('Question : $question');
  if (phrase != null) m.writeln('Phrase à compléter : $phrase');
  if (indice != null) m.writeln('Sens de ce qui manque : $indice');
  // L'exercice d'une carte sans traduction a la phrase elle-même pour question (US-97).
  final traduite = question != reponse;
  if (type == 'dictee') {
    m.writeln('Exercice : écrire la phrase entendue${traduite ? ', dont la question est la traduction' : ''}.');
  }
  if (type == 'lecture') {
    m.writeln('Exercice : lire la réponse à voix haute${traduite ? ' ; la question est sa traduction' : ''}.');
  }
  if (type == 'phrase_a_reconstruire') m.writeln('Exercice : remettre dans l’ordre les mots de la phrase.');
  if (propositions.isNotEmpty) m.writeln('Propositions du QCM : ${propositions.join(' ; ')}');
  m.writeln('Réponse : $reponse');
  if (eclaircissement.trim().isNotEmpty) m.writeln('Éclaircissement déjà donné : $eclaircissement');
  if (reponseFausse != null) {
    m.writeln('Réponse fausse de l’apprenant : $reponseFausse');
    return m.toString();
  }
  m.writeln();
  if (texteSection == null || texteSection.trim().isEmpty) {
    m.writeln('Il n’y a pas de texte de cours.');
  } else {
    m
      ..writeln('Texte du cours (section d’origine${titreSection == null ? '' : ' « $titreSection »'}) :')
      ..writeln(texteSection);
  }
  return m.toString();
}

class Approfondisseur {
  Approfondisseur({required this._base, required this._service, required this._depotCle});

  final Database _base;
  final ServiceIa _service;
  final DepotCle _depotCle;

  /// Demande l'approfondissement de la carte [carteId], l'enregistre avec elle et le rend. Refus, coupure ou
  /// réponse vide : [ApprofondissementImpossible], et rien n'est enregistré (CA-5).
  Future<String> approfondir(int carteId) async {
    final texte = await _demander(carteId);
    await _base.update('carte', {'approfondissement': texte}, where: 'carte_id = ?', whereArgs: [carteId]);
    return texte;
  }

  /// Demande l'explication de la réponse fausse donnée à la carte [carteId] dans la séance [seanceId], l'enregistre
  /// avec cette révision et la rend (US-68 CA-2, CA-3). « Compter juste » entre-temps : rien n'est enregistré.
  Future<String> expliquer({required int carteId, required int seanceId}) async {
    final revision = (await _base.query(
      'revision',
      where: "carte_id = ? AND seance_id = ? AND resultat = 'a_revoir'",
      whereArgs: [carteId, seanceId],
      orderBy: 'revision_id DESC',
      limit: 1,
    )).firstOrNull;
    final fausse = revision?['reponse_choisie'] as String?;
    if (fausse == null) throw const ApprofondissementImpossible('Cette réponse n’est plus à expliquer.');
    if (revision!['explication'] case final String deja) return deja;
    final texte = await _demander(carteId, reponseFausse: fausse);
    await _base.update(
      'revision',
      {'explication': texte},
      // SQLite redonne le numéro d'une révision effacée : celle de « Compter juste » a pu le prendre.
      where: "revision_id = ? AND resultat = 'a_revoir'",
      whereArgs: [revision['revision_id']],
    );
    return texte;
  }

  /// Interroge le service sur la carte : pour l'approfondir, ou pour expliquer [reponseFausse].
  Future<String> _demander(int carteId, {String? reponseFausse}) async {
    final quoi = reponseFausse == null ? 'l’approfondissement' : 'l’explication';
    final e = reponseFausse == null ? '' : 'e';
    final cle = await _depotCle.pourAppeler();
    if (cle == null) {
      throw ApprofondissementImpossible(
        'Pas de clé d’accès : ajoutez-la dans les Paramètres pour ${reponseFausse == null ? 'approfondir une carte' : 'expliquer une erreur'}.',
      );
    }
    final c = (await _base.rawQuery(
      '''
      SELECT c.question, c.reponse, c.phrase, c.indice, c.propositions, c.eclaircissement, t.code AS type, s.titre, s.contenu
      FROM carte c JOIN type_carte t USING (type_carte_id) LEFT JOIN section s ON s.section_id = c.section_id
      WHERE c.carte_id = ?''',
      [carteId],
    )).single;
    final ReponseIa reponse;
    try {
      reponse = await _service.generer(
        cle: cle.cle,
        fournisseur: cle.fournisseur,
        consigne: reponseFausse == null ? consigneApprofondissement : consigneExplication,
        message: messageApprofondissement(
          question: c['question']! as String,
          reponse: c['reponse']! as String,
          type: c['type'] as String?,
          phrase: c['phrase'] as String?,
          indice: c['indice'] as String?,
          reponseFausse: reponseFausse,
          propositions: c['propositions'] == null
              ? const []
              : List<String>.from(jsonDecode(c['propositions']! as String) as List),
          eclaircissement: c['eclaircissement']! as String,
          titreSection: c['titre'] as String?,
          // Une carte écrite à la main (US-46) ou celle d'un mot n'a pas de section : la carte seule (CA-4).
          texteSection: c['contenu'] as String?,
        ),
        schema: schemaApprofondissement,
        modele: await DepotParametres(_base).modele(cle.fournisseur),
        effort: effortApprofondissement,
        maxJetons: maxJetonsApprofondissement,
      );
    } on ErreurServiceIa catch (erreur) {
      throw ApprofondissementImpossible(switch (erreur) {
        SansConnexion() => 'Pas de connexion : $quoi n’a pas été demandé$e.',
        RefusDuService() when reponseFausse != null => 'Le service d’IA a refusé d’expliquer cette erreur.',
        _ => _message(erreur),
      });
    }
    final texte = _lire(reponse.texte);
    if (texte == null) {
      throw ApprofondissementImpossible(
        'Le service d’IA a rendu une réponse inutilisable : $quoi n’est pas enregistré$e.',
      );
    }
    return texte;
  }

  static String? _lire(String json) {
    try {
      final texte = ((jsonDecode(json) as Map<String, dynamic>)['approfondissement'] as String?)?.trim();
      return texte == null || texte.isEmpty ? null : texte;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  static String _message(ErreurServiceIa e) => switch (e) {
    SansConnexion() => 'Pas de connexion : l’approfondissement n’a pas été demandé.',
    CleRefuseeParLeService() => 'Le service d’IA refuse la clé d’accès : remplacez-la dans les Paramètres.',
    ModeleRefuse() => e.message,
    RefusDuService() => 'Le service d’IA a refusé d’approfondir cette carte.',
    ServiceIndisponible() || ReponseCoupee() => 'Le service d’IA est indisponible : réessayez plus tard.',
  };
}
