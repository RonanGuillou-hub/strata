// US-44 : ce que Strata sait d'une version plus récente, à l'ouverture. Règles sans Firebase ni écran.
import 'package:flutter_test/flutter_test.dart';
import 'package:strata/donnees/mise_a_jour.dart';

void main() {
  MiseAJour installee5() => MiseAJour(ouvrirAppTester: () async => false)..installee('1.0.0', 5);

  test('US-44 CA-2 : un numéro publié plus grand que celui de l’application, une version est disponible', () {
    final m = installee5()..publiee(6, nom: '1.0.0');
    expect(m.disponible, 'Version 1.0.0 (6) disponible');
  });

  test('US-44 CA-2 : un numéro publié égal ou plus petit, rien n’est disponible', () {
    expect((installee5()..publiee(5)).disponible, isNull);
    expect((installee5()..publiee(4)).disponible, isNull);
    expect(installee5().disponible, isNull);
  });

  test('US-44 CA-2 : la dernière réponse compte (le numéro remis en place après un essai)', () {
    final m = installee5()
      ..publiee(9)
      ..publiee(5);
    expect(m.disponible, isNull);
  });

  test('US-44 CA-4 : sans le numéro de l’application, rien n’est disponible', () {
    final m = MiseAJour(ouvrirAppTester: () async => false)..publiee(6);
    expect(m.disponible, isNull);
  });

  test('US-44 CA-4 : une réponse arrivée après l’accueil ne change rien à cette ouverture', () {
    final m = installee5();
    expect(m.annoncer(), isNull);
    m.publiee(6);
    expect(m.disponible, isNull);
  });

  test('US-44 CA-5 : la version disponible s’annonce une seule fois par ouverture', () {
    final m = installee5()..publiee(6, nom: '1.0.0');
    expect(m.annoncer(), 'Version 1.0.0 (6) disponible');
    expect(m.annoncer(), isNull);
    expect(m.disponible, 'Version 1.0.0 (6) disponible', reason: '« À propos » la montre toujours (CA-6)');
  });

  test('US-44 CA-7 : dans les tests (pas la version signée), rien n’est demandé à Remote Config', () {
    expect(verifierMiseAJour(), isNull);
  });

  test('T-21 CA-2 : la version disponible porte le nom publié, pas celui de la version installée', () {
    final m = installee5()..publiee(7, nom: '1.2.0');
    expect(m.disponible, 'Version 1.2.0 (7) disponible');
  });

  test('T-21 CA-3 : sans nom publié, « Nouvelle version disponible », sans nom faux', () {
    expect((installee5()..publiee(7)).disponible, 'Nouvelle version disponible');
    expect((installee5()..publiee(7, nom: ' ')).disponible, 'Nouvelle version disponible');
  });
}
