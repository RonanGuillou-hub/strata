// US-33 : revenir à l'accueil d'un appui, par la maison placée après la flèche de retour. Base en mémoire.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/ecrans/accueil.dart';
import 'package:strata/ecrans/cartes_du_module.dart';
import 'package:strata/ecrans/fiche_cours.dart';
import 'package:strata/ecrans/fiche_module.dart';
import 'package:strata/ecrans/modules_du_cours.dart';
import 'package:strata/ecrans/verification.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';
import '../aides/module_genere.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late Cours python;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    python = await DepotCours(base).creer(nom: 'Python');
  });
  tearDown(() => base.close());

  final maison = find.byTooltip('Accueil');

  /// La maison est là, juste à droite de la flèche, sur la même ligne.
  void maisonApresFleche(WidgetTester tester, String ecran) {
    expect(maison, findsOneWidget, reason: ecran);
    final fleche = tester.getRect(find.byType(BackButton));
    final rect = tester.getRect(maison);
    expect(rect.left, greaterThanOrEqualTo(fleche.right - 1), reason: '$ecran : après la flèche');
    expect((rect.center.dy - fleche.center.dy).abs(), lessThan(1), reason: '$ecran : sur la même ligne');
    expect(tester.getSize(find.byKey(const ValueKey('accueil'))).width, greaterThanOrEqualTo(40), reason: ecran);
  }

  Future<void> lancer(WidgetTester tester) async {
    await tester.pumpWidget(StrataApp(base: base));
    await attendreBase(tester);
  }

  Future<void> toucher(WidgetTester tester, Finder cible) async {
    await tester.tap(cible);
    await attendreBase(tester);
  }

  testWidgets('US-33 CA-1 : la maison suit la flèche sur chaque écran d’un cours', (tester) async {
    await creerModuleValide(base, python.id, 'Bases');
    await lancer(tester);
    expect(maison, findsNothing, reason: 'accueil');
    await ongletCours(tester);
    expect(maison, findsNothing, reason: 'onglet Cours');

    await toucher(tester, find.text('Python'));
    maisonApresFleche(tester, 'liste des modules');
    await toucher(tester, find.text('Bases'));
    maisonApresFleche(tester, 'fiche du module');
    await toucher(tester, bouton('Cartes'));
    maisonApresFleche(tester, 'cartes du module');
    await toucher(tester, find.byType(LigneCarte).first);
    expect(find.byType(EcranCarteChoisie), findsOneWidget);
    maisonApresFleche(tester, 'une carte');
    await tester.binding.handlePopRoute();
    await attendreBase(tester);
    await tester.binding.handlePopRoute();
    await attendreBase(tester);
    await deplier(tester, 'Informations');
    await tester.ensureVisible(find.byTooltip('Modifier le cours'));
    await tester.pump();
    await toucher(tester, find.byTooltip('Modifier le cours'));
    expect(find.byType(EcranFicheCours), findsOneWidget);
    maisonApresFleche(tester, 'fiche du cours');
  });

  testWidgets('US-33 CA-1 : la vérification a la maison ; ouverte par l’assistant, seulement sa croix', (tester) async {
    final id = await creerModuleGenere(base, python.id, 'Objets');
    await lancer(tester);
    await ongletCours(tester);
    await toucher(tester, find.text('Python'));
    await toucher(tester, find.text('Objets'));
    await toucher(tester, bouton('Vérifier'));
    expect(find.byType(EcranVerification), findsOneWidget);
    maisonApresFleche(tester, 'vérification');

    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranVerification(moduleId: id, nomModule: 'Objets', depot: DepotVerification(base), etapeAssistant: 4),
      ),
    );
    await attendreBase(tester);
    expect(find.byTooltip('Fermer l’assistant'), findsOneWidget);
    expect(maison, findsNothing);
  });

  testWidgets('US-33 CA-1 : « Nouveau cours » n’a pas de maison', (tester) async {
    await lancer(tester);
    await ouvrirNouveauCours(tester);
    expect(find.text('Nouveau cours'), findsOneWidget);
    expect(maison, findsNothing);
    // Les Paramètres (non modifiés par US-33) lisent le coffre d'Android, absent des tests sur le PC.
  });

  testWidgets('US-33 CA-2 : la maison ferme tout d’un coup, et l’accueil revient sur l’onglet quitté', (tester) async {
    await creerModuleValide(base, python.id, 'Bases');
    await lancer(tester);
    await ongletCours(tester);
    await toucher(tester, find.text('Python'));
    await toucher(tester, find.text('Bases'));
    await toucher(tester, bouton('Cartes'));
    expect(find.byType(EcranCartesDuModule), findsOneWidget);

    await toucher(tester, maison);
    expect(find.byType(EcranCartesDuModule), findsNothing);
    expect(find.byType(EcranFicheModule), findsNothing);
    expect(find.byType(EcranModulesDuCours), findsNothing);
    expect(find.byType(EcranAccueil), findsOneWidget);
    expect(find.byTooltip('Plus d’actions pour Python'), findsOneWidget, reason: 'toujours l’onglet Cours');
  });

  testWidgets('US-33 CA-3 : un changement non enregistré demande « Abandonner les modifications ? » d’abord', (
    tester,
  ) async {
    await DepotModules(base).creer(coursId: python.id, nom: 'Bases');
    await lancer(tester);
    await ongletCours(tester);
    await toucher(tester, find.text('Python'));
    await toucher(tester, find.text('Bases'));
    await deplier(tester, 'Réglages du module');
    await tester.enterText(find.widgetWithText(TextField, 'Nom du module'), 'Bases du langage');
    await tester.pump();

    await toucher(tester, maison);
    expect(find.text('Abandonner les modifications ?'), findsOneWidget);
    await toucher(tester, bouton('Continuer'));
    expect(find.byType(EcranFicheModule), findsOneWidget, reason: '« Continuer » reste sur la fiche');
    expect(find.text('Bases du langage'), findsOneWidget, reason: 'le changement est gardé');

    await toucher(tester, maison);
    await toucher(tester, bouton('Abandonner'));
    expect(find.byType(EcranFicheModule), findsNothing);
    expect(find.byType(EcranAccueil), findsOneWidget);
    expect((await DepotModules(base).lister(python.id)).single.nom, 'Bases', reason: 'rien n’est enregistré');
  });

  testWidgets('US-33 CA-3 : de même sur la fiche du cours', (tester) async {
    await lancer(tester);
    await ongletCours(tester);
    await toucher(tester, find.byTooltip('Plus d’actions pour Python'));
    await toucher(tester, find.text('Modifier'));
    await deplier(tester, 'Nom et description');
    await tester.enterText(find.widgetWithText(TextField, 'Nom du cours'), 'Python 3');
    await tester.pump();
    await toucher(tester, maison);
    expect(find.text('Abandonner les modifications ?'), findsOneWidget);
    await toucher(tester, bouton('Abandonner'));
    expect(find.byType(EcranFicheCours), findsNothing);
    expect((await DepotCours(base).lire(python.id)).nom, 'Python');
  });
}
