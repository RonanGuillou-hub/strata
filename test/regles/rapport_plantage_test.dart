// T-13 : ce qu'un rapport de plantage emporte. Ni contenu de cours, ni clé d'accès, ni adresse (CA-2) ; l'écran
// ouvert (CA-1) ; rien hors de la version signée (CA-3).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strata/donnees/plantages.dart';
import 'package:strata/regles/rapport_plantage.dart';

class _RapporteurEspion implements Rapporteur {
  final ecrans = <String>[];
  final erreurs = <PlantageStrata>[];

  @override
  void ecran(String nom) => ecrans.add(nom);

  @override
  Future<void> erreur(PlantageStrata plantage, StackTrace? pile, {bool fatale = false}) async => erreurs.add(plantage);
}

class EcranEssai extends StatelessWidget {
  const EcranEssai({super.key});
  @override
  Widget build(BuildContext context) => const Text('essai');
}

void main() {
  group('T-13 CA-2 : le rapport ne contient rien du cours, ni clé, ni adresse', () {
    test('T-13 CA-2 : les textes entre guillemets (question, réponse, section) sont retirés', () {
      final m = nettoyerMessage(
        'FormatException: Unexpected character in "Qu\'est-ce que la régression logistique ?" '
        'et « La sigmoïde de la combinaison linéaire » puis \'la section 3\'',
      );
      expect(m, isNot(contains('régression')));
      expect(m, isNot(contains('sigmoïde')));
      expect(m, isNot(contains('section 3')));
      expect(m, startsWith('FormatException: Unexpected character in'));
    });

    test('T-13 CA-2 : les valeurs d’une requête à la base (args [...]) sont retirées', () {
      final m = nettoyerMessage(
        "DatabaseException(UNIQUE constraint failed) sql 'UPDATE carte SET question = ? WHERE carte_id = ?' "
        'args [Quelle est la dérivée de la sigmoïde ?, 42]',
      );
      expect(m, isNot(contains('dérivée')));
      expect(m, isNot(contains('UPDATE carte')));
      expect(m, contains('UNIQUE constraint failed'));
    });

    test('T-13 CA-2 : une clé d’accès Claude ou Mistral, et toute longue suite de caractères, sont masquées', () {
      final m = nettoyerMessage(
        'ClientException: 401 for sk-ant-api03-AbCdEfGhIjKlMnOpQrStUvWxYz0123456789 '
        'or mstrl_9f8e7d6c5b4a39281706f5e4d3c2b1a0 or Bearer QWxhZGRpbjpvcGVuIHNlc2FtZTEyMzQ1Njc4OTA',
      );
      expect(m, isNot(contains('sk-ant-api03')));
      expect(m, isNot(contains('mstrl_9f8e')));
      expect(m, isNot(contains('QWxhZGRpbjpv')));
      expect(m, contains('[clé]'));
    });

    test('T-13 CA-2 : une adresse e-mail est masquée', () {
      final m = nettoyerMessage('Erreur pour prenom.nom@exemple.fr pendant l’envoi');
      expect(m, isNot(contains('exemple.fr')));
      expect(m, contains('[adresse]'));
    });

    test('T-13 CA-2 : un message long est coupé à 200 caractères, sur une ligne', () {
      final m = nettoyerMessage('StateError: ${'mot ' * 200}\nsuite');
      expect(m.length, lessThanOrEqualTo(200));
      expect(m, isNot(contains('\n')));
    });

    test('T-13 CA-2 : le rapport garde le type de l’erreur et le message nettoyé, rien d’autre', () {
      final p = rapportDe(FormatException('Mauvaise carte « Quelle est la capitale ? »'));
      expect(p.type, 'FormatException');
      expect(p.message, isNot(contains('capitale')));
      expect(p.toString(), '${p.type}: ${p.message}');
    });
  });

  testWidgets('T-13 CA-1 : l’écran ouvert est nommé dans le rapport, à chaque changement d’écran', (tester) async {
    final espion = _RapporteurEspion();
    final cle = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: cle, navigatorObservers: [ObservateurEcrans(espion)], home: const Text('accueil')),
    );
    cle.currentState!.push(MaterialPageRoute<void>(builder: (_) => const EcranEssai()));
    await tester.pumpAndSettle();
    expect(espion.ecrans.last, 'EcranEssai');
    cle.currentState!.pop();
    await tester.pumpAndSettle();
    expect(espion.ecrans.last, 'Accueil');
  });

  test('T-13 CA-3 : hors de la version signée (tests, Strata dev), aucun rapporteur n’est branché', () async {
    expect(await brancherRapports(), isNull);
  });
}
