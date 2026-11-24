// Vérifications du socle qui portent sur les fichiers du projet (polices, icône, version d'Android, séparation des bases).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('T-02 CA-3 : les polices sont incluses dans l’application, pas téléchargées (ENF-01)', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    const polices = [
      'assets/polices/DidactGothic-Regular.ttf',
      'assets/polices/AtkinsonHyperlegible-Regular.ttf',
      'assets/polices/AtkinsonHyperlegible-Bold.ttf',
    ];
    for (final police in polices) {
      expect(File(police).existsSync(), isTrue, reason: '$police absent');
      expect(pubspec, contains(police), reason: '$police non déclaré dans pubspec.yaml');
    }
    expect(pubspec, contains('family: Didact Gothic'));
    expect(pubspec, contains('family: Atkinson Hyperlegible'));
    expect(pubspec, isNot(contains('google_fonts')), reason: 'aucune police téléchargée');
  });

  test('T-02 CA-5 : l’icône de l’application est la toque sur tuile blanche', () {
    const res = 'android/app/src/main/res';
    final adaptative = File('$res/mipmap-anydpi-v26/ic_launcher.xml');
    expect(adaptative.existsSync(), isTrue, reason: 'icône adaptative absente');
    expect(adaptative.readAsStringSync(), contains('@color/ic_launcher_background'));
    expect(File('$res/values/colors.xml').readAsStringSync().toUpperCase(), contains('#FFFFFF'));
    for (final densite in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi']) {
      expect(File('$res/mipmap-$densite/ic_launcher.png').existsSync(), isTrue, reason: densite);
    }
  });

  test('T-02 DT-02 : l’application demande Android 13 ou plus récent (API 33)', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('minSdk = 33'));
  });

  test('T-04 CA-6 : les versions de développement et de profil sont des applications à part', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('applicationIdSuffix = ".debug"'));
    expect(gradle, contains('resValue("string", "app_name", "Strata dev")'));
    // La construction profile (mesure des performances) est elle aussi à part, sinon elle remplacerait « Strata ».
    expect(gradle, contains('applicationIdSuffix = ".profile"'));
    expect(gradle, contains('resValue("string", "app_name", "Strata profil")'));
    expect(gradle, contains('resValue("string", "app_name", "Strata")'));
    final manifeste = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifeste, contains('android:label="@string/app_name"'));
  });

  test('T-04 CA-6 : les tests de bout en bout ont leur propre base', () {
    final script = File('scripts/tests-telephone.sh').readAsStringSync();
    expect(script, contains('--dart-define=STRATA_BASE=strata_test.db'));
    // Sinon flutter test désinstalle la version d'usage réel (fr.strata.strata) après les tests.
    expect(script, contains('--no-uninstall'));
  });
}
