// Clé d'accès au service d'IA (US-21, EF-25, EF-27) : reconnaître son fournisseur, la vérifier, la garder
// dans le coffre sécurisé d'Android (DT-12), jamais dans la base ; ne la montrer que masquée (RG-42).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';

import 'schema.dart' show maintenant;

/// Services d'IA reconnus en v1 (DT-07).
enum Fournisseur {
  claude('claude', 'Claude · Anthropic', 'Claude', 'sk-ant-'),
  mistral('mistral', 'Mistral AI', 'Mistral', 'mstrl_');

  const Fournisseur(this.code, this.nom, this.nomCourt, this.prefixe);
  final String code;
  final String nom;
  final String nomCourt;

  /// Début d'une clé de ce fournisseur : c'est lui qui la fait reconnaître (RG-51).
  final String prefixe;
  static Fournisseur deCode(String code) => values.firstWhere((f) => f.code == code);
}

/// Une clé Mistral sans début connu : 32 lettres et chiffres, la forme qu'elles ont souvent.
final _cleMistralSansPrefixe = RegExp(r'^[A-Za-z0-9]{32}$');

/// Le fournisseur se reconnaît au début de la clé : « sk-ant- » pour Claude, « mstrl_ » pour Mistral (RG-51) ; une clé
/// de 32 lettres et chiffres est aussi une clé Mistral (défaut signalé le 10/12/2026 : elle était refusée, et le
/// service le confirme de toute façon). Toute autre clé n'est pas reconnue : null.
Fournisseur? fournisseurDeCle(String cle) {
  for (final f in Fournisseur.values) {
    if (cle.startsWith(f.prefixe)) return f;
  }
  return _cleMistralSansPrefixe.hasMatch(cle) ? Fournisseur.mistral : null;
}

/// Où en est la vérification de la clé enregistrée.
enum EtatCle {
  verifiee('verifiee'),
  nonVerifiee('non_verifiee'),
  refusee('refusee');

  const EtatCle(this.code);
  final String code;
  static EtatCle deCode(String code) => values.firstWhere((e) => e.code == code);
}

/// Réponse du service à la vérification.
enum ReponseService { acceptee, refusee, injoignable }

/// La clé enregistrée, telle que l'écran peut la montrer : jamais en entier.
class CleEnregistree {
  const CleEnregistree({required this.fournisseur, required this.derniers, required this.etat, this.verifieeLe});

  final Fournisseur fournisseur;

  /// Les 4 derniers caractères, seuls visibles (RG-42).
  final String derniers;
  final EtatCle etat;

  /// Date de la dernière vérification réussie.
  final DateTime? verifieeLe;

  String get masquee => '•••• •••• $derniers';
}

/// Refus : le fournisseur de la clé la refuse (US-21 CA-3).
class CleRefusee implements Exception {
  const CleRefusee(this.fournisseur);
  final Fournisseur fournisseur;
  @override
  String toString() =>
      '${fournisseur.nomCourt} refuse cette clé. Vérifiez qu’elle est entière et n’a pas expiré, ou créez-en une autre.';
}

/// Refus : la clé n'a la forme ni d'une clé Claude, ni d'une clé Mistral ; aucun service n'est appelé (RG-51).
class CleNonReconnue implements Exception {
  const CleNonReconnue();
  @override
  String toString() =>
      'Clé non reconnue : une clé Claude commence par « ${Fournisseur.claude.prefixe} », '
      'une clé Mistral par « ${Fournisseur.mistral.prefixe} » ou compte 32 lettres et chiffres.';
}

/// Refus : la clé saisie est vide.
class CleVide implements Exception {
  const CleVide();
  @override
  String toString() => 'Collez une clé.';
}

/// Espace protégé où l'application range ses secrets.
abstract interface class Coffre {
  Future<String?> lire(String nom);
  Future<void> ecrire(String nom, String valeur);
  Future<void> effacer(String nom);
}

/// Le coffre sécurisé d'Android (Keystore), par flutter_secure_storage (DT-12).
class CoffreAndroid implements Coffre {
  const CoffreAndroid();

  static const _stockage = FlutterSecureStorage();

  @override
  Future<String?> lire(String nom) => _stockage.read(key: nom);

  @override
  Future<void> ecrire(String nom, String valeur) => _stockage.write(key: nom, value: valeur);

  @override
  Future<void> effacer(String nom) => _stockage.delete(key: nom);
}

/// Demande au service si la clé est valide.
abstract interface class VerificateurCle {
  Future<ReponseService> verifier(String cle, Fournisseur fournisseur);
}

/// Vérification par la liste des modèles du service : appel gratuit, aucune carte générée.
class VerificateurHttp implements VerificateurCle {
  VerificateurHttp([http.Client? client]) : _client = client ?? http.Client();

  final http.Client _client;
  static const delai = Duration(seconds: 15);

  @override
  Future<ReponseService> verifier(String cle, Fournisseur fournisseur) async {
    final (adresse, entetes) = switch (fournisseur) {
      Fournisseur.claude => (
        'https://api.anthropic.com/v1/models',
        {'x-api-key': cle, 'anthropic-version': '2023-06-01'},
      ),
      Fournisseur.mistral => ('https://api.mistral.ai/v1/models', {'authorization': 'Bearer $cle'}),
    };
    try {
      final reponse = await _client.get(Uri.parse(adresse), headers: entetes).timeout(delai);
      return switch (reponse.statusCode) {
        200 => ReponseService.acceptee,
        401 || 403 => ReponseService.refusee,
        _ => ReponseService.injoignable,
      };
    } on SocketException {
      return ReponseService.injoignable;
    } on http.ClientException {
      return ReponseService.injoignable;
    } on TimeoutException {
      return ReponseService.injoignable;
    }
  }
}

/// Lecture, enregistrement et vérification de la clé d'accès.
class DepotCle {
  DepotCle({required this._coffre, required this._base, required this._verificateur});

  final Coffre _coffre;
  final Database _base;
  final VerificateurCle _verificateur;

  /// Nom de l'entrée du coffre : la clé, son fournisseur et sa vérification, ensemble (écriture d'un seul tenant).
  static const entree = 'cle_service_ia';

  Future<CleEnregistree?> lire() async {
    final contenu = await _lireComplet();
    return contenu == null ? null : _vue(contenu);
  }

  /// La clé entière et son fournisseur, pour appeler le service (génération, US-05) ; null sans clé.
  /// Elle ne sort jamais vers un écran.
  Future<({String cle, Fournisseur fournisseur})?> pourAppeler() async {
    final contenu = await _lireComplet();
    if (contenu == null) return null;
    return (cle: contenu['cle']! as String, fournisseur: Fournisseur.deCode(contenu['fournisseur']! as String));
  }

  /// Reconnaît le fournisseur de la clé, la vérifie auprès de lui, puis l'enregistre à la place de l'ancienne.
  /// Non reconnue (CleNonReconnue) ou refusée (CleRefusee) : rien ne change. Service injoignable : enregistrée
  /// non vérifiée.
  Future<CleEnregistree> enregistrer(String saisie) async {
    // Un retour à la ligne ou une espace ramassés en copiant : une clé n'en a jamais.
    final cle = saisie.replaceAll(RegExp(r'\s'), '');
    if (cle.isEmpty) throw const CleVide();
    final fournisseur = fournisseurDeCle(cle);
    if (fournisseur == null) throw const CleNonReconnue();
    final reponse = await _verificateur.verifier(cle, fournisseur);
    if (reponse == ReponseService.refusee) throw CleRefusee(fournisseur);
    final etat = reponse == ReponseService.acceptee ? EtatCle.verifiee : EtatCle.nonVerifiee;
    return _ecrire(cle, fournisseur, etat, etat == EtatCle.verifiee ? DateTime.now() : null);
  }

  /// Vérifie de nouveau la clé enregistrée (bouton « Vérifier »).
  Future<CleEnregistree> verifier() async {
    final contenu = (await _lireComplet())!;
    final cle = contenu['cle'] as String;
    final fournisseur = Fournisseur.deCode(contenu['fournisseur'] as String);
    final ancienne = _vue(contenu);
    return switch (await _verificateur.verifier(cle, fournisseur)) {
      ReponseService.acceptee => _ecrire(cle, fournisseur, EtatCle.verifiee, DateTime.now()),
      ReponseService.refusee => _ecrire(cle, fournisseur, EtatCle.refusee, null),
      ReponseService.injoignable => ancienne,
    };
  }

  Future<CleEnregistree> _ecrire(String cle, Fournisseur fournisseur, EtatCle etat, DateTime? verifieeLe) async {
    final contenu = {
      'cle': cle,
      'fournisseur': fournisseur.code,
      'etat': etat.code,
      'verifiee_le': verifieeLe?.toUtc().toIso8601String(),
    };
    await _coffre.ecrire(entree, jsonEncode(contenu));
    await _base.rawUpdate(
      'UPDATE parametres SET cle_verifiee = ?, date_modification = $maintenant WHERE parametres_id = 1',
      [if (etat == EtatCle.verifiee) 1 else 0],
    );
    return _vue(contenu);
  }

  Future<Map<String, Object?>?> _lireComplet() async {
    final texte = await _coffre.lire(entree);
    return texte == null ? null : jsonDecode(texte) as Map<String, Object?>;
  }

  CleEnregistree _vue(Map<String, Object?> contenu) {
    final cle = contenu['cle'] as String;
    final date = contenu['verifiee_le'] as String?;
    return CleEnregistree(
      fournisseur: Fournisseur.deCode(contenu['fournisseur'] as String),
      derniers: cle.length <= 4 ? cle : cle.substring(cle.length - 4),
      etat: EtatCle.deCode(contenu['etat'] as String),
      verifieeLe: date == null ? null : DateTime.parse(date).toLocal(),
    );
  }
}
