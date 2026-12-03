// Test de bout en bout : il lance la vraie application sur le téléphone.
// Commande : scripts/tests-telephone.sh (voir docs/tests.md), qui construit « Strata dev » avec sa base de test.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/ecrans/accueil.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:material_ui/material_ui.dart';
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

  /// Attend qu'un élément s'affiche : sur le téléphone, la base répond en vrai temps, après le premier
  /// pumpAndSettle (l'accueil charge la liste des cours après coup). Échoue au bout de [delai].
  Future<void> attendre(WidgetTester tester, Finder element, {Duration delai = const Duration(seconds: 10)}) async {
    final fin = DateTime.now().add(delai);
    while (element.evaluate().isEmpty) {
      if (DateTime.now().isAfter(fin)) fail('Toujours pas affiché après ${delai.inSeconds} s : $element');
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('T-03 CA-4 : l’application démarre sur le téléphone et affiche l’accueil', (tester) async {
    application.main();
    await attendre(tester, find.byType(EcranAccueil));
    await tester.pumpAndSettle(); // fin du fondu depuis l'écran de lancement (T-10)

    expect(find.byType(EcranAccueil), findsOneWidget);
    expect(find.text('Apprendre par étapes'), findsOneWidget);
  });

  testWidgets('T-04 CA-1 : au démarrage, la base du téléphone a ses 14 tables et ses valeurs de départ', (
    tester,
  ) async {
    application.main();
    await attendre(tester, find.byType(EcranAccueil));
    await tester.pumpAndSettle();

    final base = await ouvrirBase();
    final tables = await base.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name != 'android_metadata'",
    );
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

  testWidgets('US-01 CA-2 : sur le téléphone, « + », un nom, « Créer » : le cours apparaît sur l’accueil', (
    tester,
  ) async {
    application.main();
    await attendre(tester, find.byType(EcranAccueil));
    await attendre(tester, find.byTooltip('Ajouter un cours'));

    await tester.tap(find.byTooltip('Ajouter un cours'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Nom du cours'), 'Python');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await attendre(tester, find.text('Ajouter module'));
    await tester.tap(find.byType(BackButton)); // la fiche du cours reste ouverte après l'enregistrement (US-38 CA-3)
    await attendre(tester, find.text('Mes cours'));
    await tester.pumpAndSettle(); // fin de l'animation de fermeture de la fiche

    expect(find.text('Python'), findsOneWidget);
    expect(find.text('Mes cours'), findsOneWidget);
  });

  testWidgets('US-02 CA-6 : sur le téléphone, ouvrir le cours et y créer un module', (tester) async {
    // Suite du test précédent : le cours « Python » existe déjà dans la base de test.
    application.main();
    await attendre(tester, find.byType(EcranAccueil));
    await attendre(tester, find.text('Python'));
    await tester.tap(find.text('Python'));
    await attendre(tester, find.byTooltip('Ajouter un module'));
    await tester.pumpAndSettle(); // fin de l'animation d'ouverture de l'écran

    await tester.tap(find.byTooltip('Ajouter un module'));
    await attendre(tester, find.widgetWithText(TextField, 'Nom du module'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Nom du module'), 'Bases du langage');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Créer'));
    await attendre(tester, find.text('Bases du langage'));
    await tester.pumpAndSettle();

    expect(find.text('Nouveau module'), findsNothing);
    expect(find.byIcon(Icons.drag_indicator), findsOneWidget, reason: 'module en préparation : poignée');
  });

  testWidgets('US-21 CA-1 : sur le téléphone, le coffre sécurisé d’Android garde et rend un secret', (tester) async {
    const coffre = CoffreAndroid();
    const nom = 'essai_coffre_us21';
    await coffre.ecrire(nom, 'secret-essai-1234');
    expect(await coffre.lire(nom), 'secret-essai-1234');
    await coffre.ecrire(nom, 'secret-essai-5678');
    expect(await coffre.lire(nom), 'secret-essai-5678', reason: 'remplacé');
    await coffre.effacer(nom);
    expect(await coffre.lire(nom), isNull);
  });
}
