// US-83 : lire la clé d'accès dans un QR code, depuis le cadre de la clé des Paramètres.
// L'appareil photo est remplacé par une doublure qui rend le texte du QR code, rien (fermé), ou un refus d'accès.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/ecrans/lecture_qr_code.dart';
import 'package:strata/ecrans/parametres.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';

const cleClaude = 'sk-ant-api03-essai-0000-AB12';

void main() {
  sqfliteFfiInit();
  late Database base;
  late CoffreMemoire coffre;
  late VerificateurFactice service;
  late int lectures;

  /// Ce que rend la doublure de l'appareil photo : un texte, null (fermé sans rien lire) ou une erreur à lever.
  Object? lu;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    coffre = CoffreMemoire();
    service = VerificateurFactice();
    lectures = 0;
    lu = null;
  });
  tearDown(() => base.close());

  Future<void> ouvrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranParametres(
          depotCle: DepotCle(coffre: coffre, base: base, verificateur: service),
          depotParametres: DepotParametres(base),
          lireQrCode: (contexte) async {
            lectures++;
            if (lu case final Exception e) throw e;
            return lu as String?;
          },
        ),
      ),
    );
    await attendreBase(tester);
  }

  Finder scanner() => bouton('Scanner');

  Future<void> toucherScanner(WidgetTester tester) async {
    await tester.ensureVisible(scanner());
    await tester.pumpAndSettle();
    await tester.tap(scanner());
    await attendreBase(tester);
  }

  testWidgets('US-83 CA-1 : sous le champ de la clé, un bouton « Scanner » à contour, icône de QR code', (
    tester,
  ) async {
    await ouvrir(tester);
    expect(scanner(), findsOneWidget);
    expect(tester.widget(scanner()), isA<OutlinedButton>(), reason: 'action secondaire : contour marine');
    expect(find.descendant(of: scanner(), matching: find.byIcon(Icons.qr_code_scanner)), findsOneWidget);
    expect(
      tester.getRect(scanner()).top,
      greaterThan(tester.getRect(find.byType(TextField)).bottom),
      reason: 'sous le champ',
    );
    await toucherScanner(tester);
    expect(lectures, 1, reason: 'ouvre l’appareil photo');
  });

  testWidgets('US-83 CA-2 : le QR code lu remplit le champ et la clé est vérifiée comme une clé collée', (
    tester,
  ) async {
    lu = '  $cleClaude\n';
    await ouvrir(tester);
    await toucherScanner(tester);
    expect(service.appels.single, (cleClaude, Fournisseur.claude), reason: 'vérifiée auprès de Claude');
    expect(coffre.contenu.values.join(), contains(cleClaude));
    expect(find.text('Clé vérifiée et enregistrée.'), findsOneWidget);
  });

  testWidgets('US-83 CA-3 : un QR code sans clé est dit en une phrase, sans appeler de service', (tester) async {
    lu = 'https://exemple.fr/menu';
    await ouvrir(tester);
    await toucherScanner(tester);
    expect(find.text('Ce QR code ne contient pas de clé d’accès.'), findsOneWidget);
    expect(service.appels, isEmpty);
    expect(coffre.contenu, isEmpty);
    expect(find.text('https://exemple.fr/menu'), findsNothing, reason: 'le champ n’est pas rempli');
  });

  testWidgets('US-83 CA-3 : l’accès à l’appareil photo refusé est dit en une phrase', (tester) async {
    lu = const AppareilPhotoRefuse();
    await ouvrir(tester);
    await toucherScanner(tester);
    expect(
      find.text(
        'Strata n’a pas accès à l’appareil photo : autorisez-le dans les réglages d’Android, ou collez la clé.',
      ),
      findsOneWidget,
    );
    expect(service.appels, isEmpty);
  });

  testWidgets('US-83 CA-3 : l’appareil photo fermé sans rien lire ne change rien', (tester) async {
    await ouvrir(tester);
    await toucherScanner(tester);
    expect(lectures, 1);
    expect(service.appels, isEmpty);
    expect(find.textContaining('QR code'), findsNothing, reason: 'aucun message');
  });

  testWidgets('US-83 CA-3 : une clé déjà enregistrée reste en place si le QR code ne contient pas de clé', (
    tester,
  ) async {
    await DepotCle(coffre: coffre, base: base, verificateur: service).enregistrer(cleClaude);
    lu = 'bonjour';
    await ouvrir(tester);
    await deplier(tester, 'Intelligence artificielle');
    await tester.tap(find.byKey(const ValueKey('cadre-cle')));
    await tester.pumpAndSettle();
    await toucherScanner(tester);
    expect(
      find.text('Ce QR code ne contient pas de clé d’accès. Votre clé actuelle (•••• AB12) reste en place.'),
      findsOneWidget,
    );
  });

  testWidgets('US-83 CA-4 : le lecteur d’écran lit le bouton', (tester) async {
    final semantique = tester.ensureSemantics();
    await ouvrir(tester);
    expect(find.bySemanticsLabel(RegExp('Lire la clé dans un QR code')), findsOneWidget);
    expect(tester.getSemantics(scanner()).label, contains('Lire la clé dans un QR code'));
    semantique.dispose();
  });

  test('US-83 CA-1 : la version d’usage déclare l’appareil photo', () {
    final manifeste = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifeste, contains('android.permission.CAMERA'));
  });
}
