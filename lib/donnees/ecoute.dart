// La reconnaissance vocale d'Android (US-65) : écouter l'apprenant lire une phrase. Code natif : Ecoute.kt.
import 'package:flutter/services.dart';

/// Les langues que le téléphone ne sait pas reconnaître ; [ecouteImpossible] : il n'en reconnaît aucune, ou le micro
/// est refusé. L'exercice à voix haute n'est alors pas proposé (US-65 CA-7).
final languesSansEcoute = <String>{};
var ecouteImpossible = false;

/// Pourquoi une écoute n'a rien donné.
enum EchecEcoute { rien, micro, connexion, langue, annulee, echec }

/// Ce que le téléphone a compris, et l'enregistrement à réécouter ; ou l'échec.
typedef ResultatEcoute = ({String texte, String? son, EchecEcoute? echec});

class Ecoute {
  const Ecoute();
  static const _canal = MethodChannel('strata/ecoute');

  /// La reconnaissance vocale existe-t-elle sur ce téléphone ? null si on ne peut pas le savoir (tests).
  Future<bool?> disponible() async {
    final oui = await _appeler<bool>('disponible');
    if (oui == false) ecouteImpossible = true;
    return oui;
  }

  /// Écoute une phrase dans la [langue] (Android demande le micro la première fois). [debut] : le micro est ouvert ;
  /// [partiel] : ce qui est compris à mesure. Finit seule après un silence, ou par [finir].
  Future<ResultatEcoute> ecouter(
    String langue, {
    required void Function() debut,
    required void Function(String texte) partiel,
  }) async {
    _canal.setMethodCallHandler((appel) async {
      if (appel.method == 'debut') debut();
      if (appel.method == 'partiel') partiel(appel.arguments as String);
    });
    final r = await _appeler<Map<Object?, Object?>>('ecouter', {'langue': langue});
    final texte = r?['texte'] as String?;
    if (texte != null) return (texte: texte, son: r!['son'] as String?, echec: null);
    final echec = EchecEcoute.values.where((e) => e.name == r?['erreur']).firstOrNull ?? EchecEcoute.echec;
    if (echec == EchecEcoute.micro) ecouteImpossible = true;
    if (echec == EchecEcoute.langue) languesSansEcoute.add(langue);
    return (texte: '', son: null, echec: echec);
  }

  Future<void> finir() => _appeler<void>('finir');
  Future<void> annuler() => _appeler<void>('annuler');

  /// Fait entendre un enregistrement ; faux s'il n'est plus là.
  Future<bool> rejouer(String son) async => await _appeler<bool>('rejouer', {'son': son}) ?? false;
  Future<void> arreterSon() => _appeler<void>('arreterSon');

  /// Efface les enregistrements.
  Future<void> effacer() => _appeler<void>('effacer');

  Future<T?> _appeler<T>(String methode, [Map<String, Object>? arguments]) async {
    try {
      return await _canal.invokeMethod<T>(methode, arguments);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
