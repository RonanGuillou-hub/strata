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
    expect(find.text('Question ouverte · Simple · 2 sur 5'), findsOneWidget);
    expect(find.byKey(const ValueKey('retenue')), findsNothing);
    expect(fond(), CouleursStrata.blanc);
    expect(find.bySemanticsLabel(RegExp('acceptée, échelon 2 sur 5 :')), findsOneWidget);
    await afficher(tester, const Echelon(rang: 1, total: 5, acquise: true), retenue: true);
    expect(find.text('Question ouverte · Simple · 1 sur 5'), findsOneWidget);
    expect(find.byKey(const ValueKey('retenue')), findsOneWidget);
    expect(fond(), CouleursStrata.etatVert);
    expect(find.bySemanticsLabel(RegExp('acceptée, retenue, échelon 1 sur 5')), findsOneWidget);
  });

  testWidgets('US-59 CA-5 : une autre carte n’a pas d’échelon', (tester) async {
    await afficher(tester, null);
    expect(find.text('Question ouverte · Simple'), findsOneWidget);
    expect(find.byKey(const ValueKey('retenue')), findsNothing);
  });
}
