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
import 'package:strata/ecrans/barre_seance.dart';
import 'package:strata/ecrans/changements.dart';
import 'package:strata/ecrans/fiche_module.dart';
import 'package:strata/ecrans/fil_seances.dart';
import 'package:strata/ecrans/menu_pilule.dart';
import 'package:strata/ecrans/modules_du_cours.dart';
import 'package:strata/ecrans/carte_cours.dart';
import 'package:strata/ecrans/seance.dart';
import 'package:strata/ecrans/seance_revue.dart';
import 'package:strata/regles/repetition_espacee.dart' show RepetitionEspacee;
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
    expect(find.byKey(const ValueKey('onglet-progression')), findsOneWidget, reason: 'depuis US-19');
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

  testWidgets(
    'US-30 CA-4 : l’onglet Cours dit le total des modules et des cartes, et montre les trois tuiles (CA-7 : le logo en fond)',
    (tester) async {
      final ml = (await depotCours.creer(nom: 'Machine learning')).id;
      await creerModuleValide(base, ml, 'Preprocessing');
      await creerModuleGenere(base, ml, 'Linear regressions');
      await depotCours.creer(nom: 'Statistiques');
      await lancer(tester);
      await ongletCours(tester);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('resume-cours'))).data,
        matches(RegExp(r'^2 modules · \d+ cartes$')),
      );
      expect(find.byKey(const ValueKey('bandeau-deplie')), findsOneWidget);
      expect(find.bySemanticsLabel('3 cartes à réviser aujourd’hui'), findsOneWidget);
      expect(find.bySemanticsLabel('1 module débloqué sur 2'), findsOneWidget);
      expect(find.bySemanticsLabel('0 module maîtrisé'), findsOneWidget);
      expect(find.byType(CarteCours, skipOffstage: false), findsNWidgets(2));
      expect(find.byKey(const ValueKey('filigrane-fond')), findsOneWidget, reason: 'le logo en fond de la liste');
      // Le choix du bandeau réduit est le même réglage que l'onglet Révisions.
      await tester.tap(find.byKey(const ValueKey('bandeau')));
      await attendreBase(tester);
      expect(find.byKey(const ValueKey('bandeau-reduit')), findsOneWidget);
      await tester.tap(find.text('Révisions'));
      await attendreBase(tester);
      expect(find.byKey(const ValueKey('bandeau-reduit')), findsOneWidget);
    },
  );

  testWidgets('US-11 CA-9 : l’onglet Cours liste les cours, leur étiquette ambre (US-30 CA-6 : « + » flottant)', (
    tester,
  ) async {
    final ml = (await depotCours.creer(nom: 'Machine learning')).id;
    await creerModuleValide(base, ml, 'Preprocessing');
    await creerModuleGenere(base, ml, 'Linear regressions');
    await depotCours.creer(nom: 'Statistiques');
    await lancer(tester);
    await ongletCours(tester);
    expect(find.text('Machine learning'), findsOneWidget);
    expect(find.text('Aucune ressource · Aucun module', skipOffstage: false), findsOneWidget);
    final etiquette = find.ancestor(of: find.text('3 à réviser aujourd’hui'), matching: find.byType(Container)).first;
    expect(
      tester.widget<Container>(etiquette).decoration,
      isA<BoxDecoration>().having((d) => d.color, 'fond', CouleursStrata.ambre),
    );
    expect(tester.widget<Text>(find.text('3 à réviser aujourd’hui')).style?.color, CouleursStrata.marine);
    // Le « + » flottant, en bas à droite, au-dessus du menu, comme sur la liste des modules (demande de
    // l'utilisateur du 30/11, US-30 CA-6) ; plus de bouton « Ajouter » en fin de liste.
    final plus = find.byTooltip('Ajouter un cours');
    expect(plus, findsOneWidget);
    expect(bouton('Ajouter'), findsNothing);
    final menu = tester.getRect(find.byType(MenuPilule));
    expect(tester.getRect(plus).bottom, lessThan(menu.top), reason: 'au-dessus du menu');
    expect(tester.getRect(plus).right, greaterThan(tester.view.physicalSize.width / tester.view.devicePixelRatio - 32));

    await tester.tap(find.text('Machine learning'));
    await attendreBase(tester);
    expect(find.byType(EcranModulesDuCours), findsOneWidget);
    await tester.pageBack();
    await attendreBase(tester);
    await tester.tap(find.byTooltip('Ajouter un cours'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Créer un cours')); // ou « Importer un cours » (US-86 CA-3)
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Nouveau cours'), findsOneWidget);
  });

  testWidgets('US-11 CA-12 : sans cours, Révisions explique comment commencer et « Créer » ouvre « Nouveau cours »', (
    tester,
  ) async {
    await lancer(tester);
    expect(find.text('Créez un cours et un module.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('onglet-cours')),
      findsNothing,
      reason: 'pas de menu tant qu’il n’y a rien à choisir',
    );
    await tester.tap(bouton('Créer'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Nouveau cours'), findsOneWidget);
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
    await tester.tap(bouton('Pause'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: bouton('Pause')));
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

  group('US-15 : la carte du jour après une pause ou en fin de séance', () {
    late int coursId;
    late DepotSeances seances;

    setUp(() async {
      coursId = (await depotCours.creer(nom: 'Machine learning')).id;
      await creerModuleValide(base, coursId, 'Preprocessing');
      seances = DepotSeances(base, horloge: () => maintenant, fsrs: RepetitionEspacee(flou: false));
    });

    /// Lance la séance du jour et note ses premières cartes : un QCM faux, puis les questions ouvertes au niveau
    /// donné ; une minute par carte.
    Future<SeanceOuverte> noter(WidgetTester tester, {required int cartes, bool terminer = false}) async {
      return (await tester.runAsync(() async {
        final id = await seances.commencer(coursId, await seances.serieDuJour(coursId));
        final liste = await seances.cartes((await seances.seanceDuJour(coursId))!.serie);
        const minute = Duration(minutes: 1);
        for (final (i, c) in liste.take(cartes).indexed) {
          if (i == 0) {
            await seances.repondreQcm(seanceId: id, carte: c, choix: 'Jamais', duree: minute);
          } else {
            await seances.repondreOuverte(seanceId: id, carte: c, etoiles: 3, duree: minute);
          }
        }
        if (terminer) await seances.terminer(id);
        return seances.seanceDuJour(coursId);
      }))!;
    }

    testWidgets(
      'US-15 CA-8 : en pause, la carte du jour donne les cartes restantes, ce qui est fait et « Reprendre »',
      (tester) async {
        await noter(tester, cartes: 1);
        await lancer(tester);
        expect(tester.widget<Text>(find.byKey(ValueKey('nb-$coursId'))).data, '2');
        expect(dansCarte(find.text('cartes à reprendre')), findsOneWidget);
        expect(dansCarte(find.text('Arrêtée à 8 h 00 · 1 sur 3 déjà révisée')), findsOneWidget);
        expect(dansCarte(find.text('2 nouvelles')), findsOneWidget);
        expect(dansCarte(bouton('Reprendre')), findsOneWidget);
        expect(dansCarte(bouton('Réviser')), findsNothing);
      },
    );

    testWidgets('US-15 CA-7 : « Reprendre » continue la même séance, à la première carte non notée', (tester) async {
      await noter(tester, cartes: 1);
      await lancer(tester);
      await tester.tap(dansCarte(bouton('Reprendre')));
      await attendreBase(tester);
      expect(find.byType(EcranSeance), findsOneWidget);
      expect(find.bySemanticsLabel('Carte 2 sur 3'), findsOneWidget);
      expect(await tester.runAsync(() => base.query('seance')), hasLength(1));
    });

    /// Écrit au journal un changement d'état du module [nom] pendant la séance du jour.
    Future<void> changer(WidgetTester tester, String nom, String avant, String apres) => tester.runAsync(() async {
      final module = (await base.query('module', where: 'nom = ?', whereArgs: [nom])).single['module_id'];
      final seance = (await base.query('seance')).single['seance_id'];
      await base.insert('changement_etat', {
        'module_id': module,
        'seance_id': seance,
        'ancien_etat': avant,
        'nouvel_etat': apres,
        'retention': 80.0,
      });
    });

    testWidgets('US-16 CA-2 : la carte du jour terminée donne une ligne par changement, sous un filet', (tester) async {
      await tester.runAsync(() => creerModuleValide(base, coursId, 'Linear regressions'));
      await noter(tester, cartes: 3, terminer: true);
      await changer(tester, 'Preprocessing', 'debloque', 'maitrise');
      await changer(tester, 'Linear regressions', 'bloque', 'debloque');
      await lancer(tester);
      expect(dansCarte(find.byKey(const ValueKey('changements'))), findsOneWidget);
      final lignes = tester.widgetList<LigneChangement>(dansCarte(find.byType(LigneChangement))).toList();
      expect([for (final l in lignes) l.changement.phrase], ['Preprocessing maîtrisé', 'Linear regressions débloqué']);
      expect(dansCarte(find.byIcon(Icons.emoji_events)), findsOneWidget);
      expect(dansCarte(find.byIcon(Icons.lock_open)), findsOneWidget);
      expect(dansCarte(find.text('Preprocessing maîtrisé', findRichText: true)), findsOneWidget);
    });

    testWidgets('US-16 CA-2 : « à consolider » a son rond ambre plein, icône marine', (tester) async {
      await noter(tester, cartes: 3, terminer: true);
      await changer(tester, 'Preprocessing', 'maitrise', 'a_consolider');
      await lancer(tester);
      final rond = find
          .ancestor(of: dansCarte(find.byIcon(Icons.emoji_events)), matching: find.byType(Container))
          .first;
      expect((tester.widget<Container>(rond).decoration! as BoxDecoration).color, CouleursStrata.ambre);
      expect(tester.widget<Icon>(dansCarte(find.byIcon(Icons.emoji_events))).color, CouleursStrata.marine);
    });

    testWidgets('US-16 CA-3 : sans changement, ni filet ni ligne', (tester) async {
      await noter(tester, cartes: 3, terminer: true);
      await lancer(tester);
      expect(find.byKey(const ValueKey('changements')), findsNothing);
      expect(find.byType(LigneChangement), findsNothing);
    });

    testWidgets('US-15 CA-9 : séance terminée : carte verte, score, barre de la séance, durée, prochaine séance', (
      tester,
    ) async {
      await noter(tester, cartes: 3, terminer: true);
      await lancer(tester);
      final degrade = (tester.widget<Container>(carteDuJour()).decoration! as BoxDecoration).gradient!;
      expect(degrade.colors.first, const Color(0xFF1C7D33));
      expect(dansCarte(find.byKey(const ValueKey('seance-terminee'))), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('2 justes sur 3')), findsOneWidget);
      double largeur(String bloc) => tester.getSize(dansCarte(find.byKey(ValueKey('barre-$bloc')))).width;
      expect(largeur('justes') / largeur('fausses'), moreOrLessEquals(2, epsilon: .1), reason: 'la répartition');
      expect(dansCarte(find.byKey(const ValueKey('barre-reste'))), findsNothing);
      expect(dansCarte(find.byType(BarreSeance)), findsOneWidget);
      expect(dansCarte(find.text('2 justes')), findsOneWidget);
      expect(dansCarte(find.text('1 fausse, à revoir bientôt')), findsOneWidget);
      expect(dansCarte(find.textContaining('3 min · prochaine séance demain')), findsOneWidget);
      expect(dansCarte(find.byType(FilledButton)), findsNothing, reason: 'ni « Réviser » ni « Reprendre »');
    });

    testWidgets('US-15 CA-10 : une séance laissée en pause la veille ne se reprend pas ; « Réviser » repart', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final hier = DepotSeances(base, horloge: () => maintenant.subtract(const Duration(days: 1)));
        await hier.commencer(coursId, await hier.serieDuJour(coursId));
      });
      await lancer(tester);
      expect(dansCarte(bouton('Réviser')), findsOneWidget);
      expect(dansCarte(bouton('Reprendre')), findsNothing);
    });
  });

  group('US-26 : le fil des séances', () {
    late int cours;
    late int carte;

    setUp(() async {
      cours = (await depotCours.creer(nom: 'Machine learning')).id;
      final m = await creerModuleValide(base, cours, 'Preprocessing');
      carte = (await base.query('carte', where: 'module_id = ?', whereArgs: [m])).first['carte_id']! as int;
    });

    /// Une séance passée du [jour] (« 2026-11-26 »), avec une révision par résultat.
    Future<void> seance(String jour, List<bool> resultats, {int duree = 30, DateTime? debut}) async {
      final id = await base.insert('seance', {
        'cours_id': cours,
        'date_jour': jour,
        'date_debut': ?debut?.toUtc().toIso8601String(),
        'nb_cartes_prevues': resultats.length,
        'nb_cartes_revisees': resultats.length,
        'comptee': 1,
      });
      for (final r in resultats) {
        await base.insert('revision', {
          'carte_id': carte,
          'seance_id': id,
          'resultat': r ? 'bien' : 'a_revoir',
          'duree_secondes': duree,
        });
      }
    }

    Finder seancePassee(int i) => find.byKey(ValueKey('seance-$i'));

    testWidgets('US-26 CA-1 : les séances passées forment un fil daté, sans coche, qui aboutit à la carte du jour', (
      tester,
    ) async {
      await seance('2026-11-26', [true, false]);
      await seance('2026-11-27', [true]);
      await seance('2026-11-28', [true, true, false]);
      await lancer(tester);
      double haut(int i) => tester.getTopLeft(seancePassee(i)).dy;
      expect(haut(0), greaterThan(haut(1)), reason: 'la plus récente en bas');
      expect(tester.getTopLeft(carteDuJour()).dy, greaterThan(haut(0)), reason: 'la carte du jour termine le fil');
      // Avec l'heure et le temps passé (US-88), la plus ancienne est plus haut que l'écran du test.
      await tester.drag(find.byKey(const ValueKey('fil')), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(haut(1), greaterThan(haut(2)));
      expect(find.byIcon(Icons.check), findsNothing, reason: 'une séance du fil est toujours faite (11/12)');
      expect(find.byType(LienDuFil), findsNWidgets(3));
      expect(find.textContaining(RegExp(r'^SAM. 28 NOV.')), findsOneWidget);
      // Sur toute la largeur, comme la carte du jour.
      expect(tester.getSize(seancePassee(0)).width, tester.getSize(carteDuJour()).width);
    });

    testWidgets('US-26 CA-3 : chaque séance donne son cours, son score et la barre de la séance', (tester) async {
      await seance('2026-11-28', [true, false, true]);
      await lancer(tester);
      final s = seancePassee(0);
      expect(find.descendant(of: s, matching: find.text('Machine learning')), findsOneWidget);
      expect(find.descendant(of: s, matching: find.text('2/3  justes', findRichText: true)), findsOneWidget);
      double largeur(String bloc) =>
          tester.getSize(find.descendant(of: s, matching: find.byKey(ValueKey('barre-$bloc')))).width;
      expect(largeur('justes') / largeur('fausses'), moreOrLessEquals(2, epsilon: .1), reason: 'la répartition');
      final retrait = find.descendant(of: s, matching: find.byKey(const ValueKey('seance-en-retrait')));
      expect(tester.widget<Opacity>(retrait).opacity, .75, reason: 'en retrait de la carte du jour');
      final marqueur = find.descendant(of: s, matching: find.byKey(const ValueKey('marqueur-moitie')));
      expect((tester.widget<Container>(marqueur).decoration! as BoxDecoration).color, CouleursStrata.marine);
    });

    testWidgets('US-31 CA-1 : le bouton à l’œil d’une séance du fil, ou la carte elle-même, ouvre la séance revue', (
      tester,
    ) async {
      await seance('2026-11-26', [true, false]);
      await lancer(tester);
      final oeil = find.byTooltip('Revoir la séance du jeudi 26 novembre');
      expect(oeil, findsOneWidget);
      expect(
        tester.getSize(find.byKey(const ValueKey('revoir-seance'))).height,
        greaterThanOrEqualTo(48),
        reason: 'zone d’appui',
      );
      await tester.tap(oeil);
      await attendreBase(tester);
      expect(find.byType(EcranSeanceRevue), findsOneWidget);
      expect(find.text('Séance du jeudi 26 novembre'), findsOneWidget);
      await tester.pageBack();
      await attendreBase(tester);
      await tester.tap(find.descendant(of: seancePassee(0), matching: find.text('Machine learning')));
      await attendreBase(tester);
      expect(find.byType(EcranSeanceRevue), findsOneWidget, reason: 'un appui sur la carte fait de même');
    });

    testWidgets('US-31 CA-1 : « Revoir » sur la carte du jour terminée ouvre la séance d’aujourd’hui', (tester) async {
      final id = await base.insert('seance', {
        'cours_id': cours,
        'date_jour': '2026-11-29',
        'nb_cartes_prevues': 1,
        'nb_cartes_revisees': 1,
        'comptee': 1,
        'serie': '[$carte]',
        'date_fin': maintenant.toUtc().toIso8601String(),
      });
      await base.insert('revision', {'carte_id': carte, 'seance_id': id, 'resultat': 'bien', 'duree_secondes': 30});
      await lancer(tester);
      final revoir = find.descendant(of: carteDuJour(), matching: bouton('Revoir'));
      expect(revoir, findsOneWidget);
      expect(find.descendant(of: revoir, matching: find.byIcon(Icons.visibility_outlined)), findsOneWidget);
      await tester.tap(revoir);
      await attendreBase(tester);
      expect(find.text('Séance du dimanche 29 novembre'), findsOneWidget);
      expect(find.byKey(const ValueKey('ligne-revue-1')), findsOneWidget);
    });

    testWidgets('US-26 CA-2 : l’onglet s’ouvre sur la carte du jour ; on remonte pour charger les plus anciennes', (
      tester,
    ) async {
      for (var j = 1; j <= 25; j++) {
        await seance('2026-10-${j.toString().padLeft(2, '0')}', [true]);
      }
      await lancer(tester);
      expect(tester.getRect(carteDuJour()).bottom, lessThan(891 - 80), reason: 'visible au-dessus du menu');
      expect(seancePassee(24), findsNothing);
      await tester.dragUntilVisible(seancePassee(24), find.byKey(const ValueKey('fil')), const Offset(0, 300));
      await attendreBase(tester);
      expect(
        find.textContaining(RegExp(r'^JEU. 1 OCT.')),
        findsOneWidget,
        reason: 'la plus ancienne, chargée en remontant',
      );
    });

    testWidgets('US-26 CA-5 : la séance d’aujourd’hui reste dans la carte du jour, pas dans le fil', (tester) async {
      await seance('2026-11-29', [true]);
      await lancer(tester);
      expect(seancePassee(0), findsNothing);
    });

    testWidgets('US-26 CA-5 : un autre cours reste à réviser : la séance terminée aujourd’hui est dans le fil', (
      tester,
    ) async {
      Future<int> seanceDuJour() async {
        final id = await base.insert('seance', {
          'cours_id': cours,
          'date_jour': '2026-11-29',
          'nb_cartes_prevues': 1,
          'nb_cartes_revisees': 1,
          'comptee': 1,
          'serie': '[$carte, ${carte + 1}]',
          'date_fin': maintenant.toUtc().toIso8601String(),
        });
        await base.insert('revision', {'carte_id': carte, 'seance_id': id, 'resultat': 'bien', 'duree_secondes': 30});
        return id;
      }

      await seance('2026-11-28', [true, true]);
      final id = await seanceDuJour();
      final autre = (await depotCours.creer(nom: 'Verbes')).id;
      await creerModuleValide(base, autre, 'Semaine 1');
      await lancer(tester);
      expect(dansCarte(find.text('Verbes')), findsOneWidget);
      expect(
        find.descendant(of: seancePassee(0), matching: find.textContaining(RegExp(r'^DIM. 29 NOV.'))),
        findsOneWidget,
      );
      expect(find.descendant(of: seancePassee(0), matching: find.text('Machine learning')), findsOneWidget);
      // Le bloc « Encore » (US-70) prend de la place : la veille est plus haut dans le fil.
      await tester.drag(find.byKey(const ValueKey('fil')), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: seancePassee(1), matching: find.textContaining(RegExp(r'^SAM. 28 NOV.'))),
        findsOneWidget,
      );

      // En pause, elle est sur la carte du jour, pas dans le fil.
      await base.update('seance', {'date_fin': null}, where: 'seance_id = ?', whereArgs: [id]);
      await tester.pumpWidget(const SizedBox());
      await lancer(tester);
      expect(dansCarte(find.text('Machine learning')), findsOneWidget);
      expect(find.textContaining(RegExp(r'^DIM. 29 NOV.')), findsNothing);
    });

    testWidgets('US-26 CA-6 : le lecteur d’écran dit une séance en une phrase, et lit la carte du jour en premier', (
      tester,
    ) async {
      await seance('2026-11-26', List.generate(18, (i) => i >= 2));
      await lancer(tester);
      expect(find.bySemanticsLabel(RegExp('^jeudi 26 novembre, .*Machine learning, 16 justes sur 18')), findsOneWidget);
      final fil = tester.widget<ListView>(find.byKey(const ValueKey('fil')));
      expect(fil.reverse, isTrue, reason: 'la carte du jour est le premier élément de la liste');
    });

    test('US-88 CA-2 : le temps passé s’arrondit à la minute ; moins d’une minute se dit', () {
      expect(tempsPasse(const Duration(seconds: 25)), 'moins d’1 min');
      expect(tempsPasse(const Duration(seconds: 90)), '2 min');
      expect(tempsPasse(const Duration(minutes: 75)), '75 min');
    });

    test('US-88 CA-1 : l’heure s’écrit à la française, minutes sur deux chiffres', () {
      expect(heureCourte(DateTime(2026, 11, 26, 0, 5)), '0 h 05');
      expect(heureCourte(DateTime(2026, 11, 26, 18, 42)), '18 h 42');
    });

    testWidgets('US-88 CA-1 : l’en-tête d’une séance passée donne l’heure de son début', (tester) async {
      await seance('2026-11-26', [true, false], debut: DateTime(2026, 11, 26, 18, 42));
      await lancer(tester);
      expect(
        find.descendant(of: seancePassee(0), matching: find.text('JEU. 26 NOV. · 18 h 42 · 1 min')),
        findsOneWidget,
      );
    });

    testWidgets('US-88 CA-2 : le temps passé s’affiche à côté de l’heure (essai d’US-92 du 16/12)', (tester) async {
      await seance('2026-11-26', List.filled(12, true), duree: 60, debut: DateTime(2026, 11, 26, 9, 5));
      await lancer(tester);
      expect(
        find.descendant(of: seancePassee(0), matching: find.text('JEU. 26 NOV. · 9 h 05 · 12 min')),
        findsOneWidget,
      );
    });

    testWidgets('US-88 CA-5 : le lecteur d’écran dit l’heure et le temps passé avec la séance', (tester) async {
      await seance('2026-11-26', List.generate(18, (i) => i >= 2), debut: DateTime(2026, 11, 26, 18, 42));
      await lancer(tester);
      expect(
        find.bySemanticsLabel(
          'jeudi 26 novembre, à 18 h 42, Machine learning, 16 justes sur 18, en 9 min, 2 flammes gagnées',
        ),
        findsOneWidget,
      );
    });

    testWidgets('US-26 CA-7 : la carte du jour estime la durée de la séance d’après les séances passées', (
      tester,
    ) async {
      await seance('2026-11-28', [true, true], duree: 40);
      await lancer(tester);
      // 3 cartes nouvelles à 40 s : 2 min.
      expect(dansCarte(find.text('Environ 2 min')), findsOneWidget);
    });

    testWidgets('US-26 CA-7 : sans séance passée, pas de durée estimée', (tester) async {
      await lancer(tester);
      expect(dansCarte(find.textContaining('Environ')), findsNothing);
    });
  });

  group('US-18 : le bandeau et le prochain cap', () {
    late int cours;
    late int module;

    setUp(() async {
      cours = (await depotCours.creer(nom: 'Machine learning')).id;
      module = await creerModuleValide(base, cours, 'Preprocessing');
    });

    Finder tuile(int i) => find.byKey(ValueKey('tuile-$i'));

    /// Une séance comptée le [jour] (« 2026-11-27 »).
    Future<void> seance(String jour) => base.insert('seance', {
      'cours_id': cours,
      'date_jour': jour,
      'nb_cartes_prevues': 1,
      'nb_cartes_revisees': 1,
      'comptee': 1,
    });

    /// Les [n] premières cartes du module sont retenues durablement (prochaine révision dans 30 jours).
    Future<void> retenir(int n) async {
      final ids = [
        for (final l in await base.query('carte', where: 'module_id = ?', whereArgs: [module], orderBy: 'carte_id'))
          l['carte_id']! as int,
      ];
      for (final id in ids.take(n)) {
        await base.update(
          'carte',
          {
            'etat_memorisation': 'revision',
            'date_revision': maintenant.subtract(const Duration(days: 1)).toUtc().toIso8601String(),
            'date_echeance': maintenant.add(const Duration(days: 30)).toUtc().toIso8601String(),
          },
          where: 'carte_id = ?',
          whereArgs: [id],
        );
      }
    }

    testWidgets('US-18 CA-5 : trois tuiles : cartes à réviser aujourd’hui, séances des 7 jours, prochain cap', (
      tester,
    ) async {
      await seance('2026-11-27');
      await seance('2026-11-20'); // il y a 9 jours : non comptée
      await lancer(tester);
      expect(find.byKey(const ValueKey('bandeau-deplie')), findsOneWidget);
      expect(find.bySemanticsLabel('3 cartes à réviser aujourd’hui'), findsOneWidget);
      expect(find.bySemanticsLabel('1 séance ces 7 derniers jours'), findsOneWidget);
      expect(find.descendant(of: tuile(0), matching: find.text('3')), findsOneWidget);
      expect(find.descendant(of: tuile(1), matching: find.text('1')), findsOneWidget);
      expect(find.byKey(const ValueKey('anneau')), findsOneWidget);
      // En haut, sous la barre du haut, au-dessus du fil.
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('bandeau'))).dy,
        lessThan(tester.getTopLeft(carteDuJour()).dy),
      );
    });

    testWidgets('US-20 CA-6 : l’anneau du prochain cap porte la coupe pour un cap à 80 %', (tester) async {
      await lancer(tester);
      expect(find.descendant(of: tuile(2), matching: find.text('Preprocessing, maîtrisé à 80 %')), findsOneWidget);
      expect(tester.widget<Icon>(find.byKey(const ValueKey('icone-cap'))).icon, Icons.emoji_events);
    });

    testWidgets('US-20 CA-6 : l’anneau porte le cadenas ouvert pour un cap à 50 %', (tester) async {
      await creerModuleValide(base, cours, 'Linear regressions'); // bloqué
      await lancer(tester);
      expect(
        find.descendant(of: tuile(2), matching: find.text('Preprocessing, débloque le suivant à 50 %')),
        findsOneWidget,
      );
      expect(tester.widget<Icon>(find.byKey(const ValueKey('icone-cap'))).icon, Icons.lock_open);
    });

    testWidgets('US-18 CA-2 : le prochain cap nomme le module, sa rétention et l’écart (CA-3 : 50 % tant que le '
        'suivant est bloqué)', (tester) async {
      await creerModuleValide(base, cours, 'Linear regressions'); // bloqué
      await retenir(1); // le QCM, poids 2 sur 4 : 50 % — le cap passe à 80 %
      await lancer(tester);
      expect(find.descendant(of: tuile(2), matching: find.text('50 %')), findsOneWidget);
      expect(
        find.descendant(of: tuile(2), matching: find.text('Preprocessing, débloque le suivant à 50 %')),
        findsNothing,
        reason: 'à 50 %, le déblocage est acquis',
      );
      expect(find.descendant(of: tuile(2), matching: find.text('Preprocessing, maîtrisé à 80 %')), findsOneWidget);
      expect(
        find.bySemanticsLabel('Prochain cap : Preprocessing, 50 %, encore 30 points pour le maîtriser'),
        findsOneWidget,
      );
    });

    testWidgets('US-18 CA-3 : sous 50 %, avec un suivant bloqué, le cap est son déblocage', (tester) async {
      await creerModuleValide(base, cours, 'Linear regressions');
      await lancer(tester);
      expect(
        find.bySemanticsLabel('Prochain cap : Preprocessing, 0 %, encore 50 points pour débloquer le suivant'),
        findsOneWidget,
      );
    });

    testWidgets('US-18 CA-6 : un appui réduit le bandeau à 48 dp ; le choix est gardé d’une ouverture à l’autre', (
      tester,
    ) async {
      await lancer(tester);
      expect(find.bySemanticsLabel('Réduire le résumé'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('bandeau')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('bandeau-reduit')), findsOneWidget);
      expect(find.bySemanticsLabel('Déplier le résumé'), findsOneWidget);
      // Réduit, chaque chiffre garde son libellé pour le lecteur d'écran.
      expect(find.bySemanticsLabel('3 cartes à réviser aujourd’hui'), findsOneWidget);
      await tester.runAsync(() async => expect(await DepotParametres(base).bandeauReduit(), isTrue));
      await tester.pumpWidget(const SizedBox());
      await lancer(tester);
      expect(find.byKey(const ValueKey('bandeau-reduit')), findsOneWidget, reason: 'retrouvé à l’ouverture suivante');
      await tester.tap(find.byKey(const ValueKey('bandeau')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('bandeau-deplie')), findsOneWidget);
    });

    testWidgets('US-18 CA-6 : remonter le fil réduit le bandeau ; revenir à la carte du jour le déplie', (
      tester,
    ) async {
      final carte = (await base.query('carte', where: 'module_id = ?', whereArgs: [module])).first['carte_id']! as int;
      for (var j = 1; j <= 12; j++) {
        final id = await base.insert('seance', {
          'cours_id': cours,
          'date_jour': '2026-11-${j.toString().padLeft(2, '0')}',
          'nb_cartes_prevues': 1,
          'nb_cartes_revisees': 1,
          'comptee': 1,
        });
        await base.insert('revision', {'carte_id': carte, 'seance_id': id, 'resultat': 'bien', 'duree_secondes': 9});
      }
      await lancer(tester);
      expect(find.byKey(const ValueKey('bandeau-deplie')), findsOneWidget);
      await tester.drag(find.byKey(const ValueKey('fil')), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('bandeau-reduit')), findsOneWidget);
      await tester.drag(find.byKey(const ValueKey('fil')), const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('bandeau-deplie')), findsOneWidget);
    });

    testWidgets('US-18 CA-4 : après une séance mise en pause, les chiffres sont à jour', (tester) async {
      await lancer(tester);
      await tester.tap(dansCarte(bouton('Réviser')));
      await attendreBase(tester);
      await tester.tap(find.text('Avant toute transformation'));
      await attendreBase(tester);
      await tester.tap(bouton('Pause'));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: bouton('Pause')));
      await attendreBase(tester);
      expect(find.bySemanticsLabel('2 cartes à réviser aujourd’hui'), findsOneWidget);
      expect(find.bySemanticsLabel('1 séance ces 7 derniers jours'), findsOneWidget);
    });
  });

  group('US-43 : enchaîner une séance de plus', () {
    late int coursId;
    late DepotSeances seances;

    setUp(() async {
      coursId = (await depotCours.creer(nom: 'Machine learning')).id;
      final module = await creerModuleValide(base, coursId, 'Preprocessing');
      await reglerCartes(base, module, nouvelles: 13);
      seances = DepotSeances(base, horloge: () => maintenant, fsrs: RepetitionEspacee(flou: false));
    });

    /// Lance une séance sur la série composée maintenant et note ses [cartes] premières cartes, la première « à
    /// revoir » (★), les autres ★★★ ; une minute par carte. Renvoie les identifiants de la série.
    Future<List<int>> seance(WidgetTester tester, {int? cartes, bool terminer = true}) async =>
        (await tester.runAsync(() async {
          final serie = await seances.serieDuJour(coursId);
          final id = await seances.commencer(coursId, serie);
          final liste = await seances.cartes(serie.ids);
          for (final (i, c) in liste.take(cartes ?? liste.length).indexed) {
            await seances.repondreOuverte(
              seanceId: id,
              carte: c,
              etoiles: i == 0 ? 1 : 3,
              duree: const Duration(minutes: 1),
            );
          }
          if (terminer) await seances.terminer(id);
          return serie.ids;
        }))!;

    Finder encore() => find.byKey(const ValueKey('encore'));
    Finder dansEncore(Finder f) => find.descendant(of: encore(), matching: f);

    testWidgets('US-43 CA-1 : sous la carte du jour verte, un bloc translucide « Encore », ligne et « Réviser »', (
      tester,
    ) async {
      await seance(tester);
      await lancer(tester);
      expect(
        dansCarte(find.byKey(const ValueKey('seance-terminee'))),
        findsOneWidget,
        reason: 'la carte du jour reste verte',
      );
      expect(encore(), findsOneWidget);
      expect(tester.getRect(encore()).top, greaterThan(tester.getRect(carteDuJour()).bottom), reason: 'en dessous');
      final lien = find.byKey(const ValueKey('lien-encore'));
      expect(tester.getRect(lien).top, tester.getRect(carteDuJour()).bottom, reason: 'un trait relie les deux');
      expect(tester.getRect(lien).bottom, tester.getRect(encore()).top);
      expect(find.descendant(of: lien, matching: find.byKey(const ValueKey('coche'))), findsNothing);
      expect(dansEncore(find.text('Nouvelle révision de 3 cartes ?')), findsOneWidget);
      expect(dansEncore(find.text('Machine learning · 3 nouvelles')), findsOneWidget);
      expect(tester.widget(dansEncore(bouton('Réviser'))), isA<OutlinedButton>(), reason: 'contour');
      expect(dansEncore(find.byType(FilledButton)), findsNothing);
      final fond = (tester.widget<Container>(encore()).decoration! as BoxDecoration).color!;
      expect(fond.a, lessThan(1), reason: 'fond translucide');
    });

    testWidgets('US-43 CA-2 : « Réviser » lance une séance de plus, sans carte déjà vue aujourd’hui (CA-3)', (
      tester,
    ) async {
      final premiere = await seance(tester);
      expect(premiere, hasLength(10), reason: '10 nouvelles au plus');
      await lancer(tester);
      await tester.tap(dansEncore(bouton('Réviser')));
      await attendreBase(tester);
      expect(find.byType(EcranSeance), findsOneWidget);
      expect(find.bySemanticsLabel('Carte 1 sur 3'), findsOneWidget);
      final lignes = await tester.runAsync(() => base.query('seance', orderBy: 'seance_id'));
      expect(lignes, hasLength(2));
      final seconde = (await tester.runAsync(() => seances.seanceDuJour(coursId)))!.serie;
      expect(seconde.toSet().intersection(premiere.toSet()), isEmpty, reason: 'même la carte notée « à revoir »');
    });

    testWidgets('US-43 CA-2 : une séance de plus prend jusqu’à 20 cartes nouvelles, sans le plafond de 10', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final module = (await base.query('module', where: 'nom = ?', whereArgs: ['Preprocessing'])).single;
        await reglerCartes(base, module['module_id']! as int, nouvelles: 40);
      });
      expect(await seance(tester), hasLength(10), reason: 'la séance du jour garde 10 nouvelles au plus');
      final enPlus = (await tester.runAsync(() => seances.serieDePlus(coursId)))!;
      expect(enPlus.taille, 20);
      expect(enPlus.nouvelles, hasLength(20));
      await lancer(tester);
      expect(dansEncore(find.text('Nouvelle révision de 20 cartes ?')), findsOneWidget);
    });

    testWidgets('US-43 CA-4 : une séance de plus en pause : la carte reste verte, la ligne dit « Reprendre »', (
      tester,
    ) async {
      await seance(tester);
      await seance(tester, cartes: 1, terminer: false);
      await lancer(tester);
      expect(dansCarte(find.byKey(const ValueKey('seance-terminee'))), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('9 justes sur 10')), findsOneWidget, reason: 'la première séance seule');
      expect(dansEncore(find.text('Reprendre la révision de 2 cartes ?')), findsOneWidget);
      expect(dansEncore(bouton('Reprendre')), findsOneWidget);
      await tester.tap(dansEncore(bouton('Reprendre')));
      await attendreBase(tester);
      expect(find.bySemanticsLabel('Carte 2 sur 3'), findsOneWidget);
      expect(await tester.runAsync(() => base.query('seance')), hasLength(2), reason: 'la même séance continue');
    });

    testWidgets('US-43 CA-5 : deux séances terminées : la carte du jour donne le cumul de la journée', (tester) async {
      await seance(tester);
      await seance(tester);
      await lancer(tester);
      expect(find.bySemanticsLabel(RegExp('11 justes sur 13')), findsOneWidget);
      expect(dansCarte(find.textContaining('13 min')), findsOneWidget);
      expect(dansCarte(find.byType(BarreSeance)), findsOneWidget);
    });

    testWidgets('US-43 CA-6 : plus aucune carte disponible, pas de bloc « Encore »', (tester) async {
      await seance(tester);
      await seance(tester);
      await lancer(tester);
      expect(encore(), findsNothing);
    });

    /// Un second cours, avec trois cartes nouvelles à réviser.
    Future<int> autreCours(WidgetTester tester) async => (await tester.runAsync(() async {
      final id = (await depotCours.creer(nom: 'Statistiques')).id;
      await reglerCartes(base, await creerModuleValide(base, id, 'Tests'), nouvelles: 3);
      return id;
    }))!;

    testWidgets('US-70 CA-1 : un cours terminé propose sa séance de plus, l’autre cours restant à réviser', (
      tester,
    ) async {
      await autreCours(tester);
      final premiere = await seance(tester);
      await lancer(tester);
      expect(dansCarte(find.byKey(const ValueKey('seance-terminee'))), findsNothing);
      expect(dansCarte(find.textContaining('Statistiques')), findsOneWidget, reason: 'la carte du jour d’abord');
      expect(tester.getRect(encore()).top, greaterThan(tester.getRect(carteDuJour()).bottom));
      expect(dansEncore(find.text('Machine learning · 3 nouvelles')), findsOneWidget);
      await tester.tap(dansEncore(bouton('Réviser')));
      await attendreBase(tester);
      expect(find.byType(EcranSeance), findsOneWidget);
      final seconde = (await tester.runAsync(() => seances.seanceDuJour(coursId)))!.serie;
      expect(seconde.toSet().intersection(premiere.toSet()), isEmpty);
    });

    testWidgets('US-70 CA-2 : pas de séance de plus pour un cours dont la séance du jour n’est pas terminée', (
      tester,
    ) async {
      await autreCours(tester);
      await lancer(tester);
      expect(encore(), findsNothing, reason: 'aucun cours terminé');
      await seance(tester, cartes: 1, terminer: false);
      await lancer(tester);
      expect(encore(), findsNothing, reason: 'une séance en pause');
    });

    testWidgets('US-70 CA-3 : une séance de plus commencée laisse l’autre séance du jour inchangée', (tester) async {
      final autre = await autreCours(tester);
      await seance(tester);
      final avant = (await tester.runAsync(() => seances.serieDuJour(autre)))!.ids;
      await seance(tester, cartes: 1, terminer: false);
      await lancer(tester);
      expect(dansCarte(find.textContaining('Statistiques')), findsOneWidget);
      expect(dansCarte(find.textContaining('Machine learning')), findsNothing);
      expect(dansEncore(find.text('Reprendre la révision de 2 cartes ?')), findsOneWidget);
      expect((await tester.runAsync(() => seances.serieDuJour(autre)))!.ids, avant);
    });

    testWidgets('US-43 CA-7 : le lecteur d’écran lit la ligne d’un trait', (tester) async {
      await seance(tester);
      await lancer(tester);
      expect(
        find.bySemanticsLabel(
          'Nouvelle révision de 3 cartes ?, Machine learning, 3 nouvelles, 6 flammes à gagner, Réviser',
        ),
        findsOneWidget,
      );
    });
  });
}
