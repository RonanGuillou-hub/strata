import 'dart:async';
import 'dart:io';
import 'dart:ui' show AccessibilityFeatures;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/ecrans/accueil.dart';
import 'package:strata/ecrans/lancement.dart';

import '../aides/ecrans.dart';

const toque = AssetImage('assets/images/strata-toque.png');
const nom = AssetImage('assets/images/strata-nom.png');

/// Écran du Galaxy A55 : 411 × 891 dp (1080 × 2340 px, densité 2,625).
void galaxy(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

/// Largeur et hauteur en pixels d'une image PNG (lues dans son en-tête).
(int, int) taillePng(String chemin) {
  final o = File(chemin).readAsBytesSync();
  int lire(int i) => (o[i] << 24) | (o[i + 1] << 16) | (o[i + 2] << 8) | o[i + 3];
  return (lire(16), lire(20));
}

class _SansAnimations implements AccessibilityFeatures {
  const _SansAnimations();
  @override
  bool get disableAnimations => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => false;
}

void main() {
  sqfliteFfiInit();
  late Database base;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
  });
  tearDown(() => base.close());

  final lancement = find.byKey(const ValueKey('ecran-lancement'));

  testWidgets('T-10 CA-1 : la toque reste à la place de celle d’Android, le nom et la devise apparaissent dessous', (
    tester,
  ) async {
    galaxy(tester);
    final ouverture = Completer<Database>();
    await tester.pumpWidget(StrataApp.auLancement(ouvrir: () => ouverture.future));
    await tester.pump(const Duration(milliseconds: 200));

    // Toque de 114 dp centrée sur l'écran, comme l'icône de l'écran de démarrage d'Android.
    final t = tester.getRect(find.image(toque));
    expect(t.width, MarqueStrata.largeurToque);
    expect(t.center.dx, moreOrLessEquals(411 / 2, epsilon: 0.5));
    expect(t.center.dy, moreOrLessEquals(891 / 2, epsilon: 0.5));

    // Nom « Strata » (135 × 44 dp) 24 dp sous la toque, puis la devise.
    final n = tester.getRect(find.image(nom));
    expect(n.width, 135);
    expect(n.center.dx, moreOrLessEquals(411 / 2, epsilon: 0.5));
    expect(n.top, moreOrLessEquals(t.bottom + 24, epsilon: 0.5));
    final devise = find.text('Apprendre par étapes');
    expect(devise, findsOneWidget);
    expect(tester.getRect(devise).top, greaterThan(n.bottom));
    expect(tester.widget<Text>(devise).style!.fontFamily, 'Didact Gothic');
    expect(tester.getCenter(devise).dx, moreOrLessEquals(411 / 2, epsilon: 0.5));

    // Le lecteur d'écran lit le logo et la devise d'un seul tenant.
    expect(find.bySemanticsLabel('Strata. Apprendre par étapes.'), findsOneWidget);

    // Écran de démarrage d'Android : fond blanc et même toque (114 dp sur la boîte de 288 dp de l'icône).
    final styles = File('android/app/src/main/res/values-v31/styles.xml').readAsStringSync();
    expect(styles, contains('<item name="android:windowSplashScreenAnimatedIcon">@drawable/strata_demarrage</item>'));
    expect(styles, contains('<item name="android:windowSplashScreenBackground">#FFFFFF</item>'));
    final (largeur, _) = taillePng('android/app/src/main/res/drawable-xxxhdpi/strata_demarrage.png');
    expect(largeur, 288 * 4);

    ouverture.complete(base);
    await tester.pump(const Duration(seconds: 1));
    await attendreBase(tester);
  });

  testWidgets('T-10 CA-1 : la toque se replace quand la taille de l’écran arrive après la première image', (
    tester,
  ) async {
    // Au tout premier lancement, Android peut donner une vue de taille nulle pour la première image (essai du 26/11).
    tester.view.physicalSize = Size.zero;
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final ouverture = Completer<Database>();
    await tester.pumpWidget(StrataApp.auLancement(ouvrir: () => ouverture.future));
    tester.view.physicalSize = const Size(1080, 2340);
    await tester.pump();
    expect(tester.getRect(find.image(toque)).center.dy, moreOrLessEquals(891 / 2, epsilon: 0.5));
    ouverture.complete(base);
    await tester.pump(const Duration(seconds: 1));
    await attendreBase(tester);
  });

  testWidgets('T-10 CA-2 : seul l’accueil fond, l’écran de lancement reste opaque dessous', (tester) async {
    galaxy(tester);
    await tester.pumpWidget(StrataApp.auLancement(ouvrir: () async => base));
    await tester.pump(const Duration(milliseconds: 510));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(EcranAccueil), findsOneWidget);
    final fondus = tester.widgetList<FadeTransition>(
      find.ancestor(of: lancement, matching: find.byType(FadeTransition)),
    );
    expect(fondus.every((f) => f.opacity.value == 1), isTrue, reason: 'l’écran de lancement ne pâlit pas');
    await tester.pump(const Duration(milliseconds: 300));
    await attendreBase(tester);
  });

  testWidgets('T-10 CA-2 : base ouverte vite, l’accueil arrive après une demi-seconde, par un fondu', (tester) async {
    galaxy(tester);
    await tester.pumpWidget(StrataApp.auLancement(ouvrir: () async => base));
    await tester.pump(const Duration(milliseconds: 450));
    expect(lancement, findsOneWidget);
    expect(find.byType(EcranAccueil), findsNothing, reason: 'moins d’une demi-seconde');

    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(EcranAccueil), findsOneWidget);
    expect(lancement, findsOneWidget, reason: 'fondu de 250 ms en cours');
    await tester.pump(const Duration(milliseconds: 200));
    expect(lancement, findsNothing);
    await attendreBase(tester);
  });

  testWidgets('T-10 CA-2 : base longue à ouvrir, l’accueil arrive dès qu’elle est ouverte', (tester) async {
    galaxy(tester);
    await tester.pumpWidget(
      StrataApp.auLancement(ouvrir: () => Future.delayed(const Duration(milliseconds: 800), () => base)),
    );
    await tester.pump(const Duration(milliseconds: 790));
    expect(find.byType(EcranAccueil), findsNothing);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump();
    expect(find.byType(EcranAccueil), findsOneWidget, reason: 'pas de demi-seconde de plus');
    await tester.pump(const Duration(seconds: 1));
    await attendreBase(tester);
  });

  testWidgets('T-10 CA-2 : sans fondu quand le téléphone supprime les animations', (tester) async {
    galaxy(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const _SansAnimations();
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(StrataApp.auLancement(ouvrir: () async => base));
    await tester.pump(const Duration(milliseconds: 510));
    await tester.pump();
    expect(find.byType(EcranAccueil), findsOneWidget);
    expect(lancement, findsNothing);
    await attendreBase(tester);
  });

  test('T-10 CA-3 : les images du logo sont affichées à leur taille réelle ou plus petites (logo net)', () {
    const densiteGalaxy = 2.625;
    final (lToque, hToque) = taillePng('assets/images/strata-toque.png');
    expect(lToque, greaterThanOrEqualTo(MarqueStrata.largeurToque * densiteGalaxy));
    expect(hToque, greaterThanOrEqualTo(MarqueStrata.hauteurToque * densiteGalaxy));
    final (lNom, hNom) = taillePng('assets/images/strata-nom.png');
    expect(lNom, greaterThanOrEqualTo(135 * densiteGalaxy));
    expect(hNom, greaterThanOrEqualTo(MarqueStrata.hauteurNom * densiteGalaxy));
  });

  testWidgets('T-18 CA-3 : une base d’une version plus récente dit d’installer la dernière, sans « Réessayer »', (
    tester,
  ) async {
    galaxy(tester);
    await tester.pumpWidget(StrataApp.auLancement(ouvrir: () async => throw const BasePlusRecente(24, 23)));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Impossible d’ouvrir vos cours'), findsOneWidget);
    expect(
      find.text(
        'Vos données viennent d’une version plus récente de Strata. Installez la dernière version depuis App Tester.',
      ),
      findsOneWidget,
    );
    expect(bouton('Réessayer'), findsNothing);
  });

  testWidgets('T-10 CA-4 : une base qui ne s’ouvre pas affiche l’erreur et « Réessayer » relance l’ouverture', (
    tester,
  ) async {
    galaxy(tester);
    final semantique = tester.ensureSemantics();
    var essais = 0;
    await tester.pumpWidget(
      StrataApp.auLancement(
        ouvrir: () async {
          essais++;
          if (essais == 1) throw const FileSystemException('disque plein');
          return base;
        },
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Impossible d’ouvrir vos cours'), findsOneWidget);
    expect(
      find.text('Vos cours ne sont pas effacés. Réessayez ; si l’erreur revient, redémarrez le téléphone.'),
      findsOneWidget,
    );
    expect(find.text('Apprendre par étapes'), findsNothing);
    expect(find.image(toque), findsOneWidget);
    // Message annoncé par le lecteur d'écran.
    expect(
      find.ancestor(
        of: find.text('Impossible d’ouvrir vos cours'),
        matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.liveRegion == true),
      ),
      findsOneWidget,
    );
    // « Réessayer » dans la barre fixée en bas, au pouce.
    final reessayer = bouton('Réessayer');
    expect(reessayer, findsOneWidget);
    expect(tester.getRect(reessayer).bottom, greaterThan(891 - 100));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));

    await tester.tap(reessayer);
    await tester.pump();
    expect(essais, 2);
    expect(find.text('Impossible d’ouvrir vos cours'), findsNothing);
    expect(find.text('Apprendre par étapes'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(EcranAccueil), findsOneWidget);
    await attendreBase(tester);
    semantique.dispose();
  });

  testWidgets('T-10 CA-5 : une ouverture de plus de 1,5 s montre une barre de progression sous la devise', (
    tester,
  ) async {
    galaxy(tester);
    final ouverture = Completer<Database>();
    await tester.pumpWidget(StrataApp.auLancement(ouvrir: () => ouverture.future));
    await tester.pump(const Duration(milliseconds: 1400));
    expect(find.byType(LinearProgressIndicator), findsNothing);

    await tester.pump(const Duration(milliseconds: 200));
    final barre = find.byType(LinearProgressIndicator);
    expect(barre, findsOneWidget);
    expect(tester.widget<LinearProgressIndicator>(barre).semanticsLabel, 'Ouverture de vos cours');
    expect(
      find.descendant(of: lancement, matching: find.byType(Text)),
      findsOneWidget,
      reason: 'seulement la devise',
    );
    final r = tester.getRect(barre);
    expect(r.width, 160);
    expect(r.top, moreOrLessEquals(tester.getRect(find.text('Apprendre par étapes')).bottom + 24, epsilon: 0.5));

    ouverture.complete(base);
    await tester.pump(const Duration(seconds: 1));
    await attendreBase(tester);
  });

  testWidgets('T-10 CA-6 : l’accueil vide reprend le logo à la même place que l’écran de lancement', (tester) async {
    galaxy(tester);
    await tester.pumpWidget(StrataApp(base: base));
    await attendreBase(tester);

    final t = tester.getRect(find.image(toque));
    expect(t.center.dx, moreOrLessEquals(411 / 2, epsilon: 0.5));
    expect(t.center.dy, moreOrLessEquals(891 / 2, epsilon: 0.5));
    expect(find.image(nom), findsOneWidget);
    final devise = tester.getRect(find.text('Apprendre par étapes'));
    final invitation = find.byKey(const ValueKey('chemin-0'));
    expect(tester.getRect(invitation).top, moreOrLessEquals(devise.bottom + 16, epsilon: 0.5));
    expect(find.byTooltip('Paramètres'), findsOneWidget);
    expect(bouton('Créer'), findsOneWidget, reason: 'US-11 CA-12 : « Créer » remplace le « + »');

    // Avec des cours, l'accueil montre ses onglets (US-11) : plus de logo, la carte du jour.
    await tester.runAsync(() => DepotCours(base).creer(nom: 'Data science'));
    await tester.pumpWidget(StrataApp(base: base, key: UniqueKey()));
    await attendreBase(tester);
    expect(find.byKey(const ValueKey('carte-du-jour')), findsOneWidget);
    // La toque ne reste qu'en filigrane dans la carte du jour (demande de l'utilisateur, 29/11).
    expect(find.image(toque), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('filigrane')), matching: find.image(toque)), findsOneWidget);
  });
}
