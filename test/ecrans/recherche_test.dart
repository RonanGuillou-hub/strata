// US-85 : l'écran « Recherche », ouvert par la loupe de l'onglet Cours (maquette du 16/12/2026, variante A avec
// l'extrait de la variante B). Le module d'essai a trois cartes, toutes acceptées : un QCM sur le train/test split
// (réponse « Avant toute transformation »), puis « Question 2 ? » et « Question 3 ? ».
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/ecrans/accueil.dart';
import 'package:strata/ecrans/recherche.dart';
import 'package:strata/ecrans/verification.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';
import '../aides/module_genere.dart';

void main() {
  sqfliteFfiInit();
  late Database base;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    final verification = DepotVerification(base);
    final python = (await DepotCours(base).creer(nom: 'Python')).id;
    final sql = (await DepotCours(base).creer(nom: 'SQL')).id;
    for (final (cours, nom) in [(python, 'Preprocessing'), (python, 'Numpy'), (sql, 'Jointures')]) {
      final module = await creerModuleGenere(base, cours, nom);
      for (final c in await verification.cartes(module)) {
        await verification.accepter(c.id);
      }
    }
  });
  tearDown(() => base.close());

  void telephone(WidgetTester tester) {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  Future<void> afficher(WidgetTester tester) async {
    telephone(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranRecherche(base: base),
      ),
    );
    await attendreBase(tester);
  }

  Future<void> taper(WidgetTester tester, String mot) async {
    await tester.enterText(find.byType(TextField), mot);
    await attendreBase(tester);
  }

  testWidgets('US-85 CA-1 : la loupe de l’onglet Cours ouvre la recherche, le clavier prêt', (tester) async {
    telephone(tester);
    DateTime horloge() => DateTime(2026, 12, 16, 20);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranAccueil(
          depotCours: DepotCours(base),
          depotModules: DepotModules(base, horloge: horloge),
          depotSeances: DepotSeances(base, horloge: horloge),
          depotCle: DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice()),
          depotParametres: DepotParametres(base),
          horloge: horloge,
        ),
      ),
    );
    await attendreBase(tester);
    expect(find.byTooltip('Chercher dans les cartes'), findsNothing); // pas dans l'onglet Révisions
    await ongletCours(tester);
    await tester.tap(find.byTooltip('Chercher dans les cartes'));
    await attendreBase(tester);
    expect(find.byType(EcranRecherche), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).autofocus, isTrue);
    expect(find.textContaining('la question, la réponse et l’éclaircissement'), findsOneWidget);
  });

  testWidgets('US-85 CA-3 : les cartes trouvées, groupées par cours puis par module, avec leur nombre', (tester) async {
    await afficher(tester);
    await taper(tester, 'question');
    expect(find.text('6 cartes dans 2 cours'), findsOneWidget);
    final cours = find.byKey(const ValueKey('cours-trouve'));
    expect(cours, findsNWidgets(2));
    expect(find.descendant(of: cours.first, matching: find.text('Python')), findsOneWidget);
    expect(find.descendant(of: cours.first, matching: find.text('4 cartes')), findsOneWidget);
    expect(find.text('Preprocessing'), findsOneWidget);
    expect(find.text('Numpy'), findsOneWidget);
    expect(find.byType(CarteTrouveeLigne), findsNWidgets(6));
    // Le mot trouvé est en gras et souligné.
    final question = tester.widget<RichText>(
      find.descendant(of: find.byType(CarteTrouveeLigne).first, matching: find.byKey(const ValueKey('question'))),
    );
    final morceaux = <TextSpan>[];
    question.text.visitChildren((s) {
      if (s is TextSpan && s.text != null) morceaux.add(s);
      return true;
    });
    final trouve = morceaux.singleWhere((s) => s.text == 'Question');
    expect(trouve.style?.fontWeight, FontWeight.w700);
    expect(trouve.style?.decoration, TextDecoration.underline);
  });

  testWidgets('US-85 CA-3 : l’extrait de la réponse quand le mot n’est que là', (tester) async {
    await afficher(tester);
    await taper(tester, 'transformation');
    expect(find.byType(CarteTrouveeLigne), findsNWidgets(3));
    expect(find.text('DANS LA RÉPONSE'), findsNWidgets(3));
    expect(find.textContaining('Avant toute', findRichText: true), findsNWidgets(3));
    await taper(tester, 'pandas');
    expect(find.text('DANS L’ÉCLAIRCISSEMENT'), findsNWidgets(3));
  });

  testWidgets('US-85 CA-4 : une carte touchée s’ouvre en lecture ; le retour ramène aux résultats', (tester) async {
    await afficher(tester);
    await taper(tester, 'moment');
    await tester.tap(find.byType(CarteTrouveeLigne).first);
    await attendreBase(tester);
    final ecran = tester.widget<EcranCarteChoisie>(find.byType(EcranCarteChoisie));
    expect(ecran.lecture, isTrue);
    expect(ecran.nomModule, 'Preprocessing');
    expect(ecran.nomCours, 'Python');
    await tester.pageBack();
    await attendreBase(tester);
    expect(find.byType(CarteTrouveeLigne), findsNWidgets(3));
    expect(find.text('moment'), findsOneWidget);
  });

  testWidgets('US-85 CA-5 : aucun résultat, l’application le dit', (tester) async {
    await afficher(tester);
    await taper(tester, 'hétéroscédasticité');
    expect(find.text('Aucune carte ne contient « hétéroscédasticité ».'), findsOneWidget);
    expect(find.text('Vérifiez l’orthographe, ou essayez un mot plus court.'), findsOneWidget);
    // Effacer revient à l'invitation.
    await tester.tap(find.byTooltip('Effacer'));
    await attendreBase(tester);
    expect(find.textContaining('la question, la réponse et l’éclaircissement'), findsOneWidget);
  });

  testWidgets('US-85 CA-6 : le lecteur d’écran lit chaque résultat avec son cours et son module', (tester) async {
    final semantique = tester.ensureSemantics();
    await afficher(tester);
    await taper(tester, 'transformation');
    expect(
      find.bySemanticsLabel(
        'Python, Preprocessing : À quel moment faut-il faire le train/test split ? Dans la réponse : '
        'Avant toute transformation',
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('3 cartes dans 2 cours'), findsOneWidget);
    semantique.dispose();
  });
}
