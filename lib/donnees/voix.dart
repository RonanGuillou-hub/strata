// La voix du téléphone (US-52, US-69) : la synthèse vocale d'Android, sans connexion. Code natif : Voix.kt.
import 'package:flutter/services.dart';

/// Les langues dont on sait qu'elles n'ont pas de voix sur ce téléphone : leurs dictées ne sont pas proposées (US-53
/// CA-2). Tenu à jour à chaque [Voix.disponible].
final languesSansVoix = <String>{};

/// Une voix installée sur le téléphone : son identifiant (« moteur|nom ») et son nom affiché (« Britannique 2 »).
typedef VoixInstallee = ({String id, String nom});

/// L'accent d'une voix, d'après sa langue et son pays.
const _accents = {
  'en': {
    'GB': 'Britannique',
    'US': 'Américaine',
    'AU': 'Australienne',
    'IN': 'Indienne',
    'NG': 'Nigériane',
    'CA': 'Canadienne',
    'IE': 'Irlandaise',
    'ZA': 'Sud-africaine',
    'NZ': 'Néo-zélandaise',
  },
  'es': {'ES': 'Espagnole', 'MX': 'Mexicaine', 'US': 'Américaine', 'AR': 'Argentine', 'CO': 'Colombienne'},
  'de': {'DE': 'Allemande', 'AT': 'Autrichienne', 'CH': 'Suisse'},
  'it': {'IT': 'Italienne', 'CH': 'Suisse'},
};

/// La phrase lue pour comparer les voix (US-69 CA-2).
const _phrases = {
  'en': 'Good morning! I’d like a glass of water, please.',
  'es': '¡Buenos días! Quisiera un vaso de agua, por favor.',
  'de': 'Guten Morgen! Ich hätte gern ein Glas Wasser, bitte.',
  'it': 'Buongiorno! Vorrei un bicchiere d’acqua, per favore.',
};

String phraseDEssai(String langue) => _phrases[langue] ?? _phrases['en']!;

/// Nomme les voix par leur accent (US-69 CA-2), dans l'ordre du tableau des accents ; numérotées quand un accent en a
/// plusieurs.
List<VoixInstallee> nommerVoix(String langue, List<({String id, String pays})> voix) {
  final accents = _accents[langue] ?? const {};
  final ordre = accents.keys.toList();
  int rang(String pays) => ordre.contains(pays) ? ordre.indexOf(pays) : ordre.length;
  final parPays = <String, List<String>>{};
  for (final v in voix) {
    (parPays[v.pays] ??= []).add(v.id);
  }
  final pays = parPays.keys.toList()..sort((a, b) => rang(a) != rang(b) ? rang(a).compareTo(rang(b)) : a.compareTo(b));
  return [
    for (final p in pays)
      for (final (i, id) in (parPays[p]!..sort()).indexed)
        (
          id: id,
          nom: [accents[p] ?? (p.isEmpty ? 'Autre' : 'Autre ($p)'), if (parPays[p]!.length > 1) '${i + 1}'].join(' '),
        ),
  ];
}

class Voix {
  const Voix();
  static const _canal = MethodChannel('strata/voix');

  /// Une voix qui marche sans connexion est-elle installée pour cette langue (code ISO 639-1) ? null si on ne peut pas
  /// le savoir (hors d'Android, comme dans les tests).
  Future<bool?> disponible(String langue) async {
    final oui = await _appeler<bool>('disponible', {'langue': langue});
    if (oui == false) {
      languesSansVoix.add(langue);
    } else if (oui == true) {
      languesSansVoix.remove(langue);
    }
    return oui;
  }

  /// Les voix de la langue installées sur le téléphone, de tous ses moteurs (US-69 CA-2) ; vide si on ne peut pas le
  /// savoir.
  Future<List<VoixInstallee>> lister(String langue) async {
    final voix = await _appeler<List<Object?>>('lister', {'langue': langue}) ?? const [];
    return nommerVoix(langue, [
      for (final v in voix.cast<Map<Object?, Object?>>()) (id: v['id']! as String, pays: v['pays']! as String),
    ]);
  }

  /// Lit [texte], à la place de ce qui se lisait déjà, avec la [voix] choisie si elle est encore là, et lentement si
  /// [lente] (US-69) ; faux si la lecture n'a pas pu commencer.
  Future<bool> lire(String texte, {required String langue, String? voix, bool lente = false}) async =>
      await _appeler<bool>('lire', {'texte': texte, 'langue': langue, 'voix': ?voix, if (lente) 'lente': true}) ??
      false;

  Future<void> arreter() => _appeler<bool>('arreter');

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
