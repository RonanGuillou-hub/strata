// Les fiches et les Paramètres allégés (US-63).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/ecrans/composants_fiche.dart';
import 'package:strata/ecrans/fiche_cours.dart';
import 'package:strata/ecrans/fiche_module.dart';
import 'package:strata/ecrans/parametres.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotCours depot;
  late DepotModules modules;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotCours(base);
    modules = DepotModules(base);
  });
  tearDown(() => base.close());

  Future<void> montrer(WidgetTester tester, Widget ecran) async {
    tester.view.physicalSize = const Size(822, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: themeStrata(), home: ecran));
    await attendreBase(tester);
  }

  double y(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;
  Finder bloc(String titre) => find.byKey(ValueKey('bloc-$titre'));

  Future<void> ouvrirModule(WidgetTester tester, int coursId, int moduleId) async {
    final m = (await modules.lister(coursId)).firstWhere((m) => m.id == moduleId);
    await montrer(tester, EcranFicheModule(module: m, depotModules: modules, depotRessources: DepotRessources(base)));
  }

  testWidgets('US-63 CA-1 : fiche du module, la progression d’abord, les réglages et les informations repliés', (
    tester,
  ) async {
    final cours = await depot.creer(nom: 'Python');
    final id = await creerModuleValide(base, cours.id, 'Bases');
    await ouvrirModule(tester, cours.id, id);
    expect(y(tester, find.byKey(const ValueKey('progression'))), lessThan(y(tester, bloc('Ressources'))));
    expect(y(tester, bloc('Ressources')), lessThan(y(tester, bloc('Informations'))));
    expect(find.text('Validé · Débloqué'), findsOneWidget, reason: 'le bloc replié dit l’essentiel');
    expect(find.text('Créé le'), findsNothing);
    await tester.tap(bloc('Informations'));
    await tester.pumpAndSettle();
    expect(find.text('Créé le'), findsOneWidget);
    await tester.tap(bloc('Informations'));
    await tester.pumpAndSettle();
    expect(find.text('Créé le'), findsNothing);
  });

  testWidgets('US-63 CA-1 : un bloc déplié le reste quand il sort de l’écran, et se lit avec son état', (tester) async {
    final semantique = tester.ensureSemantics();
    await montrer(
      tester,
      Scaffold(
        body: ListView(
          children: [
            const BlocRepliable(icone: Icons.info, titre: 'Bloc', resume: 'résumé', children: [Text('contenu')]),
            for (var i = 0; i < 40; i++) const SizedBox(height: 200),
          ],
        ),
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Bloc, résumé')),
      isSemantics(isButton: true, hasExpandedState: true, isExpanded: false),
    );
    await deplier(tester, 'Bloc');
    expect(find.text('contenu'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -6000));
    await tester.pumpAndSettle();
    expect(find.text('contenu'), findsNothing);
    await tester.drag(find.byType(ListView), const Offset(0, 8000));
    await tester.pumpAndSettle();
    expect(find.text('contenu'), findsOneWidget);
    semantique.dispose();
  });

  testWidgets(
    'US-63 CA-2 : fiche du cours, « Apprentissage » ouvert, le reste replié ; type fixé dans les informations',
    (tester) async {
      final cours = await depot.creer(nom: 'Python');
      await modules.creer(coursId: cours.id, nom: 'Bases');
      await montrer(tester, EcranFicheCours(cours: cours, depotCours: depot, depotModules: modules));
      expect(find.text('Passer au module suivant'), findsOneWidget, reason: 'ouvert à l’arrivée');
      expect(find.text('TYPE DE COURS'), findsNothing);
      for (final t in ['Apprentissage', 'Nom et description', 'Intelligence artificielle', 'Informations']) {
        expect(bloc(t), findsOneWidget, reason: t);
      }
      expect(find.byType(TextField), findsNothing);
      await deplier(tester, 'Informations');
      expect(find.text('Type de cours'), findsOneWidget);
      await tester.tap(bloc('Apprentissage'));
      await tester.pumpAndSettle();
      expect(find.text('Passer au module suivant'), findsNothing, reason: 'se replie comme les autres');
    },
  );

  testWidgets('US-63 CA-2 : « Langue » repliée avec son résumé, ouverte tant que le cours n’a pas de module', (
    tester,
  ) async {
    final cours = await depot.reglerLangueApprise((await depot.creer(nom: 'Anglais')).id, 'en');
    await montrer(tester, EcranFicheCours(cours: cours, depotCours: depot, depotModules: modules));
    expect(find.text('Langue apprise'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await modules.creer(coursId: cours.id, nom: 'Semaine 1');
    await montrer(tester, EcranFicheCours(cours: cours, depotCours: depot, depotModules: modules));
    const resume = 'Langue apprise, votre langue, niveau';
    expect(find.text(resume), findsOneWidget, reason: 'ce qu’on y règle, pas les valeurs');
    expect(find.text('Langue apprise'), findsNothing);
    await deplier(tester, 'Langue');
    expect(find.text(resume), findsNothing, reason: 'le résumé seulement replié');
  });

  testWidgets('US-63 CA-3 : la progression en une phrase, sans repère de seuil', (tester) async {
    final cours = await depot.creer(nom: 'Python');
    final id = await creerModuleValide(base, cours.id, 'Bases');
    await reglerCartes(base, id, nouvelles: 1, echeances: [DateTime.now().add(const Duration(days: 9))]);
    await ouvrirModule(tester, cours.id, id);
    expect(find.textContaining(RegExp(r'^\d+ cartes? retenues? sur \d+, \d+ déjà vues?$')), findsOneWidget);
    expect(find.textContaining('déblocage'), findsNothing);
    expect(find.textContaining('maîtrise'), findsNothing);
  });

  VueParametres parametres({CleEnregistree? cle, bool ambre = false}) => VueParametres(
    charge: true,
    version: 'Strata 1.0.0 (5)',
    cle: cle,
    plafond: 30,
    cleOuverte: cle == null,
    controleur: TextEditingController(),
    masquer: true,
    enCours: false,
    erreur: null,
    ouvrirCle: () {},
    basculerMasque: () {},
    saisieChangee: () {},
    enregistrer: () {},
    annuler: () {},
    sauvegarde: (ambre: ambre, texte: ambre ? 'Jamais sauvegardées' : 'Sauvegardées le 10/12'),
    sauvegarder: () {},
    restaurer: () {},
  );

  testWidgets('US-63 CA-4 : Paramètres avec une clé, le courant en haut, la clé et « À propos » repliés', (
    tester,
  ) async {
    await montrer(
      tester,
      parametres(
        cle: CleEnregistree(
          fournisseur: Fournisseur.claude,
          derniers: 'AB12',
          etat: EtatCle.verifiee,
          verifieeLe: DateTime(2026, 12, 10),
        ),
      ),
    );
    final hauteurs = [
      for (final f in [bloc('Apprentissage'), bloc('Mes données'), bloc('Intelligence artificielle'), bloc('À propos')])
        y(tester, f),
    ];
    expect(hauteurs, [...hauteurs]..sort());
    expect(find.byKey(const ValueKey('cadre-cle')), findsNothing);
    expect(find.text('Clé d’accès, modèle, nombre de cartes'), findsOneWidget);
    // Tous repliés à l'arrivée (retours du 18/12) ; la pastille de la sauvegarde reste visible (demande du 10/12).
    final pastille = find.byKey(const ValueKey('pastille-verte'));
    expect(find.byKey(const ValueKey('cadre-apprentissage')), findsNothing);
    expect(find.byKey(const ValueKey('cadre-affichage')), findsNothing);
    expect(find.byKey(const ValueKey('cadre-sauvegarde')), findsNothing);
    expect(find.text('Sauvegarder, restaurer'), findsOneWidget);
    expect(y(tester, pastille), greaterThanOrEqualTo(y(tester, bloc('Mes données')) - 12));
    // Un appui les déplie.
    for (final t in ['Apprentissage', 'Mes données']) {
      await tester.tap(bloc(t));
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('cadre-apprentissage')), findsOneWidget);
    expect(y(tester, pastille), lessThan(y(tester, find.byKey(const ValueKey('cadre-sauvegarde')))));
  });

  testWidgets('US-63 CA-4 : une clé refusée se voit même bloc replié', (tester) async {
    await montrer(
      tester,
      parametres(
        cle: const CleEnregistree(fournisseur: Fournisseur.claude, derniers: 'AB12', etat: EtatCle.refusee),
      ),
    );
    await tester.tap(bloc('Intelligence artificielle'));
    await tester.pumpAndSettle();
    expect(find.text('Clé refusée'), findsOneWidget);
  });

  testWidgets('US-63 CA-4 : Paramètres sans clé, « Clé à ajouter » en tête et ouvert', (tester) async {
    await montrer(tester, parametres(ambre: true));
    expect(find.text('Clé à ajouter'), findsOneWidget);
    expect(y(tester, find.byType(TextField)), lessThan(y(tester, bloc('Apprentissage'))));
    expect(bloc('Intelligence artificielle'), findsOneWidget);
    expect(find.byKey(const ValueKey('pastille-ambre')), findsOneWidget);
  });

  testWidgets('US-63 CA-5 : une seule pastille ambre, les lignes des mots en gris', (tester) async {
    final cours = await depot.reglerLangueApprise((await depot.creer(nom: 'Anglais')).id, 'en');
    final m = await modules.creer(coursId: cours.id, nom: 'Semaine 1');
    for (final mot in ['bank', 'to bake']) {
      await DepotMots(base).ajouter(m.id, mot);
    }
    await ouvrirModule(tester, cours.id, m.id);
    expect(find.byType(PastilleAFaire), findsOneWidget);
    expect(find.descendant(of: find.byType(PastilleAFaire), matching: find.text('2 en attente')), findsOneWidget);
    expect(find.text('3 cartes prévues'), findsNWidgets(2));
    // Ouvert à l'arrivée, il se replie ; la pastille reste visible (remarque du 10/12).
    await tester.tap(bloc('Mots'));
    await tester.pumpAndSettle();
    expect(find.text('3 cartes prévues'), findsNothing);
    expect(find.byType(PastilleAFaire), findsOneWidget);
  });

  testWidgets('US-63 CA-6 : un nouveau cours demande l’essentiel, le reste dans « Autres réglages »', (tester) async {
    await montrer(tester, EcranFicheCours(depotCours: depot, depotModules: modules));
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('TYPE DE COURS'), findsOneWidget);
    expect(find.text('APPRENTISSAGE'), findsNothing);
    await deplier(tester, 'Autres réglages');
    expect(find.text('Passer au module suivant'), findsOneWidget);
    expect(find.text('Qualité'), findsOneWidget);
  });
}
