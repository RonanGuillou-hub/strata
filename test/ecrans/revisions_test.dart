// US-11 : l'accueil à onglets, la carte du jour et le lancement d'une séance (maquette de l'accueil, validée le
// 27/11/2026, et maquette de la séance, validée le 29/11/2026). Heure fixe : dimanche 29 novembre 2026, 8 h.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/ecrans/accueil.dart';
import 'package:strata/ecrans/fiche_module.dart';
import 'package:strata/ecrans/modules_du_cours.dart';
import 'package:strata/ecrans/nouveau_cours.dart';
import 'package:strata/ecrans/seance.dart';
import 'package:strata/theme/couleurs_strata.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';
import '../aides/module_genere.dart';

final maintenant = DateTime(2026, 11, 29, 8);

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotCours depotCours;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depotCours = DepotCours(base);
  });
  tearDown(() => base.close());

  Future<void> lancer(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    DateTime horloge() => maintenant;
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranAccueil(
          depotCours: depotCours,
          depotModules: DepotModules(base, horloge: horloge),
          depotSeances: DepotSeances(base, horloge: horloge),
          depotCle: DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice()),
          depotParametres: DepotParametres(base),
          horloge: horloge,
        ),
      ),
    );
    await attendreBase(tester);
  }

  Finder carteDuJour() => find.byKey(const ValueKey('carte-du-jour'));
  Finder dansCarte(Finder f) => find.descendant(of: carteDuJour(), matching: f);

  testWidgets('US-11 CA-8 : menu en pilule Révisions | Cours, paramètres en haut, Révisions ouvert', (tester) async {
    await depotCours.creer(nom: 'Machine learning');
    await lancer(tester);
    expect(find.byKey(const ValueKey('onglet-revisions')), findsOneWidget);
    expect(find.byKey(const ValueKey('onglet-cours')), findsOneWidget);
    expect(find.text('Progression'), findsNothing, reason: 'avec US-19');
    expect(find.byTooltip('Paramètres'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing, reason: '« Ajouter » remplace le « + » flottant');
    expect(find.widgetWithText(AppBar, 'Révisions'), findsOneWidget);
    final pilule = tester.getRect(find.byKey(const ValueKey('onglet-cours')));
    expect(pilule.height, greaterThanOrEqualTo(56));
    expect(pilule.bottom, greaterThan(891 - 100), reason: 'en bas de l’écran');
    expect(
      tester.getSemantics(find.byKey(const ValueKey('onglet-revisions'))),
      matchesSemantics(
        label: 'Révisions',
        isButton: true,
        isSelected: true,
        hasSelectedState: true,
        hasTapAction: true,
      ),
    );
  });

  testWidgets('US-11 CA-8 : le retour d’Android ramène de Cours à Révisions', (tester) async {
    await depotCours.creer(nom: 'Machine learning');
    await lancer(tester);
    await ongletCours(tester);
    expect(find.widgetWithText(AppBar, 'Cours'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Révisions'), findsOneWidget);
    expect(find.byType(EcranAccueil), findsOneWidget, reason: 'l’application ne se ferme pas');
  });

  testWidgets('US-11 CA-9 : l’onglet Cours liste les cours, leur étiquette ambre, et « Ajouter » en fin de liste', (
    tester,
  ) async {
    final ml = (await depotCours.creer(nom: 'Machine learning')).id;
    await creerModuleValide(base, ml, 'Preprocessing');
    await creerModuleGenere(base, ml, 'Linear regressions');
    await depotCours.creer(nom: 'Statistiques');
    await lancer(tester);
    await ongletCours(tester);
    expect(find.text('Machine learning'), findsOneWidget);
    expect(find.text('2 modules · 1 validé · 1 en vérification'), findsOneWidget);
    expect(find.text('Aucun module'), findsOneWidget);
    final etiquette = find.ancestor(of: find.text('3 à réviser aujourd’hui'), matching: find.byType(Container)).first;
    expect(
      tester.widget<Container>(etiquette).decoration,
      isA<BoxDecoration>().having((d) => d.color, 'fond', CouleursStrata.ambre),
    );
    expect(tester.widget<Text>(find.text('3 à réviser aujourd’hui')).style?.color, CouleursStrata.marine);
    expect(
      tester.getTopLeft(bouton('Ajouter')).dy,
      greaterThan(tester.getBottomLeft(find.text('Aucun module')).dy),
      reason: 'en fin de liste',
    );

    await tester.tap(find.text('Machine learning'));
    await attendreBase(tester);
    expect(find.byType(EcranModulesDuCours), findsOneWidget);
    await tester.pageBack();
    await attendreBase(tester);
    await tester.tap(bouton('Ajouter'));
    await tester.pumpAndSettle();
    expect(find.byType(EcranNouveauCours), findsOneWidget);
  });

  testWidgets('US-11 CA-12 : sans cours, Révisions explique comment commencer et « Créer » ouvre « Nouveau cours »', (
    tester,
  ) async {
    await lancer(tester);
    expect(find.textContaining('Créez un cours, ajoutez-y un module et ses ressources'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('onglet-cours')),
      findsNothing,
      reason: 'pas de menu tant qu’il n’y a rien à choisir',
    );
    await tester.tap(bouton('Créer'));
    await tester.pumpAndSettle();
    expect(find.byType(EcranNouveauCours), findsOneWidget);
  });

  testWidgets(
    'US-11 CA-10 : la carte du jour d’un cours : pastille, nom du cours, nombre, barre, légende, « Réviser »',
    (tester) async {
      final ml = (await depotCours.creer(nom: 'Machine learning')).id;
      final m = await creerModuleValide(base, ml, 'Preprocessing');
      await reglerCartes(
        base,
        m,
        nouvelles: 8,
        echeances: [for (var i = 1; i <= 9; i++) maintenant.subtract(Duration(days: i))],
      );
      await lancer(tester);
      expect(dansCarte(find.text('Aujourd’hui')), findsOneWidget);
      expect(dansCarte(find.text('Dim. 29 nov.')), findsOneWidget);
      expect(dansCarte(find.text('Machine learning')), findsOneWidget);
      expect(dansCarte(find.text('17')), findsOneWidget);
      expect(dansCarte(find.text('cartes à réviser')), findsOneWidget);
      expect(dansCarte(find.text('9 à revoir')), findsOneWidget);
      expect(dansCarte(find.text('8 nouvelles')), findsOneWidget);
      expect(dansCarte(bouton('Réviser')), findsOneWidget);
      expect(tester.getBottomLeft(carteDuJour()).dy, greaterThan(891 - 200), reason: 'en bas, au-dessus du menu');
      expect(
        tester.getBottomLeft(carteDuJour()).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey('onglet-cours'))).dy),
      );
    },
  );

  testWidgets('US-11 CA-11 : deux cours à réviser, un bloc chacun, avec son nom et son « Réviser » (RG-24)', (
    tester,
  ) async {
    await creerModuleValide(base, (await depotCours.creer(nom: 'Machine learning')).id, 'Preprocessing');
    await creerModuleValide(base, (await depotCours.creer(nom: 'Python pour la data')).id, 'Pandas');
    await lancer(tester);
    expect(dansCarte(find.text('Machine learning')), findsOneWidget);
    expect(dansCarte(find.text('Python pour la data')), findsOneWidget);
    expect(dansCarte(bouton('Réviser')), findsNWidgets(2));
    expect(dansCarte(find.text('3')), findsNWidgets(2));
  });

  testWidgets('US-11 CA-5 : sans module validé, la carte l’explique sans « Réviser » ; « Vérifier » ouvre le module', (
    tester,
  ) async {
    await creerModuleGenere(base, (await depotCours.creer(nom: 'Machine learning')).id, 'Linear regressions');
    await lancer(tester);
    expect(dansCarte(find.text('Rien à réviser pour l’instant')), findsOneWidget);
    expect(
      dansCarte(find.textContaining('Les 3 cartes de Linear regressions attendent votre vérification')),
      findsOneWidget,
    );
    expect(dansCarte(bouton('Réviser')), findsNothing);
    await tester.tap(dansCarte(bouton('Vérifier')));
    await attendreBase(tester);
    expect(find.byType(EcranFicheModule), findsOneWidget);
  });

  testWidgets('US-11 CA-5 : un module en préparation se propose avec « Ouvrir »', (tester) async {
    final ml = (await depotCours.creer(nom: 'Machine learning')).id;
    await DepotModules(base).creer(coursId: ml, nom: 'Preprocessing');
    await lancer(tester);
    expect(dansCarte(find.textContaining('Preprocessing est en préparation')), findsOneWidget);
    expect(dansCarte(bouton('Ouvrir')), findsOneWidget);
    expect(dansCarte(bouton('Réviser')), findsNothing);
  });

  testWidgets('US-11 CA-6 : rien aujourd’hui, la carte donne la prochaine révision et son nombre de cartes', (
    tester,
  ) async {
    final ml = (await depotCours.creer(nom: 'Machine learning')).id;
    final m = await creerModuleValide(base, ml, 'Preprocessing');
    await reglerCartes(base, m, echeances: [DateTime(2026, 11, 30, 9), DateTime(2026, 11, 30, 19)]);
    await lancer(tester);
    expect(dansCarte(find.text('Tout est à jour')), findsOneWidget);
    expect(dansCarte(find.textContaining('Prochaine révision lundi 30 novembre : 2 cartes.')), findsOneWidget);
    expect(dansCarte(bouton('Réviser')), findsNothing);
  });

  testWidgets('US-11 CA-1 : « Réviser » ouvre la séance de ce cours seulement, avec « Carte 1 sur N » (RG-24)', (
    tester,
  ) async {
    final ml = (await depotCours.creer(nom: 'Machine learning')).id;
    await creerModuleValide(base, ml, 'Preprocessing');
    await creerModuleValide(base, (await depotCours.creer(nom: 'Python')).id, 'Pandas');
    await lancer(tester);
    await tester.tap(find.byKey(ValueKey('reviser-$ml')));
    await attendreBase(tester);
    expect(find.byType(EcranSeance), findsOneWidget);
    expect(find.text('Machine learning'), findsOneWidget);
    expect(find.bySemanticsLabel('Carte 1 sur 3'), findsOneWidget);
    expect(find.text('À quel moment faut-il faire le train/test split ?'), findsOneWidget);
    expect(find.text('QCM'), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('barre-seance'))).height, moreOrLessEquals(77, epsilon: 1));

    await tester.tap(bouton('Pause'));
    await attendreBase(tester);
    expect(find.byType(EcranSeance), findsNothing);
    expect(find.byType(EcranAccueil), findsOneWidget);
  });

  testWidgets('US-11 CA-7 : la séance se lance sans connexion (ENF-01)', (tester) async {
    // Aucune doublure de réseau n'est fournie à la série ni à la séance : elles ne lisent que la base locale.
    await creerModuleValide(base, (await depotCours.creer(nom: 'Machine learning')).id, 'Preprocessing');
    await lancer(tester);
    await tester.tap(dansCarte(bouton('Réviser')));
    await attendreBase(tester);
    expect(find.byType(EcranSeance), findsOneWidget);
  });
}
