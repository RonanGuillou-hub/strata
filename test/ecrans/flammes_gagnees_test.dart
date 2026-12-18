// US-93 : voir les flammes gagnées à la fin d'une séance, sur la flamme du haut (maquette « us-93-flammes-gagnees »,
// variante B : avec éclat).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strata/ecrans/flamme.dart';
import 'package:strata/regles/flammes.dart';
import 'package:strata/theme/theme_strata.dart';

final aujourdhui = DateTime(2026, 12, 17);

void main() {
  /// La flamme du haut, dans une barre marine ; [changer] remplace ses flammes, comme au retour d'une séance.
  late void Function(Flammes) changer;

  Future<void> afficher(WidgetTester tester, Flammes avant, {bool sansAnimations = false, Widget? corps}) async {
    var flammes = avant;
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: sansAnimations),
          child: StatefulBuilder(
            builder: (context, setState) {
              changer = (f) => setState(() => flammes = f);
              return Scaffold(
                appBar: AppBar(actions: [FlammeDuHaut(flammes: flammes)]),
                body: corps,
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Flammes flammes(int total, {int suite = 3, bool revis = false}) =>
      Flammes(aujourdhui: aujourdhui, total: total, suite: suite, revisAujourdhui: revis);

  testWidgets('US-93 CA-1 : au retour d’une séance, « +72 » s’élève, le nombre monte de 648 à 720, avec éclat', (
    tester,
  ) async {
    await afficher(tester, flammes(648));
    expect(find.text('648'), findsOneWidget);
    expect(find.text('+72'), findsNothing);

    changer(flammes(720, suite: 4, revis: true));
    await tester.pump();
    await tester.pump(delaiGainFlammes ~/ 2);
    expect(find.text('648'), findsOneWidget, reason: 'rien ne bouge pendant que l’écran de la séance se ferme');
    await tester.pump(delaiGainFlammes);
    await tester.pump(const Duration(milliseconds: 50));
    final envol = find.byKey(const ValueKey('gain-qui-s-envole'));
    final flamme = tester.getCenter(find.byKey(const ValueKey('flamme')));
    expect(envol, findsOneWidget);
    expect(
      tester.getCenter(envol).dy,
      greaterThan(400),
      reason: 'sans carte de séance à l’écran, il monte du bas de l’écran (essai du 18/12)',
    );
    await tester.pump(dureeGainFlammes * partVolGainFlammes * 0.8);
    expect((tester.getCenter(envol) - flamme).distance, lessThan(120), reason: 'il va vers la flamme');
    await tester.pump(dureeGainFlammes * 0.2);
    expect(find.byKey(const ValueKey('eclat-flamme')), findsOneWidget, reason: 'variante B : halo et étincelles');
    final milieu = int.parse(
      tester.widget<Text>(find.byKey(const ValueKey('nombre-flammes'))).data!.replaceAll(' ', ''),
    );
    expect(milieu, inExclusiveRange(648, 720), reason: 'le nombre compte');

    await tester.pump(dureeGainFlammes);
    expect(find.text('720'), findsOneWidget);
    expect(find.text('+72'), findsNothing, reason: 'le gain s’efface');
    expect(find.byKey(const ValueKey('eclat-flamme')), findsNothing);
    expect(delaiGainFlammes + dureeGainFlammes, lessThanOrEqualTo(const Duration(seconds: 3)));
  });

  testWidgets('US-93 CA-1 : « +72 » part du bouton « Révisions », vole jusqu’à la flamme, puis le nombre compte', (
    tester,
  ) async {
    await afficher(
      tester,
      flammes(648),
      corps: Align(
        alignment: Alignment.bottomLeft,
        child: KeyedSubtree(key: departGainFlammes, child: const SizedBox(width: 88, height: 56)),
      ),
    );
    final carte = tester.getCenter(find.byKey(departGainFlammes));
    final flamme = tester.getCenter(find.byKey(const ValueKey('flamme')));
    changer(flammes(720, suite: 4, revis: true));
    await tester.pump();
    await tester.pump(delaiGainFlammes);
    await tester.pump(const Duration(milliseconds: 50));
    final envol = find.byKey(const ValueKey('gain-qui-s-envole'));
    expect(envol, findsOneWidget);
    expect((tester.getCenter(envol) - carte).distance, lessThan(30), reason: 'il part du bouton « Révisions »');
    expect(find.text('648'), findsOneWidget, reason: 'le nombre attend l’arrivée');
    expect(find.byKey(const ValueKey('eclat-flamme')), findsNothing);

    await tester.pump(dureeGainFlammes * partVolGainFlammes * 0.8);
    expect(
      (tester.getCenter(envol) - flamme).distance,
      lessThan((carte - flamme).distance / 3),
      reason: 'il rejoint la flamme',
    );
    expect(find.text('648'), findsOneWidget);

    await tester.pump(dureeGainFlammes * 0.3);
    expect(envol, findsNothing, reason: 'arrivé, il se fond dans la flamme');
    expect(find.byKey(const ValueKey('eclat-flamme')), findsOneWidget);
    final milieu = int.parse(
      tester.widget<Text>(find.byKey(const ValueKey('nombre-flammes'))).data!.replaceAll(' ', ''),
    );
    expect(milieu, inExclusiveRange(648, 720), reason: 'le compteur monte à l’arrivée');

    await tester.pump(dureeGainFlammes);
    expect(find.text('720'), findsOneWidget);
    expect(find.byKey(const ValueKey('eclat-flamme')), findsNothing);
  });

  testWidgets('US-93 CA-2 : une séance qui ne rapporte rien n’anime rien', (tester) async {
    await afficher(tester, flammes(648));
    changer(flammes(648, revis: true));
    await tester.pump();
    await tester.pump(delaiGainFlammes * 2);
    expect(find.textContaining('+'), findsNothing);
    expect(find.byKey(const ValueKey('eclat-flamme')), findsNothing);
    expect(find.text('648'), findsOneWidget);
  });

  testWidgets('US-93 CA-2 : la flamme qui repart de 0 ne s’anime pas', (tester) async {
    await afficher(tester, flammes(648));
    changer(flammes(0, suite: 0));
    await tester.pump();
    await tester.pump(delaiGainFlammes * 2);
    expect(find.textContaining('+'), findsNothing);
  });

  testWidgets('US-93 CA-3 : au 7e jour de suite, l’animation est suivie de la bulle du doublement', (tester) async {
    await afficher(tester, flammes(1240, suite: 6));
    changer(flammes(1384, suite: 7, revis: true));
    await tester.pump();
    await tester.pump(delaiGainFlammes);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const ValueKey('bulle-flamme')), findsNothing, reason: 'pas pendant l’animation');
    await tester.pump(dureeGainFlammes);
    expect(find.byKey(const ValueKey('bulle-flamme')), findsOneWidget);
    expect(find.text('7 jours de suite'), findsOneWidget);
    expect(find.text('Vos flammes comptent double.'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('bulle-flamme'))).height,
      lessThan(200),
      reason: 'la bulle garde la taille de son texte',
    );
    await tester.pump(dureeAnnonce);
    expect(find.byKey(const ValueKey('bulle-flamme')), findsNothing, reason: 'quelques secondes');
  });

  testWidgets('US-93 CA-3 : au 30e jour, triple ; un autre jour, pas de bulle', (tester) async {
    await afficher(tester, flammes(5000, suite: 29));
    changer(flammes(5300, suite: 30, revis: true));
    await tester.pump();
    await tester.pump(delaiGainFlammes);
    await tester.pump(dureeGainFlammes);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('30 jours de suite'), findsOneWidget);
    expect(find.text('Vos flammes comptent triple.'), findsOneWidget);
    await tester.pump(dureeAnnonce);

    await afficher(tester, flammes(648, suite: 3));
    changer(flammes(720, suite: 4, revis: true));
    await tester.pump();
    await tester.pump(delaiGainFlammes);
    await tester.pump(dureeGainFlammes);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('bulle-flamme')), findsNothing);
  });

  testWidgets('US-93 CA-4 : si Android supprime les animations, le nombre change d’un coup', (tester) async {
    await afficher(tester, flammes(648), sansAnimations: true);
    changer(flammes(720, suite: 4, revis: true));
    await tester.pump();
    expect(find.text('720'), findsOneWidget);
    expect(find.text('+72'), findsNothing);
    expect(find.byKey(const ValueKey('eclat-flamme')), findsNothing);
  });

  testWidgets('US-93 CA-5 : le lecteur d’écran annonce le gain et le total', (tester) async {
    final semantique = tester.ensureSemantics();
    await afficher(tester, flammes(648));
    changer(flammes(720, suite: 4, revis: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      tester.getSemantics(find.byKey(const ValueKey('flamme'))),
      isSemantics(label: '72 flammes gagnées, 720 au total', isLiveRegion: true),
    );
    semantique.dispose();
  });
}
