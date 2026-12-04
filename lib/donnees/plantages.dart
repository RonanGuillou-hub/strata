// Rapports de plantage (T-13) : Firebase Crashlytics, dans la version signée seulement (CA-3). Chaque erreur passe par
// le filtre du rapport (CA-2) ; l'écran ouvert accompagne le rapport (CA-1).
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../regles/rapport_plantage.dart';

export '../regles/rapport_plantage.dart' show PlantageStrata;

/// Ce qui reçoit les rapports : Crashlytics, ou un espion dans les tests.
abstract class Rapporteur {
  Future<void> erreur(PlantageStrata plantage, StackTrace? pile, {bool fatale = false});

  /// L'écran ouvert, joint aux rapports suivants.
  void ecran(String nom);
}

class RapporteurCrashlytics implements Rapporteur {
  RapporteurCrashlytics(this._crashlytics);
  final FirebaseCrashlytics _crashlytics;

  @override
  Future<void> erreur(PlantageStrata plantage, StackTrace? pile, {bool fatale = false}) =>
      _crashlytics.recordError(plantage, pile, fatal: fatale);

  @override
  void ecran(String nom) => _crashlytics.setCustomKey('ecran', nom);
}

/// Branche les rapports au démarrage (main.dart) : seulement dans la version signée (`flutter build apk --release`),
/// où Firebase est configuré ; ailleurs (Strata dev, Strata profil, tests), rien n'est branché et null revient
/// (CA-3). Toute erreur imprévue, du framework ou d'un traitement en cours, part alors filtrée (CA-1, CA-2).
Future<Rapporteur?> brancherRapports() async {
  if (!kReleaseMode) return null;
  try {
    await Firebase.initializeApp();
    final crashlytics = FirebaseCrashlytics.instance;
    await crashlytics.setCrashlyticsCollectionEnabled(true);
    final rapporteur = RapporteurCrashlytics(crashlytics);
    FlutterError.onError = (details) => rapporteur.erreur(rapportDe(details.exception), details.stack);
    PlatformDispatcher.instance.onError = (erreur, pile) {
      rapporteur.erreur(rapportDe(erreur), pile, fatale: true);
      return true;
    };
    return rapporteur;
  } catch (e) {
    // Sans configuration Firebase (dépôt cloné sans google-services.json) : l'application marche, sans rapports.
    debugPrint('T-13 : rapports de plantage indisponibles ($e)');
    return null;
  }
}

/// Nomme l'écran ouvert à chaque changement d'écran (CA-1) : le nom de la route, sinon le type de l'écran construit
/// par la route (« EcranSeance ») ; l'écran d'accueil (route « / ») s'appelle « Accueil ». Les fenêtres et volets ne
/// changent pas l'écran nommé.
class ObservateurEcrans extends NavigatorObserver {
  ObservateurEcrans(this._rapporteur);
  final Rapporteur _rapporteur;

  void _nommer(Route<dynamic>? route) {
    if (route is! PageRoute) return;
    final nom = route.settings.name;
    if (nom == '/') return _rapporteur.ecran('Accueil');
    if (nom != null) return _rapporteur.ecran(nom);
    final contexte = route.navigator?.context;
    if (route is MaterialPageRoute && contexte != null) {
      _rapporteur.ecran(route.builder(contexte).runtimeType.toString());
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _nommer(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _nommer(previousRoute);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _nommer(previousRoute);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => _nommer(newRoute);
}
