// US-59 CA-3 : l'échelon d'une carte de mot dans la liste des cartes (écran 9).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/ecrans/cartes_du_module.dart';
import 'package:strata/theme/theme_strata.dart';

void main() {
  Future<void> afficher(WidgetTester tester, Echelon? echelon) => tester.pumpWidget(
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
          ),
          ouvrir: () {},
        ),
      ),
    ),
  );

  testWidgets('US-59 CA-3 : la carte d’un mot montre son échelon, et « Acquise » quand elle l’est', (tester) async {
    await afficher(tester, const Echelon(rang: 2, total: 5, active: true));
    expect(find.text('2 sur 5'), findsOneWidget);
    expect(find.text('Acquise'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('acceptée, échelon 2 sur 5 :')), findsOneWidget);
    await afficher(tester, const Echelon(rang: 1, total: 5, acquise: true));
    expect(find.text('1 sur 5'), findsOneWidget);
    expect(find.text('Acquise'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('échelon 1 sur 5, acquise')), findsOneWidget);
  });

  testWidgets('US-59 CA-5 : une autre carte n’a ni échelon ni « Acquise »', (tester) async {
    await afficher(tester, null);
    expect(find.byKey(const ValueKey('echelon')), findsNothing);
    expect(find.byKey(const ValueKey('acquise')), findsNothing);
  });
}
