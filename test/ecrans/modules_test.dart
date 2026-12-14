// US-02 : créer et ordonner les modules d'un cours, côté écrans (« Modules du cours » et fiche du module).
// Base en mémoire sur le PC.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/ecrans/fiche_module.dart';
import 'package:strata/ecrans/modules_du_cours.dart';
import 'package:strata/theme/couleurs_strata.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';
import '../aides/module_genere.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotModules modules;
  late int python;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    modules = DepotModules(base);
    python = (await DepotCours(base).creer(nom: 'Python')).id;
  });
  tearDown(() => base.close());

  Future<void> creer(List<String> noms) async {
    for (final nom in noms) {
      await modules.creer(coursId: python, nom: nom);
    }
  }

  Future<void> marquer(String nom, String etat, {String? progression}) => base.update(
    'module',
    {'etat_preparation': etat, 'etat_progression': ?progression},
    where: 'nom = ?',
    whereArgs: [nom],
  );

  /// Lance l'application et ouvre le cours « Python » depuis l'accueil.
  Future<void> ouvrirPython(WidgetTester tester) async {
    await tester.pumpWidget(StrataApp(base: base, coffre: CoffreMemoire()));
    await attendreBase(tester);
    await ongletCours(tester);
    await tester.tap(find.text('Python'));
    await attendreBase(tester);
  }

  Finder ligne(String nom) => find.ancestor(of: find.text(nom), matching: find.byType(LigneModule));
  Finder dansLigne(String nom, Finder element) => find.descendant(of: ligne(nom), matching: element);
  List<String> nomsAffiches(WidgetTester tester) => [
    for (final l in tester.widgetList<LigneModule>(find.byType(LigneModule))) l.module.nom,
  ];

  /// « + » ouvre l'assistant (US-24) : un nom, « Suivant » ou la touche du clavier, puis « Plus tard ».
  Future<void> creerParAssistant(WidgetTester tester, String nom, {bool clavier = false}) async {
    await tester.tap(find.byTooltip('Ajouter un module'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Nom du module'), nom);
    await tester.pump();
    if (clavier) {
      await tester.testTextInput.receiveAction(TextInputAction.next);
    } else {
      await tester.tap(bouton('Suivant'));
    }
    await attendreBase(tester);
  }

  testWidgets('US-02 ENF-05 : à l’étape 1 de l’assistant, la touche du clavier crée le module (US-24)', (tester) async {
    await ouvrirPython(tester);
    await creerParAssistant(tester, 'Bases', clavier: true);
    expect(find.text('Étape 2 sur 4'), findsOneWidget);
    await tester.tap(bouton('Plus tard'));
    await attendreBase(tester);
    expect(nomsAffiches(tester), ['Bases']);
  });

  testWidgets('US-02 ENF-05 : sur la fiche, la touche « Valider » du clavier renomme le module', (tester) async {
    await creer(['Bases']);
    await ouvrirPython(tester);
    await tester.tap(ligne('Bases'));
    await attendreBase(tester);
    await deplier(tester, 'Réglages du module');
    await tester.enterText(find.widgetWithText(TextField, 'Nom du module'), 'Les bases');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await attendreBase(tester);
    await tester.tap(find.byType(BackButton)); // bouton retour de material_ui (pageBack cherche celui de Flutter)
    await attendreBase(tester);
    expect(nomsAffiches(tester), ['Les bases']);
  });

  testWidgets('US-02 CA-6 : toucher un cours ouvre ses modules, toucher un module ouvre sa fiche', (tester) async {
    await creer(['Bases']);
    await tester.pumpWidget(StrataApp(base: base, coffre: CoffreMemoire()));
    await attendreBase(tester);
    await ongletCours(tester);
    expect(find.byIcon(Icons.chevron_right), findsNothing, reason: 'accueil : pas de flèche d’ouverture');
    await tester.tap(find.text('Python'));
    await attendreBase(tester);
    expect(find.byType(EcranModulesDuCours), findsOneWidget);
    expect(find.text('Python'), findsOneWidget, reason: 'nom du cours en titre');
    expect(
      find.byIcon(Icons.chevron_right),
      findsNothing,
      reason: 'ni sur l’accueil ni sur la liste : la ligne s’ouvre',
    );

    await tester.tap(ligne('Bases'));
    await attendreBase(tester);
    expect(find.byType(EcranFicheModule), findsOneWidget);
  });

  testWidgets('US-02 CA-1 : « + », un nom, « Suivant » : le module s’ajoute à la fin ; un nom pris est refusé', (
    tester,
  ) async {
    await creer(['Bases']);
    await ouvrirPython(tester);
    await creerParAssistant(tester, 'bases');
    expect(find.text('Un module porte déjà ce nom dans ce cours.'), findsOneWidget);
    expect(find.text('Étape 1 sur 4'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Nom du module'), 'Fonctions');
    await tester.pump();
    await tester.tap(bouton('Suivant'));
    await attendreBase(tester);
    await tester.tap(bouton('Plus tard'));
    await attendreBase(tester);
    expect(nomsAffiches(tester), ['Bases', 'Fonctions']);
  });

  testWidgets('US-02 CA-3 : depuis sa fiche, un module en préparation se renomme', (tester) async {
    await creer(['Bases']);
    await ouvrirPython(tester);
    await tester.tap(ligne('Bases'));
    await attendreBase(tester);

    // Depuis l'essai d'US-03 (26/11) : le nom est un champ de la fiche, « Enregistrer » l'enregistre, et l'on reste
    // sur la fiche, dont le titre change.
    await deplier(tester, 'Réglages du module');
    await tester.enterText(find.widgetWithText(TextField, 'Nom du module'), 'Les bases');
    await tester.pump();
    await tester.tap(bouton('Enregistrer'));
    await attendreBase(tester);
    expect(find.byType(EcranFicheModule), findsOneWidget, reason: 'on reste sur la fiche');
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Les bases')), findsOneWidget);
    await tester.tap(find.byType(BackButton)); // bouton retour de material_ui (pageBack cherche celui de Flutter)
    await attendreBase(tester);
    expect(nomsAffiches(tester), ['Les bases']);
  });

  /// Saisit la poignée de [nom] et la descend de [lignes] lignes (négatif : vers le haut), sans lâcher.
  Future<TestGesture> glisser(WidgetTester tester, String nom, double lignes) async {
    final hauteur = tester.getSize(ligne(nom)).height + 8;
    final geste = await tester.startGesture(tester.getCenter(dansLigne(nom, find.byIcon(Icons.drag_indicator))));
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      await geste.moveBy(Offset(0, hauteur * lignes / 10));
      await tester.pump(const Duration(milliseconds: 20));
    }
    return geste;
  }

  testWidgets('US-02 CA-3 : glisser la poignée d’un module en préparation change sa place', (tester) async {
    await creer(['Bases', 'Fonctions', 'Classes']);
    await ouvrirPython(tester);

    final geste = await glisser(tester, 'Bases', 2.2);
    await geste.up();
    await attendreBase(tester);

    expect(nomsAffiches(tester), ['Fonctions', 'Classes', 'Bases']);
    expect([for (final m in await modules.lister(python)) m.nom], ['Fonctions', 'Classes', 'Bases']);
  });

  testWidgets(
    'US-02 CA-3 : pendant le glissement, la carte est marine et transparente, et une ligne montre où elle tombera',
    (tester) async {
      await creer(['Bases', 'Fonctions', 'Classes']);
      await ouvrirPython(tester);

      final geste = await glisser(tester, 'Bases', 1.2);
      final vol = find.byKey(const ValueKey('vol'));
      expect(vol, findsOneWidget, reason: 'carte qui suit le doigt');
      expect(tester.widget<Card>(find.descendant(of: vol, matching: find.byType(Card))).color, CouleursStrata.marine);
      expect(
        tester.widget<Opacity>(find.byKey(const ValueKey('transparence'))).opacity,
        lessThan(1),
        reason: 'laisse voir la ligne',
      );
      final depot = find.byKey(const ValueKey('depot'));
      expect(depot, findsOneWidget);
      final yDepot = tester.getCenter(depot).dy;
      expect(
        yDepot,
        greaterThanOrEqualTo(tester.getBottomLeft(ligne('Fonctions').first).dy),
        reason: 'après « Fonctions »',
      );
      expect(yDepot, lessThanOrEqualTo(tester.getTopLeft(ligne('Classes').first).dy), reason: 'avant « Classes »');

      await geste.up();
      await attendreBase(tester);
      expect(find.byKey(const ValueKey('depot')), findsNothing, reason: 'ligne retirée une fois lâché');
      expect(nomsAffiches(tester), ['Fonctions', 'Bases', 'Classes']);
    },
  );

  testWidgets('US-80 CA-1 : un module en préparation passe devant un module validé', (tester) async {
    await creer(['Bases', 'Fonctions', 'Classes']);
    await marquer('Bases', 'valide', progression: 'debloque');
    await ouvrirPython(tester);

    final geste = await glisser(tester, 'Classes', -2.2);
    expect(find.byKey(const ValueKey('depot')), findsOneWidget);
    await geste.up();
    await attendreBase(tester);
    expect(nomsAffiches(tester), ['Classes', 'Bases', 'Fonctions']);
    final bases = (await modules.lister(python)).firstWhere((m) => m.nom == 'Bases');
    expect(bases.etatProgression, EtatProgression.debloque, reason: 'il le reste (CA-2)');
  });

  testWidgets('US-80 CA-1 : seul un module validé et bloqué n’a pas de poignée', (tester) async {
    await creer(['Bases', 'Fonctions', 'Classes', 'Fichiers']);
    await marquer('Bases', 'valide', progression: 'debloque');
    await marquer('Fonctions', 'valide', progression: 'bloque');
    await marquer('Classes', 'genere');
    await ouvrirPython(tester);
    for (final (nom, poignee) in [('Bases', true), ('Fonctions', false), ('Classes', true), ('Fichiers', true)]) {
      expect(dansLigne(nom, find.byIcon(Icons.drag_indicator)), poignee ? findsOneWidget : findsNothing, reason: nom);
    }
  });

  testWidgets('US-80 CA-4 : depuis sa fiche, un module validé se renomme', (tester) async {
    await creer(['Bases']);
    await marquer('Bases', 'valide', progression: 'debloque');
    await ouvrirPython(tester);
    await tester.tap(ligne('Bases'));
    await attendreBase(tester);

    await deplier(tester, 'Réglages du module');
    await tester.enterText(find.widgetWithText(TextField, 'Nom du module'), 'Les bases');
    await tester.pump();
    await tester.tap(bouton('Enregistrer'));
    await attendreBase(tester);
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Les bases')), findsOneWidget);
    expect([for (final m in await modules.lister(python)) m.nom], ['Les bases']);
  });

  testWidgets('US-02 CA-5 : ni la liste ni la fiche n’offrent de quoi supprimer un module', (tester) async {
    await creer(['Bases']);
    await ouvrirPython(tester);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
    expect(find.textContaining('Supprimer'), findsNothing);
    await tester.tap(ligne('Bases'));
    await attendreBase(tester);
    expect(find.byIcon(Icons.delete_outline), findsNothing);
    expect(find.textContaining('Supprimer'), findsNothing);
  });

  /// Ajoute au module [nom] une ressource découpée en [sections] sections, directement dans la base.
  Future<void> ajouterRessource(String nom, {required int sections}) async {
    final module = (await base.query('module', where: 'nom = ?', whereArgs: [nom])).single['module_id'];
    final type = (await base.query('type_ressource', limit: 1)).single['type_ressource_id'];
    final id = await base.insert('ressource', {
      'module_id': module,
      'type_ressource_id': type,
      'titre': 'r.pdf',
      'contenu': '…',
    });
    for (var i = 1; i <= sections; i++) {
      await base.insert('section', {'ressource_id': id, 'rang': i, 'contenu': '…'});
    }
  }

  testWidgets('US-03 CA-18 : la ligne d’un module en préparation compte ressources et sections, sans icône à droite', (
    tester,
  ) async {
    await creer(['Vide', 'Rempli', 'Généré']);
    await ajouterRessource('Rempli', sections: 3);
    await ajouterRessource('Rempli', sections: 20);
    await marquer('Généré', 'genere');
    await ouvrirPython(tester);

    expect(
      tester.widget<Container>(dansLigne('Rempli', find.byKey(const ValueKey('bande')))).color,
      CouleursStrata.grisMoyen,
    );
    expect(dansLigne('Rempli', find.byIcon(Icons.drag_indicator)), findsOneWidget, reason: 'poignée');

    Text compteur(String nom, String cle) => tester.widget<Text>(
      find.descendant(of: dansLigne(nom, find.byKey(ValueKey(cle))), matching: find.byType(Text)),
    );
    Icon iconeCompteur(String nom, String cle) => tester.widget<Icon>(
      find.descendant(of: dansLigne(nom, find.byKey(ValueKey(cle))), matching: find.byType(Icon)),
    );
    expect(compteur('Rempli', 'ressources').data, '2');
    expect(iconeCompteur('Rempli', 'ressources').icon, Icons.description_outlined);
    expect(iconeCompteur('Rempli', 'ressources').color, CouleursStrata.marine);
    expect(compteur('Rempli', 'sections').data, '23');
    expect(iconeCompteur('Rempli', 'sections').icon, Icons.toc);

    expect(compteur('Vide', 'ressources').data, '0');
    expect(iconeCompteur('Vide', 'ressources').icon, Icons.upload_file, reason: 'sans ressource : à ajouter');
    expect(iconeCompteur('Vide', 'ressources').color, CouleursStrata.danger);
    expect(compteur('Vide', 'ressources').style?.color, CouleursStrata.danger);
    expect(compteur('Vide', 'sections').data, '0');

    // Essai du 27/11 : l'icône « en préparation » n'apprenait rien, la ligne le dit déjà.
    expect(dansLigne('Rempli', find.byKey(const ValueKey('droite'))), findsNothing);
    expect(dansLigne('Rempli', find.byIcon(Icons.chevron_right)), findsNothing, reason: 'pas de flèche (version 13)');

    expect(
      find.bySemanticsLabel('En préparation, 2 ressources, 23 sections'),
      findsOneWidget,
      reason: 'étiquette du lecteur d’écran',
    );
    expect(find.bySemanticsLabel('En préparation, 0 ressource, 0 section'), findsOneWidget);
    expect(
      dansLigne('Généré', find.byKey(const ValueKey('ressources'))),
      findsNothing,
      reason: 'autres états plus tard',
    );
  });

  testWidgets('US-50 CA-10 : dans un cours de langue, la ligne d’un module compte ses mots, pas ses sections', (
    tester,
  ) async {
    await DepotCours(base).reglerLangueApprise(python, 'en');
    await creer(['Vide', 'Un mot', 'Semaine 1', 'Temps']);
    final ids = {for (final m in await modules.lister(python)) m.nom: m.id};
    final mots = DepotMots(base);
    await mots.ajouter(ids['Un mot']!, 'lawyer');
    await mots.ajouter(ids['Semaine 1']!, 'bank');
    await mots.ajouter(ids['Semaine 1']!, 'to gather');
    await mots.ajouter(ids['Semaine 1']!, 'present perfect', sujet: true);
    await mots.ajouter(ids['Temps']!, 'past simple', sujet: true);
    await marquer('Semaine 1', 'valide', progression: 'debloque');
    await ouvrirPython(tester);

    expect(find.byKey(const ValueKey('sections')), findsNothing);
    expect(find.byKey(const ValueKey('ressources')), findsNothing);
    Finder compteur(String nom) => dansLigne(nom, find.byKey(const ValueKey('mots')));
    void compte(String nom, String nombre, IconData icone) {
      expect(
        find.descendant(of: compteur(nom), matching: find.text(nombre)),
        findsOneWidget,
        reason: nom,
      );
      expect(
        find.descendant(of: compteur(nom), matching: find.byIcon(icone)),
        findsOneWidget,
        reason: nom,
      );
    }

    compte('Vide', '0', Icons.translate);
    compte('Un mot', '1', Icons.translate);
    compte('Semaine 1', '2', Icons.translate);
    compte('Temps', '1', Icons.rule);
    expect(find.bySemanticsLabel('En préparation, 0 mot'), findsOneWidget);
    expect(find.bySemanticsLabel('En préparation, 1 mot'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Validé, débloqué, 2 mots, 1 sujet de grammaire')), findsOneWidget);
    expect(find.bySemanticsLabel('En préparation, 1 sujet de grammaire'), findsOneWidget);
  });

  testWidgets('US-02 CA-7 : bande de préparation ; poignée sauf pour un module bloqué (US-80 CA-1)', (tester) async {
    await creer(['Validé', 'Généré', 'En préparation']);
    await marquer('Validé', 'valide', progression: 'debloque');
    await marquer('Généré', 'genere', progression: 'bloque');
    await ouvrirPython(tester);

    Color? bande(String nom) => tester.widget<Container>(dansLigne(nom, find.byKey(const ValueKey('bande')))).color;
    expect(bande('Validé'), CouleursStrata.vertVif);
    expect(bande('Généré'), CouleursStrata.ambre);
    expect(bande('En préparation'), CouleursStrata.grisMoyen, reason: 'en préparation (US-03 CA-18)');
    expect(
      tester.widget<Icon>(dansLigne('En préparation', find.byKey(const ValueKey('poignee')))).icon,
      Icons.drag_indicator,
    );
    expect(dansLigne('Généré', find.byIcon(Icons.drag_indicator)), findsOneWidget);
    expect(find.byTooltip('Ajouter un module'), findsOneWidget);
  });

  testWidgets('US-10 CA-7 : la ligne d’un module validé dit ses sections et ce qu’il reste à faire (version 15)', (
    tester,
  ) async {
    final verification = DepotVerification(base);
    for (final nom in ['Débloqué', 'Bloqué', 'Maîtrisé', 'À consolider']) {
      final id = await creerModuleGenere(base, python, nom);
      for (var c = await verification.prochaine(id); c != null; c = await verification.prochaine(id)) {
        await verification.accepter(c.id);
      }
      await verification.valider(id);
    }
    await creerModuleGenere(base, python, 'Généré');
    await marquer('Maîtrisé', 'valide', progression: 'maitrise');
    await marquer('À consolider', 'valide', progression: 'a_consolider');
    await ouvrirPython(tester);

    String aFaire(String nom) => tester
        .widget<Text>(
          find.descendant(of: dansLigne(nom, find.byKey(const ValueKey('a-faire'))), matching: find.byType(Text)).first,
        )
        .data!;
    String compte(String nom, String cle) => tester
        .widget<Text>(find.descendant(of: dansLigne(nom, find.byKey(ValueKey(cle))), matching: find.byType(Text)))
        .data!;

    // Débloqué, jamais révisé : les cartes nouvelles du jour (3, sous le plafond de 10), sans icône à droite.
    expect(aFaire('Débloqué'), '3 à réviser aujourd’hui');
    // US-11 CA-13 : l'étiquette de ce qui est à faire est en ambre plein, texte marine (règle de couleur du 27/11).
    expect(
      tester.widget<Container>(dansLigne('Débloqué', find.byKey(const ValueKey('a-faire')))).decoration,
      isA<BoxDecoration>().having((d) => d.color, 'fond', CouleursStrata.ambre),
    );
    expect(
      tester.widget<Text>(dansLigne('Débloqué', find.text('3 à réviser aujourd’hui'))).style?.color,
      CouleursStrata.marine,
    );
    expect(dansLigne('Débloqué', find.byKey(const ValueKey('etat'))), findsNothing);
    expect(dansLigne('Débloqué', find.byKey(const ValueKey('jauge-retention'))), findsOneWidget);
    expect(compte('Débloqué', 'cartes'), '3', reason: 'total des cartes actives (version 16)');
    expect(find.bySemanticsLabel('Validé, débloqué, 2 sections, 3 cartes, 3 à réviser aujourd’hui'), findsOneWidget);

    // Bloqué : rien à faire, ses compteurs et le cadenas à droite, pas de jauge.
    expect(dansLigne('Bloqué', find.byKey(const ValueKey('a-faire'))), findsNothing);
    expect(compte('Bloqué', 'cartes'), '3');
    expect(tester.widget<Icon>(dansLigne('Bloqué', find.byKey(const ValueKey('etat')))).icon, Icons.lock_outline);
    expect(dansLigne('Bloqué', find.byKey(const ValueKey('jauge-retention'))), findsNothing);

    // Maîtrisé : la coupe et ses confettis ; à consolider : la coupe seule.
    expect(dansLigne('Maîtrisé', find.byKey(const ValueKey('confettis'))), findsOneWidget);
    expect(
      tester.widget<Icon>(dansLigne('À consolider', find.byKey(const ValueKey('etat')))).icon,
      Icons.emoji_events_outlined,
    );
    expect(find.byKey(const ValueKey('confettis')), findsOneWidget, reason: 'seulement sur « maîtrisé »');

    // Sections avant l'étiquette ; nom plus grand ; noms alignés, plus de décalage (remarque de l'utilisateur).
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: dansLigne('Bloqué', find.byKey(const ValueKey('sections'))),
              matching: find.byType(Text),
            ),
          )
          .data,
      '2',
    );
    expect(tester.widget<Text>(find.text('Bloqué')).style?.fontSize, 19);
    expect(
      tester.widget<Text>(find.text('Bloqué')).style?.fontWeight,
      FontWeight.w700,
      reason: 'nom en gras (version 17)',
    );
    final xDebloque = tester.getTopLeft(find.text('Débloqué')).dx;
    // Sous les filtres (US-32 CA-6), la dernière ligne est plus bas : on la fait venir.
    await tester.scrollUntilVisible(find.text('Généré'), 200, scrollable: find.byType(Scrollable).last);
    expect(xDebloque, tester.getTopLeft(find.text('Généré')).dx);
  });

  testWidgets('US-07 CA-13 : la ligne d’un module généré dit ses sections et ses cartes à vérifier (version 15)', (
    tester,
  ) async {
    await creerModuleGenere(base, python, 'Neuf');
    final entame = await creerModuleGenere(base, python, 'Entamé');
    final fini = await creerModuleGenere(base, python, 'Fini');
    final verification = DepotVerification(base);
    await verification.accepter((await verification.prochaine(entame))!.id);
    for (var i = 0; i < 3; i++) {
      await verification.accepter((await verification.prochaine(fini))!.id);
    }
    await ouvrirPython(tester);

    for (final nom in ['Neuf', 'Entamé', 'Fini']) {
      expect(tester.widget<Container>(dansLigne(nom, find.byKey(const ValueKey('bande')))).color, CouleursStrata.ambre);
      expect(
        tester
            .widget<Icon>(
              find.descendant(of: dansLigne(nom, find.byKey(const ValueKey('sections'))), matching: find.byType(Icon)),
            )
            .icon,
        Icons.toc,
      );
      expect(dansLigne(nom, find.byKey(const ValueKey('droite'))), findsNothing, reason: 'pas d’icône à droite');
      expect(dansLigne(nom, find.byKey(const ValueKey('etat'))), findsNothing, reason: 'pas de progression');
    }
    expect(find.bySemanticsLabel('Généré, 2 sections, 3 cartes, 3 à vérifier'), findsOneWidget);
    expect(find.bySemanticsLabel('Généré, 2 sections, 3 cartes, 2 à vérifier'), findsOneWidget);
    expect(find.bySemanticsLabel('Généré, 2 sections, 3 cartes, toutes vérifiées, à valider'), findsOneWidget);
    expect(find.text('3 à vérifier'), findsOneWidget);
    expect(find.text('2 à vérifier'), findsOneWidget, reason: 'le total est déjà dans le compteur de cartes');
    expect(find.text('À valider'), findsOneWidget);
    expect(
      tester.widget<Container>(dansLigne('Neuf', find.byKey(const ValueKey('a-faire')))).decoration,
      isA<BoxDecoration>().having((d) => d.color, 'fond', CouleursStrata.ambre),
    );

    // Jauge de la vérification : seulement commencée et pas finie.
    expect(dansLigne('Neuf', find.byKey(const ValueKey('jauge'))), findsNothing);
    expect(dansLigne('Fini', find.byKey(const ValueKey('jauge'))), findsNothing);
    final jauge = tester.widget<LinearProgressIndicator>(dansLigne('Entamé', find.byKey(const ValueKey('jauge'))));
    expect(jauge.value, closeTo(1 / 3, .001));
    expect(jauge.color, CouleursStrata.ambreFonce, reason: 'la teinte de la bande, plus foncée (version 18)');
  });

  testWidgets('US-10 CA-5 : la ligne d’un module validé sans carte le dit, sans cadenas ni coupe', (tester) async {
    final sans = await creerModuleGenere(base, python, 'Rejeté');
    final verification = DepotVerification(base);
    for (var c = await verification.prochaine(sans); c != null; c = await verification.prochaine(sans)) {
      await verification.rejeter(c.id, 'fausse');
    }
    await verification.valider(sans);
    await ouvrirPython(tester);
    expect(dansLigne('Rejeté', find.text('Sans carte')), findsOneWidget);
    expect(dansLigne('Rejeté', find.byKey(const ValueKey('cartes'))), findsNothing, reason: 'pas de compteur à zéro');
    expect(dansLigne('Rejeté', find.byKey(const ValueKey('etat'))), findsNothing);
    expect(
      tester.widget<Container>(dansLigne('Rejeté', find.byKey(const ValueKey('bande')))).color,
      CouleursStrata.vertVif,
    );
  });
}
