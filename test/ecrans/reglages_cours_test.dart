// US-61 : régler le déblocage et la taille des modules d'un cours, côté écrans (section « Progression », ligne
// « Cartes par module » de la section « Génération » de la fiche du cours). Règle des champs ; pas de maquette.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/donnees/echelle_mot.dart' show RythmeMots;

import '../aides/cle.dart';
import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotCours depot;
  late Cours anglais;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotCours(base);
    anglais = await depot.creer(nom: 'Anglais');
  });
  tearDown(() => base.close());

  late CoffreMemoire coffre;
  setUp(() => coffre = CoffreMemoire());

  Future<void> ouvrirFiche(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(StrataApp(base: base, coffre: coffre));
    await attendreBase(tester);
    await ongletCours(tester);
    await tester.tap(find.byTooltip('Plus d’actions pour Anglais'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Modifier'));
    await attendreBase(tester);
  }

  Finder ligne(String libelle) => find.byKey(ValueKey('reglage-$libelle'));
  Finder dansLigne(String libelle, String texte) => find.descendant(of: ligne(libelle), matching: find.text(texte));

  /// Montre une ligne de réglage, repliée ou non (US-63).
  Future<void> montrer(WidgetTester tester, String libelle) async {
    if (ligne(libelle).evaluate().isEmpty) await deplier(tester, 'Création des cartes');
    await tester.ensureVisible(ligne(libelle));
    await tester.pump();
  }

  Future<void> ouvrirVoletDe(WidgetTester tester, String libelle) async {
    await montrer(tester, libelle);
    await tester.tap(ligne(libelle));
    await tester.pumpAndSettle();
  }

  Finder dansVolet(String texte) => find.descendant(of: find.byType(BottomSheet), matching: find.text(texte));

  Finder nombre(String libelle) => find.byKey(ValueKey('nombre-$libelle'));

  testWidgets('US-59 CA-2 : « Rythme des mots » d’un cours de langue, celui des paramètres ou le sien', (tester) async {
    await depot.reglerLangueApprise(anglais.id, 'en');
    await DepotParametres(base).reglerRythmeMots(RythmeMots.rapide);
    await ouvrirFiche(tester);
    expect(dansLigne('Rythme des mots', 'Comme dans Paramètres'), findsOneWidget);
    await ouvrirVoletDe(tester, 'Rythme des mots');
    expect(dansVolet('Rapide en ce moment.'), findsOneWidget);
    await tester.tap(dansVolet('Approfondi'));
    await attendreBase(tester);
    expect(dansLigne('Rythme des mots', 'Approfondi'), findsOneWidget);
    expect(find.text('Rythme des mots : Approfondi.'), findsOneWidget);
    expect((await depot.lire(anglais.id)).rythmeMots, RythmeMots.approfondi);
    await tester.tap(find.text('Annuler'));
    await attendreBase(tester);
    expect((await depot.lire(anglais.id)).rythmeMots, isNull);
  });

  testWidgets('US-58 CA-4 : mots nouveaux par jour, et la charge prévue qui suit', (tester) async {
    await depot.reglerLangueApprise(anglais.id, 'en');
    await ouvrirFiche(tester);
    final mots = nombre('Nouveaux mots à réviser par jour');
    expect(find.descendant(of: mots, matching: find.text('10')), findsOneWidget);
    expect(find.text('Charge prévue : environ 15 min de révision par jour d’ici 2 mois.'), findsOneWidget);
    const alerte = 'Plus de 100 cartes par jour : prévoyez une séance de plus.';
    expect(find.text(alerte), findsNothing);
    await tester.tap(find.descendant(of: mots, matching: find.byTooltip('Un de plus')));
    await attendreBase(tester);
    expect((await depot.lire(anglais.id)).motsParJour, 11);
    expect(find.text(alerte), findsOneWidget);
  });

  testWidgets('US-58 CA-1 : « − » grisé à 1, « + » grisé à 30', (tester) async {
    await depot.reglerLangueApprise(anglais.id, 'en');
    for (final (n, sens) in [(1, 'moins'), (30, 'plus')]) {
      await depot.enregistrerReglages(anglais.id, (await depot.lire(anglais.id)).copie(motsChoisis: n));
      await tester.pumpWidget(const SizedBox());
      await ouvrirFiche(tester);
      final b = find.ancestor(
        of: find.byIcon(sens == 'moins' ? Icons.remove : Icons.add),
        matching: find.byType(IconButton),
      );
      final dans = find.descendant(of: nombre('Nouveaux mots à réviser par jour'), matching: b);
      expect(tester.widget<IconButton>(dans).onPressed, isNull);
    }
  });

  testWidgets('US-58 CA-6 : un cours de ressources n’a pas de « Nouveaux mots à réviser par jour »', (tester) async {
    await ouvrirFiche(tester);
    expect(nombre('Nouveaux mots à réviser par jour'), findsNothing);
    expect(find.byKey(const ValueKey('charge-prevue')), findsNothing);
  });

  testWidgets('US-58 CA-7 : le réglage se lit avec sa valeur, puis la charge prévue', (tester) async {
    final semantique = tester.ensureSemantics();
    await depot.reglerLangueApprise(anglais.id, 'en');
    await ouvrirFiche(tester);
    final lus = [for (final n in find.semantics.byPredicate((n) => n.label.isNotEmpty).evaluate()) n.label];
    final i = lus.indexOf('Nouveaux mots à réviser par jour, 10, Parmi ceux que vous avez ajoutés.');
    final j = lus.indexWhere((l) => l.startsWith('Charge prévue'));
    expect(i, greaterThanOrEqualTo(0));
    expect(j, greaterThan(i));
    semantique.dispose();
  });

  testWidgets('US-59 CA-5 : un cours de ressources n’a pas de « Rythme des mots »', (tester) async {
    await ouvrirFiche(tester);
    expect(ligne('Rythme des mots'), findsNothing);
  });

  testWidgets(
    'US-61 CA-1 : section « Apprentissage », « Passer au module suivant » à 50 %, choix enregistré aussitôt',
    (tester) async {
      await ouvrirFiche(tester);
      expect(find.byKey(const ValueKey('bloc-Apprentissage')), findsOneWidget);
      expect(dansLigne('Passer au module suivant', 'À 50 %'), findsOneWidget);
      await ouvrirVoletDe(tester, 'Passer au module suivant');
      for (final t in ['Dès les cartes acceptées', 'À 30 % retenu', 'À 50 % retenu', 'À 70 % retenu']) {
        expect(dansVolet(t), findsOneWidget);
      }
      expect(dansVolet('Pour avancer vite.'), findsOneWidget);
      await tester.tap(dansVolet('À 30 % retenu'));
      await attendreBase(tester);
      expect(dansLigne('Passer au module suivant', 'À 30 %'), findsOneWidget);
      expect((await depot.lire(anglais.id)).seuilChoisi, 30);
      expect(find.text('Module suivant : à 30 % retenu.'), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await attendreBase(tester);
      expect((await depot.lire(anglais.id)).seuilChoisi, isNull);
      expect(dansLigne('Passer au module suivant', 'À 50 %'), findsOneWidget);
    },
  );

  testWidgets('US-61 CA-2 : un cours de langue débloque dès ses cartes acceptées et prend 100 cartes par module', (
    tester,
  ) async {
    await depot.reglerLangueApprise(anglais.id, 'en');
    await ouvrirFiche(tester);
    expect(dansLigne('Passer au module suivant', 'Dès les cartes acceptées'), findsOneWidget);
    await deplier(tester, 'Création des cartes');
    expect(find.descendant(of: nombre('Cartes au plus par module'), matching: find.text('100')), findsOneWidget);
    expect(find.byTooltip('5 de plus'), findsOneWidget);
    final plus = find.descendant(
      of: nombre('Cartes au plus par module'),
      matching: find.widgetWithIcon(IconButton, Icons.add),
    );
    expect(tester.widget<IconButton>(plus).onPressed, isNull, reason: 'borne');
  });

  testWidgets(
    'US-61 CA-5 : « Cartes au plus par module » part de Paramètres, « − » et « + » enregistrent à chaque appui',
    (tester) async {
      await DepotParametres(base).reglerPlafond(30);
      await ouvrirFiche(tester);
      await deplier(tester, 'Création des cartes');
      final ligneNombre = nombre('Cartes au plus par module');
      await tester.ensureVisible(ligneNombre);
      expect(find.descendant(of: ligneNombre, matching: find.text('30')), findsOneWidget);
      await tester.tap(find.byTooltip('5 de plus'));
      await attendreBase(tester);
      await tester.tap(find.byTooltip('5 de plus'));
      await attendreBase(tester);
      expect(find.descendant(of: ligneNombre, matching: find.text('40')), findsOneWidget);
      expect((await depot.lire(anglais.id)).plafondChoisi, 40);
      expect(find.byType(SnackBar), findsNothing, reason: 'un nombre ne fait pas de notification');
      await tester.tap(find.byTooltip('5 de moins'));
      await attendreBase(tester);
      expect((await depot.lire(anglais.id)).plafondChoisi, 35);
    },
  );

  testWidgets('US-61 CA-7 : le lecteur d’écran lit les lignes avec leur valeur, et les boutons du nombre', (
    tester,
  ) async {
    final semantique = tester.ensureSemantics();
    await ouvrirFiche(tester);
    expect(find.bySemanticsLabel('Passer au module suivant, À 50 %'), findsOneWidget);
    await deplier(tester, 'Création des cartes');
    expect(find.bySemanticsLabel(RegExp(r'^Cartes au plus par module, \d+$')), findsOneWidget);
    expect(find.byTooltip('5 de moins'), findsOneWidget);
    semantique.dispose();
  });

  // --------------------------------------------------------------------------------------------------- US-57

  testWidgets('US-57 CA-1 : « Types de cartes » d’un cours de langue, volet à cases enregistrées aussitôt', (
    tester,
  ) async {
    await depot.reglerLangueApprise(anglais.id, 'en');
    await ouvrirFiche(tester);
    await deplier(tester, 'Création des cartes');
    expect(dansLigne('Types de cartes', '7 sur 8'), findsOneWidget);
    await ouvrirVoletDe(tester, 'Types de cartes');
    expect(dansVolet('Types de cartes'), findsOneWidget);
    for (final t in [
      'Comprendre',
      'Choisir',
      'Retrouver',
      'Formes du verbe',
      'Phrase à trous',
      'Phrase à reconstruire',
      'Dictée',
    ]) {
      expect(dansVolet(t), findsOneWidget, reason: t);
    }
    // CA-2 : dans l'ordre de l'échelle.
    final y = [
      for (final t in [
        'Comprendre',
        'Choisir',
        'Retrouver',
        'Formes du verbe',
        'Phrase à trous',
        'Phrase à reconstruire',
        'Dictée',
      ])
        tester.getTopLeft(dansVolet(t)).dy,
    ];
    expect(y, [...y]..sort());
    expect(
      dansVolet('Un mot aura 3 cartes, 4 pour un verbe irrégulier. Et 3 exercices, sans vérification.'),
      findsOneWidget,
    );
    await tester.tap(dansVolet('Retrouver'));
    await attendreBase(tester);
    expect((await depot.lire(anglais.id)).typesCarte, [
      'reconnaissance',
      'sens',
      'formes',
      'phrase_a_trous',
      'phrase_a_reconstruire',
      'dictee',
    ], reason: 'aussitôt');
    expect(
      dansVolet('Un mot aura 2 cartes, 3 pour un verbe irrégulier. Et 3 exercices, sans vérification.'),
      findsOneWidget,
      reason: 'CA-4',
    );
    expect(find.text('Types de cartes : 6 sur 8, pour les prochaines cartes.'), findsNothing, reason: 'à la fermeture');
    await tester.tapAt(const Offset(20, 40));
    await attendreBase(tester);
    expect(dansLigne('Types de cartes', '6 sur 8'), findsOneWidget);
    expect(find.text('Types de cartes : 6 sur 8, pour les prochaines cartes.'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await attendreBase(tester);
    expect((await depot.lire(anglais.id)).typesCarte, [
      'reconnaissance',
      'sens',
      'definition',
      'formes',
      'phrase_a_trous',
      'phrase_a_reconstruire',
      'dictee',
    ]);
    expect(dansLigne('Types de cartes', '7 sur 8'), findsOneWidget);
  });

  testWidgets('US-57 CA-2 : tout type se décoche, sauf le dernier qui vaut pour tout mot', (tester) async {
    await depot.reglerLangueApprise(anglais.id, 'en');
    await ouvrirFiche(tester);
    await ouvrirVoletDe(tester, 'Types de cartes');
    final cases = find.descendant(of: find.byType(BottomSheet), matching: find.byType(Checkbox));
    expect(tester.widgetList<Checkbox>(cases).every((c) => c.onChanged != null), isTrue, reason: 'aucune imposée');
    await tester.tap(dansVolet('Comprendre'));
    await attendreBase(tester);
    await tester.tap(dansVolet('Retrouver'));
    await attendreBase(tester);
    expect((await depot.lire(anglais.id)).typesCarte, [
      'sens',
      'formes',
      'phrase_a_trous',
      'phrase_a_reconstruire',
      'dictee',
    ]);
    expect(
      dansVolet(
        'Un mot aura 1 carte, 2 pour un verbe irrégulier. Il en faut au moins une. Et 3 exercices, sans vérification.',
      ),
      findsOneWidget,
    );
    expect(tester.widget<Checkbox>(cases.at(1)).onChanged, isNull, reason: '« Choisir », seul restant');
    await tester.tap(dansVolet('Choisir'));
    await attendreBase(tester);
    expect((await depot.lire(anglais.id)).typesCarte, [
      'sens',
      'formes',
      'phrase_a_trous',
      'phrase_a_reconstruire',
      'dictee',
    ]);
    await tester.tap(dansVolet('Comprendre'));
    await attendreBase(tester);
    expect(tester.widget<Checkbox>(cases.at(1)).onChanged, isNotNull);
  });

  testWidgets('US-64 CA-1 : « Alterner les types » se règle sous les cases, aussitôt, avec « Annuler »', (
    tester,
  ) async {
    await depot.reglerLangueApprise(anglais.id, 'en');
    await ouvrirFiche(tester);
    await ouvrirVoletDe(tester, 'Types de cartes');
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isFalse);
    await tester.ensureVisible(find.byType(SwitchListTile));
    await tester.tap(find.byType(SwitchListTile));
    await attendreBase(tester);
    expect((await depot.lire(anglais.id)).alternerTypes, isTrue);
    expect(
      dansVolet('Un mot aura 2 cartes, 3 pour un verbe irrégulier. Et un exercice, sans vérification.'),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(20, 20));
    await attendreBase(tester);
    expect(dansLigne('Types de cartes', '7 sur 8, alternés'), findsOneWidget);
    expect(find.text('Types de cartes : 7 sur 8, alternés, pour les prochaines cartes.'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await attendreBase(tester);
    expect((await depot.lire(anglais.id)).alternerTypes, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('US-57 CA-5 : chaque case se lit avec son nom et son état', (tester) async {
    final semantique = tester.ensureSemantics();
    await depot.reglerLangueApprise(anglais.id, 'en');
    await ouvrirFiche(tester);
    await ouvrirVoletDe(tester, 'Types de cartes');
    expect(
      tester.getSemantics(find.byKey(const ValueKey('case-sens'))),
      isSemantics(
        label: 'Choisir\nVous lisez le sens, vous choisissez le mot parmi quatre.',
        hasCheckedState: true,
        isChecked: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    semantique.dispose();
  });

  testWidgets('US-57 CA-1 : un cours de ressources n’a pas la ligne « Types de cartes »', (tester) async {
    await ouvrirFiche(tester);
    expect(ligne('Types de cartes'), findsNothing);
  });
}
