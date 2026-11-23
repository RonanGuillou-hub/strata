// Test de bout en bout : il lance la vraie application sur le téléphone.
// Commande : scripts/tests-telephone.sh (voir docs/tests.md), qui construit « Strata dev » avec sa base de test.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/ecrans/accueil.dart';
import 'package:strata/main.dart' as application;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // Garde-fou : sans la base de test, on n'efface rien.
    if (nomFichierBase != 'strata_test.db') {
      fail('Lancer par scripts/tests-telephone.sh : la base de test (STRATA_BASE) n’est pas choisie.');
    }
    // Chaque lancement part d'une base neuve (T-04 CA-6).
    await deleteDatabase(p.join(await getDatabasesPath(), nomFichierBase));
  });

  testWidgets('T-03 CA-4 : l’application démarre sur le téléphone et affiche l’accueil',
      (tester) async {
    await application.main();
    await tester.pumpAndSettle();

    expect(find.byType(EcranAccueil), findsOneWidget);
    expect(find.text('Apprendre par étapes'), findsOneWidget);
  });

  testWidgets('T-04 CA-1 : au démarrage, la base du téléphone a ses 14 tables et ses valeurs de départ',
      (tester) async {
    await application.main();
    await tester.pumpAndSettle();

    final base = await ouvrirBase();
    final tables = await base.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name != 'android_metadata'");
    expect(tables, hasLength(14));
    expect(await base.getVersion(), versionSchema);
    expect(Sqflite.firstIntValue(await base.rawQuery('SELECT COUNT(*) FROM motif_rejet')), 4);
    expect((await base.rawQuery('PRAGMA foreign_keys')).single.values.single, 1);
  });

  testWidgets('T-04 CA-6 : les tests tournent dans « Strata dev », sur leur propre base', (tester) async {
    final dossier = await getDatabasesPath();
    // L'espace de l'application de développement, pas celui de la version d'usage réel (fr.strata.strata).
    expect(dossier, contains('fr.strata.strata.debug'));
    expect(nomFichierBase, 'strata_test.db');
    expect(await databaseExists(p.join(dossier, nomFichierBase)), isTrue);
  });
}
