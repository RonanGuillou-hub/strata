// US-48 : approfondir une carte avec le service d'IA, pendant la révision. Strata envoie la carte, son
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

/// Le message envoyé au service : la carte, son éclaircissement, puis le texte de sa section, s'il y en a un.
@visibleForTesting
String messageApprofondissement({
  required String question,
  required String reponse,
  List<String> propositions = const [],
  String eclaircissement = '',
  String? titreSection,
  String? texteSection,
}) {
  final m = StringBuffer()
    ..writeln('Carte à approfondir')
    ..writeln('Question : $question');
  if (propositions.isNotEmpty) m.writeln('Propositions du QCM : ${propositions.join(' ; ')}');
  m.writeln('Réponse : $reponse');
  if (eclaircissement.trim().isNotEmpty) m.writeln('Éclaircissement déjà donné : $eclaircissement');
  m.writeln();
  if (texteSection == null) {
    m.writeln('Il n’y a pas de texte de cours : la carte a été écrite à la main par l’apprenant.');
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
    final cle = await _depotCle.pourAppeler();
    if (cle == null) {
      throw const ApprofondissementImpossible(
        'Pas de clé d’accès : ajoutez-la dans les Paramètres pour approfondir une carte.',
      );
    }
    final c = (await _base.rawQuery(
      '''
      SELECT c.question, c.reponse, c.propositions, c.eclaircissement, c.origine, s.titre, s.contenu
      FROM carte c LEFT JOIN section s ON s.section_id = c.section_id
      WHERE c.carte_id = ?''',
      [carteId],
    )).single;
    final ReponseIa reponse;
    try {
      reponse = await _service.generer(
        cle: cle.cle,
        fournisseur: cle.fournisseur,
        consigne: consigneApprofondissement,
        message: messageApprofondissement(
          question: c['question']! as String,
          reponse: c['reponse']! as String,
          propositions: c['propositions'] == null
              ? const []
              : List<String>.from(jsonDecode(c['propositions']! as String) as List),
          eclaircissement: c['eclaircissement']! as String,
          titreSection: c['titre'] as String?,
          // Une carte écrite à la main n'a pas de section (US-46) : la carte seule (CA-4).
          texteSection: c['origine'] == 'main' ? null : c['contenu'] as String? ?? '',
        ),
        schema: schemaApprofondissement,
        modele: await DepotParametres(_base).modele(cle.fournisseur),
        effort: effortApprofondissement,
        maxJetons: maxJetonsApprofondissement,
      );
    } on ErreurServiceIa catch (e) {
      throw ApprofondissementImpossible(_message(e));
    }
    final texte = _lire(reponse.texte);
    if (texte == null) {
      throw const ApprofondissementImpossible(
        'Le service d’IA a rendu une réponse inutilisable : l’approfondissement n’est pas enregistré.',
      );
    }
    await _base.update('carte', {'approfondissement': texte}, where: 'carte_id = ?', whereArgs: [carteId]);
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
