// US-20 CA-7 : le médaillon du feu d'artifice, sous le feu, puis descendu vers la notification et effacé.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strata/donnees/depot_modules.dart' show EtatProgression;
import 'package:strata/donnees/depot_seances.dart' show ChangementEtat;
import 'package:strata/ecrans/feu_artifice.dart';
import 'package:strata/theme/theme_strata.dart';

void main() {
  Future<void> afficher(WidgetTester tester, EtatProgression etat) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: MedaillonChangement(
                  changements: [ChangementEtat(module: 'Régression logistique', etat: etat)],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  final medaillon = find.byKey(const ValueKey('medaillon'));

  testWidgets('US-20 CA-7 : le médaillon tient sous le feu, puis descend vers le bas et s’efface', (tester) async {
    await afficher(tester, EtatProgression.debloque);
    await tester.pump(const Duration(milliseconds: 600));
    expect(medaillon, findsOneWidget);
    expect(find.text('Régression logistique débloqué', findRichText: true), findsOneWidget);
    expect(find.descendant(of: medaillon, matching: find.byIcon(Icons.lock_open)), findsOneWidget);
    final auFeu = tester.getCenter(medaillon).dy;
    expect((auFeu - 421).abs(), lessThan(40), reason: 'juste sous le feu');

    await tester.pump(const Duration(milliseconds: 1000)); // 1,6 s : le feu s'éteint, le médaillon est encore là
    expect((tester.getCenter(medaillon).dy - auFeu).abs(), lessThan(1), reason: 'il tient le temps du feu');

    await tester.pump(const Duration(milliseconds: 500)); // il descend
    expect(tester.getCenter(medaillon).dy, greaterThan(auFeu + 100), reason: 'vers la notification');

    await tester.pump(const Duration(milliseconds: 400)); // 2,5 s : effacé
    expect(medaillon, findsNothing);
  });

  testWidgets('US-20 CA-7 : pour un module maîtrisé, le médaillon porte la coupe', (tester) async {
    await afficher(tester, EtatProgression.maitrise);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.descendant(of: medaillon, matching: find.byIcon(Icons.emoji_events)), findsOneWidget);
    expect(find.text('Régression logistique maîtrisé', findRichText: true), findsOneWidget);
  });
}
