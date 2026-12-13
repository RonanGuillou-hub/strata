// US-44 : être prévenu d'une nouvelle version à l'ouverture. Le numéro de la dernière version envoyée aux testeurs (le
// nombre après « + » dans pubspec.yaml) est publié dans Remote Config par scripts/diffuser.sh (CA-1) ; la version
// signée le compare au sien, sans jamais retarder l'écran de lancement (CA-4).
import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Le paramètre de Remote Config qui porte le numéro de la dernière version envoyée.
const parametreDerniereVersion = 'derniere_version';

/// Le paramètre qui porte son nom (« 1.2.0 ») ; absent des envois d'avant T-21.
const parametreNomDerniereVersion = 'derniere_version_nom';

/// Ce que Strata sait, à cette ouverture, d'une version plus récente que celle installée.
class MiseAJour {
  MiseAJour({required this.ouvrirAppTester});

  /// Ouvre App Tester ; faux s'il n'est pas sur le téléphone (CA-3).
  final Future<bool> Function() ouvrirAppTester;

  int? _installee;
  int? _publiee;
  String _nomPublie = '';
  var _figee = false;
  var _annoncee = false;

  /// La version de l'application : son nom (« 1.0.0 ») et son numéro (le nombre après « + »). Seul le numéro sert à la
  /// comparaison ; le nom affiché est celui de la version publiée (T-21).
  void installee(String nom, int numero) => _installee = numero;

  /// Un numéro publié dans Remote Config, avec son [nom] s'il est publié (T-21) : celui gardé de l'ouverture
  /// précédente, puis la réponse du jour. La dernière réponse compte (un numéro remis en place après un essai). Après
  /// l'accueil, plus rien ne change (CA-4).
  void publiee(int numero, {String nom = ''}) {
    if (_figee) return;
    _publiee = numero;
    _nomPublie = nom.trim();
  }

  /// « Version 1.2.0 (7) disponible » quand une version plus récente est connue (CA-2, CA-6, T-21 CA-2) ; « Nouvelle
  /// version disponible » si son nom n'est pas publié (T-21 CA-3) ; sinon null.
  String? get disponible {
    final (installee, publiee) = (_installee, _publiee);
    if (installee == null || publiee == null || publiee <= installee) return null;
    return _nomPublie.isEmpty ? 'Nouvelle version disponible' : 'Version $_nomPublie ($publiee) disponible';
  }

  /// À l'ouverture de l'accueil : ce qui est connu est figé (CA-4) ; la version disponible est rendue la première fois
  /// seulement, null ensuite (CA-5).
  String? annoncer() {
    _figee = true;
    if (_annoncee) return null;
    _annoncee = true;
    return disponible;
  }
}

/// Lance la vérification au démarrage (main.dart), sans l'attendre : seulement dans la version signée, où Firebase est
/// branché (T-13) ; ailleurs (Strata dev, tests), rien n'est demandé et null revient (CA-7).
MiseAJour? verifierMiseAJour() {
  if (!kReleaseMode || Firebase.apps.isEmpty) return null;
  final miseAJour = MiseAJour(ouvrirAppTester: ouvrirAppTester);
  unawaited(_interroger(miseAJour));
  return miseAJour;
}

/// Le numéro gardé de l'ouverture précédente d'abord, puis celui du jour. Un échec (pas de connexion, Firebase
/// injoignable) ne dit rien (CA-4). Au plus une demande par heure : le réglage de Firebase (12 h) retarderait l'alerte
/// d'une demi-journée.
Future<void> _interroger(MiseAJour miseAJour) async {
  try {
    final paquet = await PackageInfo.fromPlatform();
    miseAJour.installee(paquet.version, int.parse(paquet.buildNumber));
    final config = FirebaseRemoteConfig.instance;
    await config.setConfigSettings(
      RemoteConfigSettings(fetchTimeout: const Duration(seconds: 10), minimumFetchInterval: const Duration(hours: 1)),
    );
    await config.ensureInitialized();
    void lire() =>
        miseAJour.publiee(config.getInt(parametreDerniereVersion), nom: config.getString(parametreNomDerniereVersion));
    lire();
    await config.fetchAndActivate();
    lire();
  } catch (e) {
    debugPrint('US-44 : vérification des mises à jour impossible ($e)');
  }
}

/// Ouvre App Tester, l'application de Firebase qui installe les versions d'essai (MainActivity.kt) ; faux s'il n'est
/// pas sur le téléphone (CA-3).
Future<bool> ouvrirAppTester() async {
  try {
    return await const MethodChannel('strata/app_tester').invokeMethod<bool>('ouvrir') ?? false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}
