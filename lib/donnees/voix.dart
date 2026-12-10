// La voix du téléphone (US-52) : la synthèse vocale d'Android, sans connexion. Code natif : Voix.kt.
import 'package:flutter/services.dart';

/// Les langues dont on sait qu'elles n'ont pas de voix sur ce téléphone : leurs dictées ne sont pas proposées (US-53
/// CA-2). Tenu à jour à chaque [Voix.disponible].
final languesSansVoix = <String>{};

class Voix {
  const Voix();
  static const _canal = MethodChannel('strata/voix');

  /// Une voix qui marche sans connexion est-elle installée pour cette langue (code ISO 639-1) ? null si on ne peut pas
  /// le savoir (hors d'Android, comme dans les tests).
  Future<bool?> disponible(String langue) async {
    final oui = await _appeler('disponible', {'langue': langue});
    if (oui == false) {
      languesSansVoix.add(langue);
    } else if (oui == true) {
      languesSansVoix.remove(langue);
    }
    return oui;
  }

  /// Lit [texte], à la place de ce qui se lisait déjà ; faux si la lecture n'a pas pu commencer.
  Future<bool> lire(String texte, {required String langue}) async =>
      await _appeler('lire', {'texte': texte, 'langue': langue}) ?? false;

  Future<void> arreter() => _appeler('arreter');

  Future<bool?> _appeler(String methode, [Map<String, String>? arguments]) async {
    try {
      return await _canal.invokeMethod<bool>(methode, arguments);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
