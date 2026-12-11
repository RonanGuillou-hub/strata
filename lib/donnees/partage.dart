// Le texte qu'une autre application partage avec Strata (US-55). Code natif : PartageActivity.kt, MainActivity.kt.
import 'package:flutter/services.dart';

class Partage {
  const Partage();
  static const _canal = MethodChannel('strata/partage');

  /// Appelle [arrive] quand un texte est partagé, l'application déjà ouverte.
  void ecouter(void Function() arrive) => _canal.setMethodCallHandler((appel) async {
    if (appel.method == 'arrive') arrive();
  });

  /// Le texte partagé, une seule fois ; null s'il n'y en a pas (ou hors d'Android, comme dans les tests).
  Future<String?> prendre() => _appeler<String>('prendre');

  /// Revient à l'application d'où venait le texte, avec un [message] d'Android par-dessus.
  Future<void> fermer([String? message]) => _appeler<bool>('fermer', {'message': message});

  Future<T?> _appeler<T>(String methode, [Map<String, String?>? arguments]) async {
    try {
      return await _canal.invokeMethod<T>(methode, arguments);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
