// US-75 : demander les mots d'un thème depuis l'écran « Mots » (maquette du 13/12/2026, variante A : la liste à relire
// sous le formulaire, avec des interrupteurs). Le service d'IA est une doublure.
import 'dart:convert';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/ecrans/mots.dart';
import 'package:strata/regles/generateur.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';
import '../aides/service_ia.dart';

String reponse(List<(String, String)> mots, {String precision = ''}) => jsonEncode({
  'niveau': 'B1',
  'precision': precision,
  'mots': [
    for (final (m, s) in mots) {'mot': m, 'sens': s},
  ],
});

void main() {
  sqfliteFfiInit();
  late Database base;
  late Module semaine1;
  late DepotMots mots;
  late ServiceIaFactice service;
  late Generateur generateur;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    final depot = DepotCours(base);
    final anglais = await depot.reglerLangueApprise((await depot.creer(nom: 'Anglais')).id, 'en');
    semaine1 = await DepotModules(base).creer(coursId: anglais.id, nom: 'Semaine 1');
    mots = DepotMots(base);
    service = ServiceIaFactice();
    final depotCle = DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice());
    await depotCle.enregistrer('sk-ant-cle-essai-1234');
    generateur = Generateur(base: base, service: service, depotCle: depotCle);
  });
  tearDown(() => base.close());

  Future<void> ouvrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranMots(
          moduleId: semaine1.id,
          nomModule: 'Semaine 1',
          nomCours: 'Anglais',
          langue: 'anglais',
          depot: mots,
          generateur: generateur,
        ),
      ),
    );
    await attendreBase(tester);
    await tester.tap(find.text('Thème'));
    await attendreBase(tester);
  }

  /// Écrit le thème, « Proposer », et le service répond [json].
  Future<void> proposer(WidgetTester tester, String json, {String theme = 'la cuisine'}) async {
    await tester.enterText(find.byKey(const ValueKey('champ-theme')), theme);
    await tester.pump();
    await tester.tap(bouton('Proposer'));
    await tester.pump();
    expect(find.text('Strata cherche 20 mots…'), findsOneWidget);
    service.repondre(json);
    await attendreBase(tester);
  }

  testWidgets('US-75 CA-1 : « Thème » à côté de « Mot » et « Grammaire », 20 mots au départ, 10, 20 ou 30', (
    tester,
  ) async {
    await ouvrir(tester);
    expect(find.byKey(const ValueKey('champ-theme')), findsOneWidget);
    // Essai du 13/12 : « Grammaire » passait à la ligne ; chaque libellé tient sur une ligne.
    for (final libelle in ['Mot', 'Grammaire', 'Thème']) {
      final rendu = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.byKey(const ValueKey('choix-ajout')), matching: find.text(libelle)),
      );
      expect(rendu.size.height, lessThan(rendu.getMinIntrinsicHeight(1000) * 1.5), reason: libelle);
    }
    expect(find.byKey(const ValueKey('champ-sens')), findsNothing);
    Text nombre() => tester.widget<Text>(find.byKey(const ValueKey('nombre-mots')));
    expect(nombre().data, '20');
    await tester.tap(find.byTooltip('Plus de mots'));
    await tester.pump();
    expect(nombre().data, '30');
    expect(
      tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.add)).onPressed,
      isNull,
      reason: 'au plus 30',
    );
    await tester.tap(find.byTooltip('Moins de mots'));
    await tester.pump();
    await tester.tap(find.byTooltip('Moins de mots'));
    await tester.pump();
    expect(nombre().data, '10');
    expect(tester.widget<ButtonStyleButton>(bouton('Proposer')).onPressed, isNull, reason: 'sans thème');
  });

  testWidgets(
    'US-75 CA-3 : la liste à relire, interrupteurs ouverts, mots déjà là retirés et comptés ; un sens se corrige',
    (tester) async {
      await mots.ajouter(semaine1.id, 'a pan');
      await ouvrir(tester);
      await proposer(tester, reponse([('a ladle', 'une louche'), ('to simmer', 'mijoter'), ('a pan', 'une poêle')]));
      expect(find.text('2 mots proposés · B1'), findsOneWidget);
      expect(find.text('1 mot déjà dans le cours est retiré : a pan.'), findsOneWidget);
      expect(tester.widgetList<Switch>(find.byType(Switch)).every((s) => s.value), isTrue);
      expect(find.text('Ajouter 2'), findsOneWidget);
      await tester.tap(find.byType(Switch).first);
      await tester.pump();
      expect(find.text('Ajouter 1'), findsOneWidget);
      expect(find.text('1 retenu'), findsOneWidget);
      await tester.tap(find.text('mijoter'));
      await tester.pump();
      await tester.pump();
      final champ = tester.widget<TextField>(find.byKey(const ValueKey('champ-sens-propose')));
      expect(champ.focusNode!.hasFocus, isTrue, reason: 'le curseur va dans le champ du sens');
      await tester.enterText(find.byKey(const ValueKey('champ-sens-propose')), 'mijoter, frémir');
      await tester.tap(find.byTooltip('Garder'));
      await tester.pump();
      expect(find.text('mijoter, frémir'), findsOneWidget);
    },
  );

  testWidgets('US-75 CA-4 : « Ajouter » met les mots retenus en attente, sans carte', (tester) async {
    await ouvrir(tester);
    await proposer(tester, reponse([('a ladle', 'une louche'), ('to simmer', 'mijoter'), ('to knead', 'pétrir')]));
    await tester.tap(find.byType(Switch).last);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('ajouter-liste')));
    await attendreBase(tester);
    expect(find.text('2 mots ajoutés'), findsOneWidget);
    final liste = await mots.lister(semaine1.id);
    expect([for (final m in liste) m.mot], unorderedEquals(['a ladle', 'to simmer']));
    expect(liste.every((m) => m.enAttente), isTrue);
    expect(find.byType(Switch), findsNothing, reason: 'la liste à relire est fermée');
    expect(service.appels, hasLength(1), reason: 'aucune génération lancée');
  });

  testWidgets('US-75 CA-5 : un thème vague est dit sous le champ, sans liste', (tester) async {
    await ouvrir(tester);
    await proposer(
      tester,
      reponse([], precision: 'Précisez un domaine, par exemple « la cuisine ».'),
      theme: 'des mots',
    );
    expect(find.text('Précisez un domaine, par exemple « la cuisine ».'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets('US-75 CA-2 : « Arrêter » coupe l’appel, sans liste', (tester) async {
    await ouvrir(tester);
    await tester.enterText(find.byKey(const ValueKey('champ-theme')), 'la cuisine');
    await tester.pump();
    await tester.tap(bouton('Proposer'));
    await tester.pump();
    await tester.tap(bouton('Arrêter'));
    await attendreBase(tester);
    expect(find.text('Strata cherche 20 mots…'), findsNothing);
    expect(find.byType(Switch), findsNothing);
    expect(service.enAttente, isFalse);
  });

  test('US-75 CA-4 : le bandeau dit le partage entre modules', () {
    expect(annonceListe({'Semaine 3': 9, 'Semaine 4': 7}), '16 mots ajoutés : 9 à Semaine 3, 7 à Semaine 4.');
    expect(annonceListe({'Semaine 3': 1}), '1 mot ajouté');
    expect(annonceListe({}), 'Aucun mot ajouté : ils sont déjà dans le cours.');
  });
}
