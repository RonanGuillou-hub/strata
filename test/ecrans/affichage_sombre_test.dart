// US-91 : choisir un affichage sombre. Le choix se fait dans les Paramètres, s'enregistre (schéma 40) et s'applique
// tout de suite à tous les écrans, volets et notifications compris ; chaque couleur a sa version sombre, de même sens.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/ecrans/accueil.dart';
import 'package:strata/ecrans/composants_carte.dart';
import 'package:strata/ecrans/notification.dart';
import 'package:strata/ecrans/parametres.dart';
import 'package:strata/ecrans/verification.dart';
import 'package:strata/theme/couleurs_strata.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';
import '../aides/module_genere.dart';

/// Contraste entre deux couleurs, selon les règles d'accessibilité (WCAG 2).
double contraste(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
}

void main() {
  sqfliteFfiInit();
  late Database base;

  setUp(() async {
    PackageInfo.setMockInitialValues(
      appName: 'Strata',
      packageName: 'fr.strata.strata',
      version: '1.0.0',
      buildNumber: '3',
      buildSignature: '',
    );
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
  });
  tearDown(() async {
    choixTheme.value = ChoixTheme.telephone;
    CouleursStrata.appliquer(Brightness.light);
    await base.close();
  });

  Future<void> coursRevisable() async {
    final cours = await DepotCours(base).creer(nom: 'Machine learning');
    await creerModuleValide(base, cours.id, 'Preprocessing');
  }

  Future<void> lancer(WidgetTester tester) async {
    await tester.pumpWidget(StrataApp(base: base, coffre: CoffreMemoire()));
    await attendreBase(tester);
  }

  Future<void> ouvrirParametres(WidgetTester tester) async {
    await lancer(tester);
    await tester.tap(find.byTooltip('Paramètres'));
    await attendreBase(tester);
    await deplier(tester, 'Affichage');
  }

  Finder ligneTheme() => find.byKey(const ValueKey('reglage-Thème'));

  Future<void> choisirTheme(WidgetTester tester, String libelle) async {
    await tester.scrollUntilVisible(ligneTheme(), 100, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(ligneTheme());
    await tester.pumpAndSettle();
    await tester.tap(ligneTheme());
    await tester.pumpAndSettle();
    await tester.tap(find.text(libelle).last);
    await attendreBase(tester);
  }

  /// Le fond de l'écran [type] affiché.
  Color? fondDe(WidgetTester tester, Type type) => tester
      .widget<Scaffold>(find.descendant(of: find.byType(type), matching: find.byType(Scaffold)).first)
      .backgroundColor;

  group('Données', () {
    test('US-91 CA-1 : « Comme le téléphone » au départ ; le choix est enregistré', () async {
      final depot = DepotParametres(base);
      expect(await depot.theme(), ChoixTheme.telephone);
      await depot.reglerTheme(ChoixTheme.sombre);
      expect(await depot.theme(), ChoixTheme.sombre);
      expect((await base.query('parametres')).single['theme'], 'sombre');
    });

    test('US-91 CA-1 : la mise à jour 40 donne « Comme le téléphone » à une base existante', () async {
      await base.close();
      base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath, version: 39);
      for (final instruction in migrationsStrata[40]!) {
        await base.execute(instruction);
      }
      expect(await DepotParametres(base).theme(), ChoixTheme.telephone);
    });
  });

  testWidgets('US-91 CA-1 : « Thème » dans les Paramètres, « Comme le téléphone » au départ, trois choix', (
    tester,
  ) async {
    await ouvrirParametres(tester);
    await tester.scrollUntilVisible(ligneTheme(), 100, scrollable: find.byType(Scrollable).first);
    expect(find.descendant(of: ligneTheme(), matching: find.text('Comme le téléphone')), findsOneWidget);
    await tester.ensureVisible(ligneTheme());
    await tester.pumpAndSettle();
    await tester.tap(ligneTheme());
    await tester.pumpAndSettle();
    for (final libelle in ['Clair', 'Sombre']) {
      expect(find.text(libelle), findsOneWidget);
    }
    expect(find.text('Comme le téléphone'), findsNWidgets(2)); // la ligne et le choix du volet
  });

  testWidgets('US-91 CA-5 : « Sombre » est enregistré et s’applique tout de suite ; « Annuler » le remet', (
    tester,
  ) async {
    await ouvrirParametres(tester);
    expect(fondDe(tester, EcranParametres), PaletteStrata.claire.grisClair);
    await choisirTheme(tester, 'Sombre');
    expect(await DepotParametres(base).theme(), ChoixTheme.sombre);
    // Sans relancer : l'écran ouvert est déjà sombre.
    expect(fondDe(tester, EcranParametres), PaletteStrata.sombre.grisClair);
    expect(Theme.of(tester.element(find.byType(EcranParametres))).brightness, Brightness.dark);
    expect(find.descendant(of: ligneTheme(), matching: find.text('Sombre')), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await attendreBase(tester);
    expect(await DepotParametres(base).theme(), ChoixTheme.telephone);
    expect(fondDe(tester, EcranParametres), PaletteStrata.claire.grisClair);
  });

  testWidgets('US-91 CA-5 : l’accueil, sous les Paramètres, est sombre au retour', (tester) async {
    await ouvrirParametres(tester);
    await choisirTheme(tester, 'Sombre');
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await attendreBase(tester);
    expect(find.byType(EcranAccueil), findsOneWidget);
    final barre = tester.widget<AppBar>(find.byType(AppBar).first);
    expect(
      barre.backgroundColor ?? Theme.of(tester.element(find.byType(AppBar).first)).appBarTheme.backgroundColor,
      PaletteStrata.sombre.barre,
    );
  });

  testWidgets('US-91 CA-1 : le thème enregistré s’applique dès l’ouverture', (tester) async {
    await DepotParametres(base).reglerTheme(ChoixTheme.sombre);
    await lancer(tester);
    expect(choixTheme.value, ChoixTheme.sombre);
    expect(CouleursStrata.sombre, isTrue);
    expect(Theme.of(tester.element(find.byType(EcranAccueil))).brightness, Brightness.dark);
  });

  testWidgets('US-91 CA-1 : « Comme le téléphone » suit le réglage du téléphone, sans relancer', (tester) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await lancer(tester);
    expect(CouleursStrata.sombre, isFalse);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(CouleursStrata.sombre, isTrue);
    expect(Theme.of(tester.element(find.byType(EcranAccueil))).brightness, Brightness.dark);
  });

  testWidgets('US-91 CA-2 : en sombre, les volets et les notifications « Annuler » le sont aussi', (tester) async {
    await ouvrirParametres(tester);
    await choisirTheme(tester, 'Sombre');
    // La notification du choix, avec « Annuler » : le bandeau « information » en sombre.
    final bandeau = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(find.text('Annuler'), findsOneWidget);
    expect(bandeau.backgroundColor, NatureNotification.confirmation.fond);
    expect(NatureNotification.information.fond, PaletteStrata.sombre.marine);
    expect(NatureNotification.information.encre, PaletteStrata.sombre.surMarine);
    // Le volet du thème, rouvert : fond sombre.
    await tester.tap(ligneTheme());
    await tester.pumpAndSettle();
    final volet = tester.widget<BottomSheet>(find.byType(BottomSheet));
    expect(
      volet.backgroundColor ?? Theme.of(tester.element(find.byType(BottomSheet))).bottomSheetTheme.backgroundColor,
      PaletteStrata.sombre.fond,
    );
  });

  testWidgets('US-91 CA-2 : une séance en sombre : carte et barre du bas sombres', (tester) async {
    await coursRevisable();
    await DepotParametres(base).reglerTheme(ChoixTheme.sombre);
    await lancer(tester);
    final reviser = find.byWidgetPredicate(
      (w) => w.key is ValueKey<String> && '${(w.key! as ValueKey).value}'.startsWith('reviser-'),
    );
    await tester.tap(reviser.first);
    await attendreBase(tester);
    final carte = tester.widget<Material>(find.byKey(const ValueKey('carte-seance')));
    expect(carte.color, PaletteStrata.sombre.fond);
    final barre = tester.widget<DecoratedBox>(find.byKey(const ValueKey('barre-seance')));
    expect((barre.decoration as BoxDecoration).color, PaletteStrata.sombre.fond);
  });

  group('US-91 CA-3 : chaque couleur a sa version sombre, de même sens, et le texte reste lisible', () {
    // (nom, texte, fond) : le texte posé sur ce fond, au moins 4,5:1 dans les deux thèmes.
    final paires = <(String, Color Function(PaletteStrata), Color Function(PaletteStrata))>[
      ('texte', (p) => p.texte, (p) => p.fond),
      ('texte sur la page', (p) => p.texte, (p) => p.grisClair),
      ('texte secondaire', (p) => p.texteSecondaire, (p) => p.fond),
      ('gris foncé', (p) => p.grisFonce, (p) => p.fond),
      ('marine', (p) => p.marine, (p) => p.fond),
      ('marine sur la page', (p) => p.marine, (p) => p.grisClair),
      ('bouton principal', (p) => p.surMarine, (p) => p.marine),
      ('erreur', (p) => p.danger, (p) => p.fond),
      ('ligne refusée', (p) => p.dangerFonce, (p) => p.dangerClair),
      ('étiquette du jour', (p) => p.dangerFonce, (p) => p.alerteFond),
      ('carte rejetée', (p) => p.texte, (p) => p.etatRouge),
      ('généré', (p) => p.marine, (p) => p.etatAmbre),
      ('validé', (p) => p.marine, (p) => p.etatVert),
      ('débloqué', (p) => p.marine, (p) => p.etatBleu),
      ('à consolider', (p) => p.marine, (p) => p.etatOrange),
      ('en préparation', (p) => p.marine, (p) => p.etatGris),
      ('bonne réponse', (p) => p.vertTexte, (p) => p.vertClair),
      ('code', (p) => p.codeTexte, (p) => p.codeFond),
      ('pastille à vérifier', (p) => p.orangeFonce, (p) => p.orangePale),
    ];
    for (final (nom, texte, fond) in paires) {
      test(nom, () {
        for (final p in [PaletteStrata.claire, PaletteStrata.sombre]) {
          expect(contraste(texte(p), fond(p)), greaterThanOrEqualTo(4.5), reason: nom);
        }
      });
    }

    test('US-91 CA-3 : le texte posé sur l’ambre, le vert vif et la barre', () {
      expect(contraste(CouleursStrata.surAmbre, CouleursStrata.ambre), greaterThanOrEqualTo(4.5));
      expect(contraste(CouleursStrata.blanc, PaletteStrata.sombre.barre), greaterThanOrEqualTo(4.5));
      expect(contraste(CouleursStrata.blanc, CouleursStrata.dangerPlein), greaterThanOrEqualTo(4.5));
    });

    test('US-91 CA-3 : les icônes et graphismes en sombre : au moins 3:1 sur le fond', () {
      final s = PaletteStrata.sombre;
      for (final c in [
        s.vertFonce,
        s.orange,
        s.grisMoyen,
        s.ambreFonce,
        CouleursStrata.ambre,
        CouleursStrata.vertVif,
      ]) {
        expect(contraste(c, s.fond), greaterThanOrEqualTo(3));
      }
      expect(contraste(s.vertFonce, s.vertVues), greaterThanOrEqualTo(3));
    });

    test('US-91 CA-3 : même sens : l’ambre reste l’ambre, les rouges restent rouges, les verts restent verts', () {
      final s = PaletteStrata.sombre;
      double teinte(Color c) => HSLColor.fromColor(c).hue;
      expect(CouleursStrata.ambre, const Color(0xFFFFB000));
      for (final rouge in [s.danger, s.dangerFonce, s.etatRouge, s.alerteFond]) {
        expect(teinte(rouge), anyOf(lessThan(20), greaterThan(340)), reason: '$rouge');
      }
      for (final vert in [s.vertFonce, s.vertTexte, s.etatVert, s.vertClair, s.vertVues]) {
        expect(teinte(vert), inInclusiveRange(100, 160), reason: '$vert');
      }
      for (final ambre in [s.etatAmbre, s.ambreFonce, s.orangeFonce]) {
        expect(teinte(ambre), inInclusiveRange(25, 50), reason: '$ambre');
      }
    });
  });

  testWidgets('US-91 CA-4 : en sombre, le code d’une carte et son texte restent lisibles', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(luminosite: Brightness.dark),
        home: const Scaffold(body: TexteAvecCode('Le gradient : ∂L/∂w = (ŷ − y)·x\n```python\nw -= lr * grad\n```')),
      ),
    );
    final code = tester.widget<Text>(find.text('w -= lr * grad'));
    expect(code.style!.color, PaletteStrata.sombre.codeTexte);
    final texte = tester.widget<Text>(find.textContaining('∂L/∂w'));
    final couleur = texte.style?.color ?? DefaultTextStyle.of(tester.element(find.textContaining('∂L/∂w'))).style.color;
    expect(contraste(couleur!, PaletteStrata.sombre.fond), greaterThanOrEqualTo(4.5));
  });

  group('US-91 CA-6 : la plus grande police d’Android (×2), en sombre : rien ne déborde', () {
    setUp(() => choixTheme.value = ChoixTheme.sombre);

    Future<void> enGrand(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.625;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }

    testWidgets('US-91 CA-6 : accueil et séance', (tester) async {
      await enGrand(tester);
      await coursRevisable();
      await DepotParametres(base).reglerTheme(ChoixTheme.sombre);
      await lancer(tester);
      expect(tester.takeException(), isNull);
      final reviser = find.byWidgetPredicate(
        (w) => w.key is ValueKey<String> && '${(w.key! as ValueKey).value}'.startsWith('reviser-'),
      );
      await tester.ensureVisible(reviser.first);
      await tester.pumpAndSettle();
      await tester.tap(reviser.first);
      await attendreBase(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('US-91 CA-6 : vérification', (tester) async {
      await enGrand(tester);
      final cours = await DepotCours(base).creer(nom: 'Machine learning');
      final id = await creerModuleGenere(base, cours.id, 'Preprocessing');
      await tester.pumpWidget(
        MaterialApp(
          theme: themeStrata(luminosite: Brightness.dark),
          home: EcranVerification(moduleId: id, nomModule: 'Preprocessing', depot: DepotVerification(base)),
        ),
      );
      await attendreBase(tester);
      expect(find.text('Accepter'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('US-91 CA-6 : Paramètres', (tester) async {
      await enGrand(tester);
      await DepotParametres(base).reglerTheme(ChoixTheme.sombre);
      await ouvrirParametres(tester);
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
