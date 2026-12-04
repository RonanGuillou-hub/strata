// US-32 : archiver et réactiver un module ; US-36 : un cours ; les écrans (sans maquette, décision du 2/12/2026).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/ecrans/archivage.dart';
import 'package:strata/ecrans/fiche_module.dart';
import 'package:strata/ecrans/modules_du_cours.dart';
import 'package:strata/theme/couleurs_strata.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotModules modules;
  late DepotCours cours;
  late int python;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    modules = DepotModules(base);
    cours = DepotCours(base);
    python = (await cours.creer(nom: 'Python')).id;
  });
  tearDown(() => base.close());

  Future<void> lancer(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(StrataApp(base: base, coffre: CoffreMemoire()));
    await attendreBase(tester);
    await ongletCours(tester);
  }

  Future<void> ouvrirPython(WidgetTester tester) async {
    await lancer(tester);
    await tester.tap(find.text('Python'));
    await attendreBase(tester);
  }

  Finder ligne(String nom) => find.ancestor(of: find.text(nom), matching: find.byType(LigneModule));
  Finder plus(String nom) => find.byTooltip('Plus d’actions pour $nom');

  /// Archive le module [nom] par son volet et la fenêtre de confirmation.
  Future<void> archiverModule(WidgetTester tester, String nom) async {
    await tester.tap(plus(nom));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archiver'));
    await tester.pumpAndSettle();
    expect(find.text('Archiver « $nom » ?'), findsOneWidget);
    await tester.tap(bouton('Archiver'));
    await attendreBase(tester);
  }

  group('US-32 : archiver un module', () {
    testWidgets('US-32 CA-1 : chaque ligne a « ⋮ », qui ouvre le volet : « Modifier » et « Archiver »', (tester) async {
      await modules.creer(coursId: python, nom: 'Bases');
      await ouvrirPython(tester);
      final bouton = plus('Bases');
      expect(bouton, findsOneWidget);
      expect(tester.getTopRight(bouton).dx, moreOrLessEquals(tester.getTopRight(ligne('Bases')).dx, epsilon: 6));
      await tester.tap(bouton);
      await tester.pumpAndSettle();
      expect(find.text('Modifier'), findsOneWidget);
      expect(find.text('Archiver'), findsOneWidget);
      await tester.tap(find.text('Modifier'));
      await attendreBase(tester);
      expect(find.byType(EcranFicheModule), findsOneWidget, reason: '« Modifier » ouvre la fiche du module');
    });

    testWidgets('US-32 CA-2 : « Annuler » dans la fenêtre ne change rien', (tester) async {
      await modules.creer(coursId: python, nom: 'Bases');
      await ouvrirPython(tester);
      await tester.tap(plus('Bases'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archiver'));
      await tester.pumpAndSettle();
      expect(find.textContaining('vous pourrez le réactiver'), findsOneWidget);
      await tester.tap(bouton('Annuler'));
      await attendreBase(tester);
      expect(ligne('Bases'), findsOneWidget);
    });

    testWidgets('US-32 CA-3 : archivé, le module quitte la liste ; la notification propose « Annuler »', (
      tester,
    ) async {
      await modules.creer(coursId: python, nom: 'Bases');
      await modules.creer(coursId: python, nom: 'Fonctions');
      await ouvrirPython(tester);
      await archiverModule(tester, 'Bases');
      expect(ligne('Bases'), findsNothing);
      expect(find.text('1 module · 0 carte'), findsOneWidget, reason: 'le résumé du cours ne le compte plus');
      expect(find.text('Module archivé'), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await attendreBase(tester);
      expect(ligne('Bases'), findsOneWidget, reason: '« Annuler » le réactive');
    });

    testWidgets('US-32 CA-6 : en tête de liste, les filtres Tous, Actifs et Archivés ; « Actifs » à l’ouverture', (
      tester,
    ) async {
      final bases = await modules.creer(coursId: python, nom: 'Bases');
      await modules.creer(coursId: python, nom: 'Fonctions');
      await modules.archiver(bases.id);
      await ouvrirPython(tester);
      for (final (cle, nom, nombre) in [('tous', 'Tous', 2), ('actifs', 'Actifs', 1), ('archives', 'Archivés', 1)]) {
        expect(
          tester.getSemantics(find.byKey(ValueKey('filtre-$cle'))),
          matchesSemantics(
            label: '$nom, $nombre',
            isButton: true,
            hasTapAction: true,
            hasSelectedState: true,
            isSelected: cle == 'actifs',
          ),
        );
      }
      expect(find.byKey(const ValueKey('trait-filtres')), findsOneWidget);
      // Un bandeau bleu pâle derrière les filtres, qui les distingue de la liste (remarque de l'utilisateur du 2/12).
      expect(tester.widget<ColoredBox>(find.byKey(const ValueKey('bande-filtres'))).color, CouleursStrata.etatBleu);
      expect(ligne('Bases'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('filtre-archives')));
      await tester.pumpAndSettle();
      expect(ligne('Fonctions'), findsNothing);
      final archive = find.byKey(ValueKey('archive-${bases.id}'));
      expect(archive, findsOneWidget);
      final retrait = find.descendant(of: archive, matching: find.byKey(const ValueKey('en-retrait')));
      expect(tester.widget<Opacity>(retrait).opacity, opaciteArchive);
      await tester.tap(find.byKey(const ValueKey('filtre-tous')));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(ligne('Fonctions')).dy,
        lessThan(tester.getTopLeft(archive).dy),
        reason: 'les actifs, puis les archivés',
      );
    });

    testWidgets('US-32 CA-6 : sans module archivé, le filtre « Archivés » le dit', (tester) async {
      await modules.creer(coursId: python, nom: 'Bases');
      await ouvrirPython(tester);
      await tester.tap(find.byKey(const ValueKey('filtre-archives')));
      await tester.pumpAndSettle();
      expect(find.text('Aucun module archivé'), findsOneWidget);
    });

    testWidgets('US-32 CA-7 : « Réactiver » le remet à sa place, et la notification le dit', (tester) async {
      final bases = await modules.creer(coursId: python, nom: 'Bases');
      await modules.creer(coursId: python, nom: 'Fonctions');
      await modules.archiver(bases.id);
      await ouvrirPython(tester);
      await tester.tap(find.byKey(const ValueKey('filtre-archives')));
      await tester.pumpAndSettle();
      await tester.tap(plus('Bases'));
      await tester.pumpAndSettle();
      expect(find.text('Archiver'), findsNothing);
      await tester.tap(find.text('Réactiver'));
      await attendreBase(tester);
      await tester.tap(find.byKey(const ValueKey('filtre-actifs')));
      await tester.pumpAndSettle();
      expect(
        [for (final l in tester.widgetList<LigneModule>(find.byType(LigneModule))) l.module.nom],
        ['Bases', 'Fonctions'],
      );
      expect(find.text('Module réactivé'), findsOneWidget);
    });

    testWidgets(
      'US-32 CA-8 : un module du même nom qu’un module archivé est refusé, avec l’invitation à le réactiver',
      (tester) async {
        final bases = await modules.creer(coursId: python, nom: 'Bases');
        await modules.archiver(bases.id);
        await ouvrirPython(tester);
        await tester.tap(find.byTooltip('Ajouter un module'));
        await tester.pumpAndSettle();
        await tester.enterText(find.widgetWithText(TextField, 'Nom du module'), 'bases');
        await tester.pump();
        await tester.tap(bouton('Suivant'));
        await attendreBase(tester);
        expect(find.text('Un module archivé porte déjà ce nom : réactivez-le.'), findsOneWidget);
      },
    );
  });

  group('US-36 : archiver un cours', () {
    testWidgets('US-36 CA-1 : « Archiver » du volet du cours demande confirmation, puis le cours quitte l’onglet', (
      tester,
    ) async {
      await cours.creer(nom: 'Statistiques');
      await lancer(tester);
      await tester.tap(plus('Python'));
      await tester.pumpAndSettle();
      expect(find.text('Bientôt'), findsNothing, reason: '« Archiver » n’est plus grisé');
      await tester.tap(find.text('Archiver'));
      await tester.pumpAndSettle();
      expect(find.text('Archiver « Python » ?'), findsOneWidget);
      await tester.tap(bouton('Archiver'));
      await attendreBase(tester);
      expect(find.byKey(ValueKey('cours-$python')), findsNothing);
      expect(find.text('Statistiques'), findsOneWidget);
      expect(find.text('Cours archivé'), findsOneWidget);
    });

    testWidgets('US-36 CA-3 : le filtre « Archivés » montre les cours archivés, puis « Réactiver »', (tester) async {
      await cours.creer(nom: 'Statistiques');
      await cours.archiver(python);
      await lancer(tester);
      expect(find.byKey(ValueKey('cours-archive-$python')), findsNothing, reason: '« Actifs » à l’ouverture');
      await tester.tap(find.byKey(const ValueKey('filtre-archives')));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('cours-archive-$python')), findsOneWidget);
      await tester.tap(plus('Python'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Réactiver'));
      await attendreBase(tester);
      await tester.tap(find.byKey(const ValueKey('filtre-actifs')));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('cours-$python')), findsOneWidget);
      expect(find.text('Cours réactivé'), findsOneWidget);
    });

    testWidgets('US-36 CA-3 : tous les cours archivés, l’onglet Cours reste pour les réactiver', (tester) async {
      await cours.archiver(python);
      await lancer(tester);
      expect(find.byKey(const ValueKey('filtre-archives')), findsOneWidget);
      expect(find.text('Aucun cours'), findsOneWidget);
    });

    testWidgets('US-36 CA-4 : un cours du même nom qu’un cours archivé est refusé, avec l’invitation à le réactiver', (
      tester,
    ) async {
      await cours.creer(nom: 'Statistiques');
      await cours.archiver(python);
      await lancer(tester);
      await ouvrirNouveauCours(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Nom du cours'), 'python');
      await tester.pump();
      await tester.tap(bouton('Enregistrer'));
      await attendreBase(tester);
      expect(find.text('Un cours archivé porte déjà ce nom : réactivez-le.'), findsOneWidget);
    });
  });
}
