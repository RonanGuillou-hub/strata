// Vérifications du socle qui portent sur les fichiers du projet (polices, icône, version d'Android).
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

  test('T-02 CA-5 : l’icône de l’application est le bouton à tuile vert vif', () {
    const res = 'android/app/src/main/res';
    final adaptative = File('$res/mipmap-anydpi-v26/ic_launcher.xml');
    expect(adaptative.existsSync(), isTrue, reason: 'icône adaptative absente');
    expect(adaptative.readAsStringSync(), contains('@color/ic_launcher_background'));
    expect(File('$res/values/colors.xml').readAsStringSync().toUpperCase(), contains('#2BB34A'));
    for (final densite in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi']) {
      expect(File('$res/mipmap-$densite/ic_launcher.png').existsSync(), isTrue, reason: densite);
    }
  });

  test('T-02 DT-02 : l’application demande Android 13 ou plus récent (API 33)', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('minSdk = 33'));
  });
}
