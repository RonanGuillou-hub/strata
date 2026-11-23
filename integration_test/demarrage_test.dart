// Test de bout en bout : il lance la vraie application sur le téléphone.
// Commande : scripts/tests-telephone.sh (voir docs/tests.md).
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:strata/ecrans/accueil.dart';
import 'package:strata/main.dart' as application;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('T-03 CA-4 : l’application démarre sur le téléphone et affiche l’accueil',
      (tester) async {
    application.main();
    await tester.pumpAndSettle();

    expect(find.byType(EcranAccueil), findsOneWidget);
    expect(find.text('Apprendre par étapes'), findsOneWidget);
  });
}
