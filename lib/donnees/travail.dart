// Une génération déclarée à Android comme un travail en cours (US-67) : sans cela, Android ferme les connexions de
// Strata dès qu'elle quitte l'écran, et la génération échoue.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Le travail en cours, vu par la génération ; remplacé par une doublure dans les tests.
abstract interface class Travail {
  void commencer();

  /// [faites] cartes rédigées, sur [total] prévues s'il est connu (US-67 CA-5).
  void avancer(int faites, {int? total});
  void terminer();

  /// Strata a quitté l'écran depuis [commencer].
  bool get horsEcran;
}

/// Service au premier plan d'Android (TravailService.kt) : une notification « Création des cartes » tant qu'il dure.
class TravailAndroid implements Travail {
  static const _canal = MethodChannel('strata/travail');
  AppLifecycleListener? _ecouteur;

  @override
  bool horsEcran = false;

  @override
  void commencer() {
    horsEcran = false;
    _ecouteur ??= AppLifecycleListener(onHide: () => horsEcran = true);
    unawaited(_dire('commencer'));
  }

  @override
  void avancer(int faites, {int? total}) => unawaited(_dire('avancer', {'faites': faites, 'total': total ?? 0}));

  @override
  void terminer() {
    _ecouteur?.dispose();
    _ecouteur = null;
    unawaited(_dire('terminer'));
  }

  /// Sans service (tests, refus d'Android), la génération continue quand même.
  Future<void> _dire(String methode, [Map<String, int>? arguments]) async {
    try {
      await _canal.invokeMethod<void>(methode, arguments);
    } on MissingPluginException {
      return;
    } on PlatformException catch (e) {
      debugPrint('US-67 : $methode refusé : ${e.message}');
    }
  }
}
