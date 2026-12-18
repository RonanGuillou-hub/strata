// US-95 : le rappel du soir dans Paramètres, sous le rappel du matin. Les
// notifications d'Android et son horloge sont remplacées par des doublures.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/donnees/rappel.dart';
import 'package:strata/ecrans/parametres.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';
import '../aides/notifieur.dart';

final maintenant = DateTime(2026, 12, 2, 21);

void main() {
  sqfliteFfiInit();
  late Database base;
  late NotifieurFactice notifieur;
  ({int heure, int minute})? heureChoisie;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    final cours = (await DepotCours(base).creer(nom: 'Machine learning')).id;
    await creerModuleValide(base, cours, 'Régression');
    notifieur = NotifieurFactice();
    heureChoisie = null;
  });
  tearDown(() => base.close());

  Future<void> ouvrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: EcranParametres(
          depotCle: DepotCle(coffre: CoffreMemoire(), base: base, verificateur: VerificateurFactice()),
          depotParametres: DepotParametres(base),
          rappels: Rappels(
            DepotRappel(base, horloge: () => maintenant),
            notifieur,
            dessiner: (r) async => Uint8List(0),
          ),
          choisirHeure: (contexte, initiale) async => heureChoisie,
          horloge: () => maintenant,
        ),
      ),
    );
    await attendreBase(tester);
    await deplier(tester, 'Apprentissage');
  }

  Finder interrupteur() => find.byKey(const ValueKey('interrupteur-rappel-soir'));
  Finder cadre() => find.byKey(const ValueKey('cadre-apprentissage'));

  Future<void> toucher(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await attendreBase(tester);
  }

  testWidgets('US-95 CA-1 : « Rappel du soir » sous le rappel du matin, activé à 20 h 00 si les notifications sont '
      'autorisées', (tester) async {
    notifieur.autorisation = true;
    await ouvrir(tester);
    final matin = tester.getTopLeft(find.text('Rappel du matin').first).dy;
    final soir = tester.getTopLeft(find.text('Rappel du soir').first).dy;
    expect(soir, greaterThan(matin));
    expect(tester.widget<Switch>(interrupteur()).value, isTrue);
    expect(find.descendant(of: cadre(), matching: find.textContaining('20 h 00')), findsOneWidget);
  });

  testWidgets('US-95 CA-1 : sans autorisation, il est désactivé, sans dire « refusées » ; l’activer la demande', (
    tester,
  ) async {
    await ouvrir(tester);
    expect(tester.widget<Switch>(interrupteur()).value, isFalse);
    expect(find.text('Notifications refusées par le téléphone.'), findsNothing);
    await toucher(tester, interrupteur());
    expect(notifieur.demandes, 1);
    expect(tester.widget<Switch>(interrupteur()).value, isTrue);
    expect(find.text('Rappel chaque soir à 20 h 00.'), findsOneWidget);
    expect(notifieur.programmesSoir!.first.quand, DateTime(2026, 12, 3, 20), reason: 'ce soir 20 h est passé');
    expect(notifieur.programmes, isEmpty, reason: 'le rappel du matin reste désactivé');
  });

  testWidgets('US-95 CA-1 : l’heure se change par l’horloge d’Android ; le désactiver retire les rappels du soir', (
    tester,
  ) async {
    notifieur.autorisation = true;
    await ouvrir(tester);
    heureChoisie = (heure: 21, minute: 30);
    await toucher(tester, find.byKey(const ValueKey('heure-rappel-soir')));
    expect(await DepotRappel(base).heureSoir(), (heure: 21, minute: 30));
    expect(find.text('Rappel chaque soir à 21 h 30.'), findsOneWidget);
    expect(notifieur.programmesSoir!.first.quand, DateTime(2026, 12, 2, 21, 30));
    await toucher(tester, interrupteur());
    expect(tester.widget<Switch>(interrupteur()).value, isFalse);
    expect(notifieur.programmesSoir, isEmpty);
    expect(await DepotRappel(base).heureSoir(), isNull);
  });
}
