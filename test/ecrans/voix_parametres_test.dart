// US-69 : la voix des cours de langue et sa vitesse, dans Paramètres. La voix d'Android est simulée.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/voix.dart';
import 'package:strata/ecrans/parametres.dart';
import 'package:strata/ecrans/seance.dart';
import 'package:strata/theme/theme_strata.dart';

import '../../tool/jeu_langue.dart';
import '../aides/cle.dart';
import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  const canal = MethodChannel('strata/voix');
  const troisVoix = [
    {'id': 'google|en-us-a', 'pays': 'US'},
    {'id': 'samsung|en-gb', 'pays': 'GB'},
    {'id': 'google|en-gb-b', 'pays': 'GB'},
  ];
  late Database base;
  late DepotCours depot;
  late DepotParametres parametres;
  late List<MethodCall> appels;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotCours(base);
    parametres = DepotParametres(base);
    await depot.reglerLangueApprise((await depot.creer(nom: 'Anglais')).id, 'en');
    appels = [];
  });
  tearDown(() => base.close());

  void telephone(WidgetTester tester, List<Map<String, String>> voix) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (appel) async {
      appels.add(appel);
      return appel.method == 'lister' ? voix : true;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, null));
  }

  Map<Object?, Object?> dernierLu() => appels.lastWhere((a) => a.method == 'lire').arguments as Map<Object?, Object?>;

  Finder ligne(String libelle) => find.byKey(ValueKey('reglage-$libelle'));
  Finder dans(Finder f, String texte) => find.descendant(of: f, matching: find.text(texte));
  Finder volet() => find.byType(BottomSheet);

  Future<void> ouvrirParametres(WidgetTester tester) async {
    tester.view.physicalSize = const Size(822, 3200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranParametres(
          depotCle: DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice()),
          depotParametres: parametres,
        ),
      ),
    );
    await attendreBase(tester);
    await deplier(tester, 'Apprentissage');
  }

  Future<void> ouvrir(WidgetTester tester, String libelle) async {
    await tester.tap(ligne(libelle));
    await tester.pumpAndSettle();
  }

  testWidgets('US-69 CA-1 : la voix et la vitesse se choisissent dans Paramètres, et « Annuler » les remet', (
    tester,
  ) async {
    telephone(tester, troisVoix);
    await ouvrirParametres(tester);
    final cadre = find.byKey(const ValueKey('cadre-apprentissage'));
    expect(find.descendant(of: cadre, matching: ligne('Voix')), findsOneWidget);
    expect(dans(ligne('Voix'), 'Celle du téléphone'), findsOneWidget);
    expect(dans(ligne('Vitesse de la voix'), 'Normale'), findsOneWidget);
    await ouvrir(tester, 'Voix');
    await tester.tap(dans(volet(), 'Américaine'));
    await attendreBase(tester);
    expect((await parametres.voix()).parLangue, {'en': 'google|en-us-a'});
    expect(find.text('Voix : américaine.'), findsOneWidget);
    await ouvrir(tester, 'Vitesse de la voix');
    await tester.tap(dans(volet(), 'Lente'));
    await attendreBase(tester);
    expect((await parametres.voix()).lente, isTrue);
    expect(dans(ligne('Vitesse de la voix'), 'Lente'), findsOneWidget);
    await tester.tap(find.text('Annuler').last);
    await attendreBase(tester);
    expect((await parametres.voix()).lente, isFalse);
    expect((await parametres.voix()).parLangue, {'en': 'google|en-us-a'}, reason: 'la voix reste');
    await ouvrir(tester, 'Voix');
    await tester.tap(dans(volet(), 'Celle du téléphone'));
    await attendreBase(tester);
    expect((await parametres.voix()).parLangue, isEmpty);
  });

  testWidgets('US-69 CA-1 : une voix par langue apprise, et rien sans cours de langue', (tester) async {
    telephone(tester, troisVoix);
    await tester.runAsync(() async => depot.reglerLangueApprise((await depot.creer(nom: 'Italien')).id, 'it'));
    await ouvrirParametres(tester);
    expect(ligne('Voix : anglais'), findsOneWidget);
    expect(ligne('Voix : italien'), findsOneWidget);
    expect(ligne('Vitesse de la voix'), findsOneWidget);
    await tester.runAsync(() => base.update('cours', {'langue_apprise': null}));
    await tester.pumpWidget(const SizedBox());
    await ouvrirParametres(tester);
    expect(ligne('Vitesse de la voix'), findsNothing);
  });

  testWidgets('US-69 CA-1 : la dictée d’une séance se lit avec la voix et la vitesse réglées', (tester) async {
    telephone(tester, troisVoix);
    final matin = DateTime(2026, 12, 14, 8);
    await tester.runAsync(() => ajouterLangue(base, maintenant: matin, enTete: ['dictee']));
    final cours = (await depot.lister()).firstWhere((c) => c.nom == nomSeanceEssai);
    await parametres.reglerVoix(const ReglageVoix(parLangue: {'en': 'samsung|en-gb'}, lente: true));
    final seances = DepotSeances(base, horloge: () => matin);
    await seances.commencer(cours.id, await seances.serieDuJour(cours.id));
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranSeance(cours: cours, depot: seances, seance: (await seances.seanceDuJour(cours.id))!),
      ),
    );
    await attendreBase(tester);
    expect(
      dernierLu(),
      {'texte': 'The street is too narrow for a bus.', 'langue': 'en', 'voix': 'samsung|en-gb', 'lente': true},
      skip: false,
      reason: 'la dictée lue à son arrivée',
    );
  });

  testWidgets('US-69 CA-2 : toutes les voix, rangées par accent, chacune à écouter ; rien s’il n’y en a qu’une', (
    tester,
  ) async {
    telephone(tester, troisVoix);
    await ouvrirParametres(tester);
    await ouvrir(tester, 'Voix');
    final y = [
      for (final t in ['Celle du téléphone', 'Britannique 1', 'Britannique 2', 'Américaine'])
        tester.getTopLeft(dans(volet(), t)).dy,
    ];
    expect(y, [...y]..sort());
    await tester.tap(find.byTooltip('Écouter la voix Britannique 2'));
    await tester.pump();
    expect(dernierLu(), {'texte': phraseDEssai('en'), 'langue': 'en', 'voix': 'samsung|en-gb'});
    expect(volet(), findsOneWidget, reason: 'écouter ne choisit pas');
    await tester.tap(find.byTooltip('Fermer'));
    await tester.pumpAndSettle();
    expect(appels.last.method, 'arreter');

    telephone(tester, [troisVoix.first]);
    await tester.pumpWidget(const SizedBox());
    await ouvrirParametres(tester);
    expect(ligne('Voix'), findsNothing);
    expect(ligne('Vitesse de la voix'), findsOneWidget);
  });

  testWidgets('US-69 CA-3 : chaque vitesse s’écoute, avec la voix choisie', (tester) async {
    telephone(tester, troisVoix);
    await parametres.reglerVoix(const ReglageVoix(parLangue: {'en': 'google|en-us-a'}));
    await ouvrirParametres(tester);
    await ouvrir(tester, 'Vitesse de la voix');
    await tester.tap(find.byTooltip('Écouter la vitesse lente'));
    await tester.pump();
    expect(dernierLu(), {'texte': phraseDEssai('en'), 'langue': 'en', 'voix': 'google|en-us-a', 'lente': true});
    await tester.tap(find.byTooltip('Écouter la vitesse normale'));
    await tester.pump();
    expect(dernierLu().containsKey('lente'), isFalse);
  });

  testWidgets('US-69 CA-4 : une voix retirée du téléphone laisse la place à celle du téléphone', (tester) async {
    telephone(tester, troisVoix);
    await parametres.reglerVoix(const ReglageVoix(parLangue: {'en': 'google|partie'}));
    await ouvrirParametres(tester);
    expect(dans(ligne('Voix'), 'Celle du téléphone'), findsOneWidget);
  });

  testWidgets('US-69 CA-5 : le lecteur d’écran dit ce que chaque haut-parleur fait écouter', (tester) async {
    final semantique = tester.ensureSemantics();
    telephone(tester, troisVoix);
    await ouvrirParametres(tester);
    await ouvrir(tester, 'Voix');
    expect(find.byTooltip('Écouter la voix Américaine'), findsOneWidget);
    expect(
      tester.getSemantics(find.byTooltip('Écouter la voix Américaine')),
      isSemantics(isButton: true, tooltip: 'Écouter la voix Américaine'),
    );
    expect(find.byTooltip('Écouter la voix du téléphone'), findsOneWidget);
    semantique.dispose();
  });
}
