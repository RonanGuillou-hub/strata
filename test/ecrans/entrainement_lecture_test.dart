// US-96 : s'entraîner à lire à voix haute, à côté de chaque haut-parleur de la séance. La reconnaissance vocale
// d'Android est simulée.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strata/donnees/ecoute.dart';
import 'package:strata/ecrans/entrainement_lecture.dart';
import 'package:strata/ecrans/reponse_tapee.dart' show HautParleur;
import 'package:strata/theme/theme_strata.dart';

void main() {
  const canal = MethodChannel('strata/ecoute');
  const phrase = 'The farmer has forty sheep.';
  late List<MethodCall> appels;
  late EntrainementLecture entrainement;

  tearDown(() {
    ecouteImpossible = false;
    languesSansEcoute.clear();
  });

  /// Une ligne « phrase + haut-parleur » et le résultat dessous ; le téléphone comprend [entendus], l'un après
  /// l'autre (« ! » : un échec).
  Future<void> ouvrir(WidgetTester tester, List<String> entendus, {bool micro = true, String texte = phrase}) async {
    var n = 0;
    appels = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (appel) async {
      appels.add(appel);
      if (appel.method != 'ecouter') return null;
      final t = entendus[n++];
      return t.startsWith('!') ? {'erreur': t.substring(1)} : {'texte': t, 'son': '$n.wav'};
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, null));
    entrainement = EntrainementLecture(langue: 'en');
    addTearDown(entrainement.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeStrata(),
        home: Scaffold(
          body: PorteeEntrainement(
            entrainement: entrainement,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: Text(texte)),
                    HautParleur(ecouter: () {}, texte: micro ? texte : null),
                  ],
                ),
                ResultatEntrainement(texte: texte),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Finder micro() => find.byTooltip('Lire à voix haute');

  testWidgets('US-96 CA-1 : un micro discret à droite du haut-parleur ; aucun sans phrase à lire', (tester) async {
    await ouvrir(tester, []);
    expect(micro(), findsOneWidget);
    expect(
      tester.getCenter(micro()).dx,
      greaterThan(tester.getCenter(find.byTooltip('Écouter')).dx),
      reason: 'à droite du haut-parleur',
    );
    await ouvrir(tester, [], micro: false);
    expect(micro(), findsNothing);
  });

  testWidgets('US-96 CA-2 : la lecture donne ses étoiles et marque les mots non compris, puis la suivante remplace', (
    tester,
  ) async {
    await ouvrir(tester, ['the farmer has sheep', 'the farmer has forty sheep']);
    await tester.tap(micro());
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('4 étoiles sur 5'), findsOneWidget);
    expect(find.byKey(const ValueKey('phrase-entrainement')), findsOneWidget, reason: 'un mot manque');
    await tester.tap(micro());
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('5 étoiles sur 5'), findsOneWidget);
    expect(find.byKey(const ValueKey('phrase-entrainement')), findsNothing, reason: 'tout est compris');
    entrainement.vider();
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('5 étoiles sur 5'), findsNothing, reason: 'carte suivante');
  });

  testWidgets('US-96 CA-2 : moins de cinq mots, autant d’étoiles que de mots', (tester) async {
    await ouvrir(tester, ['the farmer has forty sheep'], texte: 'to borrow');
    await tester.tap(micro());
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('0 étoile sur 2'), findsOneWidget);
    expect(find.byIcon(Icons.star_border), findsNWidgets(2));
  });

  testWidgets('US-96 CA-3 : l’enregistrement s’efface aussitôt', (tester) async {
    await ouvrir(tester, ['the farmer has forty sheep']);
    await tester.tap(micro());
    await tester.pumpAndSettle();
    expect(appels.map((a) => a.method), containsAllInOrder(['ecouter', 'effacer']));
  });

  testWidgets('US-96 CA-4 : un silence ne donne rien ; le micro refusé, il disparaît', (tester) async {
    await ouvrir(tester, ['!rien', '!micro']);
    await tester.tap(micro());
    await tester.pumpAndSettle();
    expect(find.byType(ResultatEntrainement), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('étoile')), findsNothing);
    expect(micro(), findsOneWidget);
    await tester.tap(micro());
    await tester.pumpAndSettle();
    expect(micro(), findsNothing);
  });
}
