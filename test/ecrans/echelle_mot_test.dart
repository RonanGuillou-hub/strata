// US-59 CA-3 : l'échelon d'une carte de mot dans la liste des cartes (écran 9).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/ecrans/cartes_du_module.dart';
import 'package:strata/theme/couleurs_strata.dart';
import 'package:strata/theme/theme_strata.dart';

void main() {
  Future<void> afficher(WidgetTester tester, Echelon? echelon, {bool retenue = false}) => tester.pumpWidget(
    MaterialApp(
      theme: themeStrata(),
      home: Scaffold(
        body: LigneCarte(
          carte: CarteAVerifier(
            id: 1,
            qcm: false,
            question: 'to wear ?',
            reponse: 'porter',
            propositions: const [],
            palier: 'simple',
            palierCorrige: null,
            eclaircissement: '',
            section: null,
            decision: Decision.acceptee,
            echelon: echelon,
            retenue: retenue,
          ),
          ouvrir: () {},
        ),
      ),
    ),
  );

  testWidgets('US-59 CA-3 : la carte d’un mot montre son échelon, et un fond vert quand elle est acquise', (
    tester,
  ) async {
    Color fond() => tester
        .widget<Material>(find.descendant(of: find.byType(LigneCarte), matching: find.byType(Material)).first)
        .color!;
    await afficher(tester, const Echelon(rang: 2, total: 5, active: true));
    expect(find.text('Question ouverte · Simple'), findsOneWidget, reason: 'US-74 CA-5 : plus de « 2 sur 5 »');
    expect(find.byKey(const ValueKey('retenue')), findsNothing);
    expect(fond(), CouleursStrata.blanc);
    expect(find.bySemanticsLabel(RegExp('acceptée : ')), findsOneWidget);
    await afficher(tester, const Echelon(rang: 1, total: 5, acquise: true), retenue: true);
    expect(find.text('Question ouverte · Simple'), findsOneWidget);
    expect(find.byKey(const ValueKey('retenue')), findsOneWidget);
    expect(fond(), CouleursStrata.etatVert);
    expect(find.bySemanticsLabel(RegExp('acceptée, retenue : ')), findsOneWidget);
  });

  testWidgets('US-59 CA-5 : une autre carte n’a pas d’échelon', (tester) async {
    await afficher(tester, null);
    expect(find.text('Question ouverte · Simple'), findsOneWidget);
    expect(find.byKey(const ValueKey('retenue')), findsNothing);
  });

  CarteAVerifier carte(
    int id, {
    int? mot,
    Echelon? echelon,
    bool retenue = false,
    Decision decision = Decision.acceptee,
  }) => CarteAVerifier(
    id: id,
    qcm: true,
    question: 'question $id',
    reponse: 'r',
    propositions: const [],
    palier: 'simple',
    palierCorrige: null,
    eclaircissement: '',
    section: null,
    decision: decision,
    echelon: echelon,
    mot: mot == null ? null : (id: mot, texte: 'mot $mot'),
    retenue: retenue,
  );

  test('US-63 CA-7 : les cartes d’un même mot ensemble, dans l’ordre des marches ; une rejetée en dernier', () {
    final groupes = grouperParMot([
      carte(1, mot: 1, decision: Decision.rejetee),
      carte(2),
      carte(3, mot: 1, echelon: const Echelon(rang: 2, total: 2)),
      carte(4, mot: 2, echelon: const Echelon(rang: 1, total: 1)),
      carte(5, mot: 1, echelon: const Echelon(rang: 1, total: 2)),
    ]);
    expect(
      [
        for (final g in groupes) [for (final c in g) c.id],
      ],
      [
        [5, 3, 1],
        [2],
        [4],
      ],
    );
  });

  testWidgets('US-63 CA-7 : le cadre d’un mot montre le mot, ce qui est retenu et une marche par carte', (
    tester,
  ) async {
    final cartes = [
      carte(1, mot: 1, echelon: const Echelon(rang: 1, total: 2, acquise: true), retenue: true),
      carte(2, mot: 1, echelon: const Echelon(rang: 2, total: 2, active: true)),
    ];
    CarteAVerifier? ouverte;
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: Scaffold(
          body: ListView(
            children: [GroupeDuMot(cartes: cartes, toutes: cartes, ouvrir: (c) => ouverte = c)],
          ),
        ),
      ),
    );
    expect(find.text('mot 1'), findsOneWidget);
    expect(find.text('1 sur 2 retenue'), findsOneWidget);
    expect(find.byKey(const ValueKey('retenue')), findsOneWidget, reason: 'une coche à la place du 1');
    expect(find.text('2'), findsNothing, reason: 'US-74 CA-5 : plus de numéro de marche');
    expect(find.text('QCM · Simple'), findsNWidgets(2));
    expect(find.bySemanticsLabel(RegExp('acceptée : question 2')), findsOneWidget);
    await tester.tap(find.text('question 2'));
    expect(ouverte?.id, 2);
  });

  testWidgets('US-74 CA-5 : une carte qui attend la reconnaissance le dit, sans numéro', (tester) async {
    await afficher(tester, const Echelon(rang: 2, total: 3, enAttente: true));
    expect(find.text('Question ouverte · Simple · Après la reconnaissance'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('acceptée, après la reconnaissance : ')), findsOneWidget);
  });
}
