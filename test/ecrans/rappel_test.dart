// US-35 : le rappel du matin dans Paramètres (maquette « Rappel du matin », version 2, variante B) et l'image de la
// carte du jour. Les notifications d'Android et son horloge sont remplacées par des doublures.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/donnees/rappel.dart';
import 'package:strata/ecrans/image_rappel.dart';
import 'package:strata/ecrans/parametres.dart';
import 'package:strata/theme/theme_strata.dart';

import '../aides/cle.dart';
import '../aides/cours_revisable.dart';
import '../aides/ecrans.dart';
import '../aides/notifieur.dart';

final maintenant = DateTime(2026, 12, 2, 20);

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

  Future<void> ouvrir(WidgetTester tester, {bool deplie = true}) async {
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
    if (deplie) await deplier(tester, 'Apprentissage');
  }

  Finder cadre() => find.byKey(const ValueKey('cadre-apprentissage'));
  Finder interrupteur() => find.byKey(const ValueKey('interrupteur-rappel'));

  Future<void> toucher(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await attendreBase(tester);
  }

  testWidgets('US-35 CA-1 : « Rappel du matin » dans « Apprentissage », interrupteur désactivé au départ, sans heure', (
    tester,
  ) async {
    await ouvrir(tester);
    expect(find.text('Rappel du matin'), findsWidgets);
    final titres = [
      for (final t in ['Intelligence artificielle', 'Apprentissage', 'Rappel du matin', 'Mes données'])
        if (find.text(t).evaluate().isNotEmpty) tester.getTopLeft(find.text(t).first).dy,
    ];
    expect(titres, orderedEquals([...titres]..sort()), reason: 'sans clé : après la clé à ajouter, avant les données');
    expect(tester.widget<Switch>(interrupteur()).value, isFalse);
    expect(find.descendant(of: cadre(), matching: find.textContaining('8 h 00')), findsNothing);
  });

  testWidgets('US-35 CA-3 : l’activer demande l’autorisation, puis programme le rappel à 8 h 00', (tester) async {
    await ouvrir(tester);
    await toucher(tester, interrupteur());
    expect(notifieur.demandes, 1);
    expect(tester.widget<Switch>(interrupteur()).value, isTrue);
    expect(find.descendant(of: cadre(), matching: find.textContaining('8 h 00')), findsOneWidget);
    expect(find.text('Rappel chaque matin à 8 h 00.'), findsOneWidget);
    expect(notifieur.programmes!.first.quand, DateTime(2026, 12, 3, 8));
    expect(await DepotRappel(base).heure(), (heure: 8, minute: 0));
  });

  testWidgets(
    'US-35 CA-3 : l’autorisation refusée, l’interrupteur reste désactivé, la ligne le dit, avec « Autoriser »',
    (tester) async {
      notifieur.accorder = false;
      await ouvrir(tester);
      await toucher(tester, interrupteur());
      expect(tester.widget<Switch>(interrupteur()).value, isFalse);
      expect(find.text('Notifications refusées par le téléphone.'), findsOneWidget);
      await toucher(tester, find.descendant(of: cadre(), matching: bouton('Autoriser')));
      expect(notifieur.reglagesOuverts, 1);
      expect(await DepotRappel(base).heure(), isNull);
    },
  );

  testWidgets('US-35 CA-3 : l’autorisation retirée dans Android, le rappel se désactive à l’ouverture', (tester) async {
    await DepotRappel(base).regler((heure: 8, minute: 0));
    notifieur.autorisation = false;
    await ouvrir(tester);
    expect(tester.widget<Switch>(interrupteur()).value, isFalse);
    expect(find.text('Notifications refusées par le téléphone.'), findsOneWidget);
    expect(await DepotRappel(base).heure(), isNull);
  });

  testWidgets('US-35 CA-2 : l’heure se change par l’horloge d’Android ; « Annuler » ne change rien', (tester) async {
    notifieur.autorisation = true;
    await DepotRappel(base).regler((heure: 8, minute: 0));
    await ouvrir(tester);
    heureChoisie = null;
    await toucher(tester, find.byKey(const ValueKey('heure-rappel')));
    expect(await DepotRappel(base).heure(), (heure: 8, minute: 0));
    heureChoisie = (heure: 7, minute: 30);
    await toucher(tester, find.byKey(const ValueKey('heure-rappel')));
    expect(await DepotRappel(base).heure(), (heure: 7, minute: 30));
    expect(find.text('Rappel chaque matin à 7 h 30.'), findsOneWidget);
    expect(notifieur.programmes!.first.quand, DateTime(2026, 12, 3, 7, 30));
  });

  testWidgets('US-35 CA-1 : le désactiver retire les rappels programmés', (tester) async {
    notifieur.autorisation = true;
    await DepotRappel(base).regler((heure: 8, minute: 0));
    await ouvrir(tester);
    await toucher(tester, interrupteur());
    expect(tester.widget<Switch>(interrupteur()).value, isFalse);
    expect(find.text('Rappel désactivé.'), findsOneWidget);
    expect(notifieur.programmes, isEmpty);
    expect(await DepotRappel(base).heure(), isNull);
  });

  testWidgets('US-35 CA-5 : l’image de la carte du jour est un PNG au format de la grande image d’Android', (
    tester,
  ) async {
    final r = RappelPrevu(
      quand: DateTime(2026, 12, 3, 8),
      parCours: const [('Machine learning', 9), ('Python', 3)],
      aRevoir: 7,
      nouvelles: 5,
      minutes: 6,
    );
    final png = (await tester.runAsync(() => dessinerCarteDuJour(r)))!;
    expect(png.sublist(1, 4), 'PNG'.codeUnits);
    final largeur = png.buffer.asByteData().getUint32(16);
    final hauteur = png.buffer.asByteData().getUint32(20);
    expect(largeur / hauteur, moreOrLessEquals(2, epsilon: .05), reason: 'Android recadre la grande image en 2:1');
  });

  testWidgets('US-35 CA-1 : une erreur d’Android à la programmation n’empêche pas l’écran de montrer le réglage', (
    tester,
  ) async {
    notifieur.erreur = Exception('icône introuvable');
    await ouvrir(tester);
    await toucher(tester, interrupteur());
    expect(tester.widget<Switch>(interrupteur()).value, isTrue, reason: 'le réglage est montré d’abord');
    expect(find.descendant(of: cadre(), matching: find.textContaining('8 h 00')), findsOneWidget);
    expect(find.textContaining('Le rappel n’a pas pu être programmé'), findsOneWidget);
    expect(find.byKey(const ValueKey('notification-erreur')), findsOneWidget);
  });

  Finder heurePile() => find.byKey(const ValueKey('rappel-heure-pile'));

  testWidgets('US-35 CA-8 : un rappel actif sans l’heure pile le dit ; « Autoriser » la demande, puis reprogramme', (
    tester,
  ) async {
    await ouvrir(tester);
    expect(heurePile(), findsNothing, reason: 'aucun rappel actif');
    await toucher(tester, interrupteur());
    expect(heurePile(), findsOneWidget);
    expect(find.text('Le téléphone peut retarder les rappels jusqu’à une heure.'), findsOneWidget);
    notifieur.programmes = null;
    await toucher(tester, find.descendant(of: heurePile(), matching: find.text('Heure pile')));
    expect(notifieur.demandesHeurePile, 1);
    expect(heurePile(), findsNothing);
    expect(notifieur.programmes, isNotNull, reason: 'reprogrammés à l’heure pile');
    expect(find.text('Rappels à l’heure pile.'), findsOneWidget);
  });

  testWidgets('US-35 CA-8 : l’heure pile refusée, la ligne reste', (tester) async {
    notifieur.accorderHeurePile = false;
    await ouvrir(tester);
    await toucher(tester, interrupteur());
    await toucher(tester, find.descendant(of: heurePile(), matching: find.text('Heure pile')));
    expect(heurePile(), findsOneWidget);
  });

  testWidgets('US-35 CA-8 : l’heure pile déjà autorisée, la ligne n’apparaît pas', (tester) async {
    notifieur.heurePileAutorisee = true;
    await ouvrir(tester);
    await toucher(tester, interrupteur());
    expect(heurePile(), findsNothing);
  });

  testWidgets(
    'US-63 CA-4 : « Apprentissage », replié à l’arrivée, s’ouvre de lui-même si l’heure pile est à autoriser',
    (tester) async {
      await ouvrir(tester, deplie: false);
      expect(cadre(), findsNothing);
      notifieur.autorisation = true;
      await DepotRappel(base).regler((heure: 8, minute: 0));
      await tester.pumpWidget(const SizedBox());
      await ouvrir(tester, deplie: false);
      expect(heurePile(), findsOneWidget);
    },
  );
}
