// La barre d'une séance (demande de l'utilisateur du 30/11/2026) : la répartition des réponses, comme sur les
// maquettes de la séance et de l'accueil, et un trait à la moitié.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strata/ecrans/barre_seance.dart';
import 'package:strata/ecrans/carte_du_jour.dart' show vertBarre;
import 'package:strata/theme/couleurs_strata.dart';

void main() {
  Future<void> poser(WidgetTester tester, List<bool> resultats, int total) => tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(
          width: 302,
          child: BarreSeance(resultats: resultats, total: total),
        ),
      ),
    ),
  );

  Rect bloc(WidgetTester tester, String nom) => tester.getRect(find.byKey(ValueKey('barre-$nom')));

  testWidgets('US-15 CA-1 : les justes d’un bloc, puis les fausses, quel que soit l’ordre des réponses', (
    tester,
  ) async {
    await poser(tester, [false, true, false, true, true, true], 6);
    final justes = bloc(tester, 'justes');
    final fausses = bloc(tester, 'fausses');
    expect(justes.left, lessThan(fausses.left));
    expect(justes.width / fausses.width, moreOrLessEquals(2, epsilon: .05));
    expect(tester.widget<ColoredBox>(find.byKey(const ValueKey('barre-justes'))).color, vertBarre);
    expect(tester.widget<ColoredBox>(find.byKey(const ValueKey('barre-fausses'))).color, CouleursStrata.ambre);
    expect(find.byKey(const ValueKey('barre-reste')), findsNothing);
  });

  testWidgets('US-15 CA-1 : pendant la séance, les cartes non notées forment le reste', (tester) async {
    await poser(tester, [true, false], 4);
    expect(bloc(tester, 'reste').width, moreOrLessEquals(150, epsilon: 2));
    expect(tester.widget<ColoredBox>(find.byKey(const ValueKey('barre-reste'))).color, BarreSeance.reste);
  });

  testWidgets('US-15 CA-1 : un trait marque la moitié de la barre et dépasse en hauteur', (tester) async {
    await poser(tester, [true, true, false], 3);
    final barre = tester.getRect(find.byKey(const ValueKey('barre-avancement')));
    final trait = tester.getRect(find.byKey(const ValueKey('marqueur-moitie')));
    expect(trait.center.dx, moreOrLessEquals(barre.center.dx, epsilon: .5));
    expect(trait.height, greaterThan(bloc(tester, 'justes').height));
  });

  testWidgets('US-15 CA-1 : sans réponse ni carte, la barre reste vide', (tester) async {
    await poser(tester, const [], 0);
    expect(find.byType(ColoredBox), findsNothing);
    expect(find.byKey(const ValueKey('marqueur-moitie')), findsOneWidget);
  });
}
