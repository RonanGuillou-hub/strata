// US-81 : la composition de la série du jour d'un cours de langue, dans la légende de la carte du jour (maquette de
// l'accueil v10, inchangée). Heure fixe : lundi 14 décembre 2026, 8 h.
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
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';

final maintenant = DateTime(2026, 12, 14, 8);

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

  Finder dansCarte(String texte) =>
      find.descendant(of: find.byKey(const ValueKey('carte-du-jour')), matching: find.text(texte));

  /// Un cours d'anglais : 9 cartes à revoir et 10 cartes de mots nouvelles, puis un sujet de grammaire de 5 cartes.
  Future<void> anglais({bool grammaire = true}) async {
    final id = (await depotCours.reglerLangueApprise((await depotCours.creer(nom: 'Anglais')).id, 'en')).id;
    final mots = await creerModuleValide(base, id, 'Semaine 1');
    await reglerCartes(
      base,
      mots,
      nouvelles: 10,
      echeances: [for (var i = 1; i <= 9; i++) maintenant.subtract(Duration(days: i))],
    );
    if (!grammaire) return;
    final sujet = await creerModuleValide(base, id, 'Grammaire');
    await reglerCartes(base, sujet, nouvelles: 5);
    await base.rawUpdate(
      "UPDATE ressource SET type_ressource_id = (SELECT type_ressource_id FROM type_ressource WHERE code = 'sujet') "
      'WHERE module_id = ?',
      [sujet],
    );
  }

  testWidgets('US-81 CA-5 : la légende dit la composition de la série : à revoir, mots nouveaux, grammaire', (
    tester,
  ) async {
    await anglais();
    await lancer(tester);
    expect(dansCarte('22'), findsOneWidget);
    expect(dansCarte('9 à revoir'), findsOneWidget);
    expect(dansCarte('10 mots nouveaux'), findsOneWidget);
    expect(dansCarte('3 de grammaire'), findsOneWidget);
    expect(find.textContaining('nouvelles'), findsNothing);
  });

  testWidgets('US-81 CA-5 : une part vide n’est pas dite', (tester) async {
    await anglais(grammaire: false);
    await lancer(tester);
    expect(dansCarte('10 mots nouveaux'), findsOneWidget);
    expect(find.textContaining('de grammaire'), findsNothing);
  });

  testWidgets('US-97 CA-5 : les cartes d’un module de documents se comptent à part des mots', (tester) async {
    await anglais();
    final id = (await depotCours.lister()).single.id;
    final fiche = await creerModuleValide(base, id, 'Verbes en -ing');
    await reglerCartes(base, fiche, nouvelles: 6);
    await base.update('module', {'contenu': 'documents'}, where: 'module_id = ?', whereArgs: [fiche]);
    await lancer(tester);
    expect(dansCarte('10 mots nouveaux'), findsOneWidget);
    expect(dansCarte('3 de grammaire'), findsOneWidget);
    expect(dansCarte('6 de documents'), findsOneWidget);
  });

  testWidgets('US-81 CA-8 : la composition se lit avec la carte du cours', (tester) async {
    final semantique = tester.ensureSemantics();
    await anglais();
    await lancer(tester);
    expect(
      find.bySemanticsLabel(
        'Anglais : 22 cartes à réviser, 9 à revoir, 10 mots nouveaux, 3 de grammaire, 44 flammes à gagner',
      ),
      findsOneWidget,
    );
    semantique.dispose();
  });
}
