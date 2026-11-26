import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/ecrans/accueil.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late StrataApp application;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    application = StrataApp(base: base);
  });
  tearDown(() => base.close());

  testWidgets('T-02 CA-2 : l’accueil reprend les couleurs, les polices et le logo du design system', (tester) async {
    await tester.pumpWidget(application);
    await tester.pumpAndSettle();
    final theme = Theme.of(tester.element(find.byType(EcranAccueil)));

    // Couleurs de la charte (design system Strata, version 8).
    expect(theme.scaffoldBackgroundColor, const Color(0xFFFFFFFF), reason: 'fond blanc');
    expect(theme.colorScheme.onSurface, const Color(0xFF333333), reason: 'texte');
    expect(theme.colorScheme.primary, const Color(0xFF001749), reason: 'marine');
    expect(theme.colorScheme.secondary, const Color(0xFFFFB000), reason: 'ambre');
    expect(theme.colorScheme.tertiary, const Color(0xFF2BB34A), reason: 'vert vif');

    // Polices : Didact Gothic pour les titres, Atkinson Hyperlegible pour le texte.
    expect(theme.textTheme.headlineMedium!.fontFamily, 'Didact Gothic');
    expect(theme.textTheme.titleLarge!.fontFamily, 'Didact Gothic');
    expect(theme.textTheme.bodyLarge!.fontFamily, 'Atkinson Hyperlegible');
    expect(theme.textTheme.labelLarge!.fontFamily, 'Atkinson Hyperlegible');

    // Logo retenu : sur l'accueil vide, la toque et le nom posés comme sur l'écran de lancement (T-10 CA-6).
    expect(find.image(const AssetImage('assets/images/strata-toque.png')), findsOneWidget);
    expect(find.image(const AssetImage('assets/images/strata-nom.png')), findsOneWidget);
  });

  testWidgets('T-02 CA-4 : les textes de l’application sont en français (ENF-06)', (tester) async {
    await tester.pumpWidget(application);
    await tester.pumpAndSettle();
    final contexte = tester.element(find.byType(EcranAccueil));

    expect(Localizations.localeOf(contexte), const Locale('fr'));
    // Les textes fournis par Material (infobulles, boutons) passent eux aussi en français.
    expect(MaterialLocalizations.of(contexte).backButtonTooltip, 'Retour');
    expect(find.text('Apprendre par étapes'), findsOneWidget);
  });
}
