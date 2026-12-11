// T-20 CA-6 : la bande « Version de test » de « Strata dev ».
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:strata/ecrans/version_de_test.dart';

void main() {
  testWidgets('T-20 CA-6 : la bande reste en haut, sans rien cacher, même sous une fenêtre', (tester) async {
    tester.view.padding = const FakeViewPadding(top: 90);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, enfant) => BandeTest(child: enfant!),
        home: Scaffold(
          appBar: AppBar(title: const Text('Accueil')),
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const AlertDialog(title: Text('Fenêtre')),
              ),
              child: const Text('Ouvrir'),
            ),
          ),
        ),
      ),
    );
    final bas = tester.getBottomLeft(find.text('VERSION DE TEST')).dy;
    expect(tester.getTopLeft(find.byType(AppBar)).dy, closeTo(bas + 3, .1));
    // L'espace de l'heure n'est pas compté deux fois.
    expect(tester.getSize(find.byType(AppBar)).height, kToolbarHeight);
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    expect(find.text('Fenêtre'), findsOneWidget);
    expect(find.text('VERSION DE TEST').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
