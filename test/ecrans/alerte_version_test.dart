// US-44 : à l'ouverture, l'accueil prévient d'une version plus récente, et « À propos » la rappelle.
// La réponse de Remote Config et App Tester sont remplacés par des doublures.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/mise_a_jour.dart';
import 'package:strata/ecrans/parametres.dart';
import 'package:strata/theme/couleurs_strata.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late int appTesterOuvert;
  late bool appTesterPresent;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    appTesterOuvert = 0;
    appTesterPresent = true;
  });
  tearDown(() => base.close());

  /// Strata installée en 1.0.0 (5) ; Remote Config a répondu [publiee] avant l'accueil.
  MiseAJour miseAJour(int publiee, {String nom = '1.0.0'}) =>
      MiseAJour(
          ouvrirAppTester: () async {
            if (appTesterPresent) appTesterOuvert++;
            return appTesterPresent;
          },
        )
        ..installee('1.0.0', 5)
        ..publiee(publiee, nom: nom);

  Future<void> lancer(WidgetTester tester, MiseAJour? m) async {
    await tester.pumpWidget(
      StrataApp(base: base, coffre: CoffreMemoire(), verificateur: VerificateurFactice(), miseAJour: m),
    );
    await attendreBase(tester);
  }

  final message = find.text('Une nouvelle version de Strata est disponible.');
  Finder dansNotification(Finder f) => find.descendant(of: find.byType(SnackBar), matching: f);

  testWidgets('US-44 CA-2 : une version plus récente, l’accueil le dit en ambre, avec « Installer »', (tester) async {
    await lancer(tester, miseAJour(6));
    expect(message, findsOneWidget);
    expect(find.byKey(const ValueKey('notification-avertissement')), findsOneWidget);
    expect(tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor, CouleursStrata.ambre);
    expect(dansNotification(bouton('Installer')), findsOneWidget);
  });

  testWidgets('US-44 CA-2 : la même version, ou rien de connu, l’accueil ne dit rien', (tester) async {
    await lancer(tester, miseAJour(5));
    expect(find.byType(SnackBar), findsNothing);
    await lancer(tester, null);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('US-44 CA-2 : la notification reste 6 s, le temps de lire et de décider', (tester) async {
    await lancer(tester, miseAJour(6));
    expect(tester.widget<SnackBar>(find.byType(SnackBar)).duration, const Duration(seconds: 6));
  });

  testWidgets('US-44 CA-3 : « Installer » ouvre App Tester', (tester) async {
    await lancer(tester, miseAJour(6));
    await tester.tap(dansNotification(bouton('Installer')));
    await tester.pumpAndSettle();
    expect(appTesterOuvert, 1);
    expect(find.text('Ouvrez l’e-mail de Firebase pour l’installer.'), findsNothing);
  });

  testWidgets('US-44 CA-3 : sans App Tester sur le téléphone, la notification renvoie à l’e-mail de Firebase', (
    tester,
  ) async {
    appTesterPresent = false;
    await lancer(tester, miseAJour(6));
    await tester.tap(dansNotification(bouton('Installer')));
    await tester.pumpAndSettle();
    expect(find.text('Ouvrez l’e-mail de Firebase pour l’installer.'), findsOneWidget);
    expect(find.byKey(const ValueKey('notification-avertissement')), findsOneWidget);
  });

  testWidgets('US-44 CA-5 : de retour sur l’accueil, la notification ne revient pas', (tester) async {
    await lancer(tester, miseAJour(6));
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect(message, findsNothing);
    await tester.tap(find.byTooltip('Paramètres'));
    await attendreBase(tester);
    Navigator.of(tester.element(find.byType(EcranParametres))).pop();
    await attendreBase(tester);
    expect(message, findsNothing);
  });

  group('US-44 CA-6 : « À propos »', () {
    Future<void> aPropos(WidgetTester tester, MiseAJour m) async {
      await lancer(tester, m);
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Paramètres'));
      await attendreBase(tester);
    }

    final ligne = find.byKey(const ValueKey('version-disponible'));

    testWidgets('US-44 CA-6 : une ligne ambre « Version 1.0.0 (6) disponible », avec « Installer »', (tester) async {
      await aPropos(tester, miseAJour(6));
      expect(find.descendant(of: ligne, matching: find.text('Version 1.0.0 (6) disponible')), findsOneWidget);
      final fond = tester.widget<Container>(find.descendant(of: ligne, matching: find.byType(Container)).first);
      expect((fond.decoration! as BoxDecoration).color, CouleursStrata.ambre);
      expect(tester.getTopLeft(ligne).dy, lessThan(120), reason: 'en tête, pas dans « À propos » replié (US-63 CA-4)');
      await tester.tap(find.descendant(of: ligne, matching: bouton('Installer')));
      await tester.pumpAndSettle();
      expect(appTesterOuvert, 1);
    });

    testWidgets('T-21 CA-2 : la ligne donne le nom et le numéro publiés', (tester) async {
      await aPropos(tester, miseAJour(7, nom: '1.2.0'));
      expect(find.descendant(of: ligne, matching: find.text('Version 1.2.0 (7) disponible')), findsOneWidget);
    });

    testWidgets('T-21 CA-3 : sans nom publié, la ligne dit « Nouvelle version disponible »', (tester) async {
      await aPropos(tester, miseAJour(7, nom: ''));
      expect(find.descendant(of: ligne, matching: find.text('Nouvelle version disponible')), findsOneWidget);
    });

    testWidgets('US-44 CA-6 : sans version plus récente, pas de ligne', (tester) async {
      await aPropos(tester, miseAJour(5));
      expect(ligne, findsNothing);
    });
  });
}
