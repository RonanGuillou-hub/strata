// US-40 : l'accueil sans cours montre le chemin jusqu'à la première séance, en quatre lignes, puis « Créer ».
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';

import '../aides/ecrans.dart';

const chemin = [
  'Créez un cours et un module.',
  'Ajoutez-y vos ressources.',
  'Strata en tire des cartes.',
  'Vérifiez-les, puis révisez.',
];

void main() {
  sqfliteFfiInit();
  late Database base;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
  });
  tearDown(() => base.close());

  Future<void> lancer(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 1080 / 411;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(StrataApp(base: base));
    await attendreBase(tester);
  }

  testWidgets('US-40 CA-1 : sans cours, le chemin en quatre lignes, dans l’ordre, sous la devise, puis « Créer »', (
    tester,
  ) async {
    await lancer(tester);
    final hauts = [for (final l in chemin) tester.getRect(find.text(l)).top];
    expect(hauts, orderedEquals([...hauts]..sort()), reason: 'dans l’ordre, de haut en bas');
    final devise = tester.getRect(find.text('Apprendre par étapes'));
    expect(hauts.first, greaterThan(devise.bottom));
    final creer = tester.getRect(bouton('Créer'));
    expect(creer.top, greaterThan(tester.getRect(find.text(chemin.last)).bottom));
    expect(tester.widget(bouton('Créer')), isA<FilledButton>());
    expect(creer.bottom, lessThanOrEqualTo(891), reason: 'tout tient sur l’écran du Galaxy');
    expect(find.textContaining('Créez un cours, ajoutez-y un module'), findsNothing, reason: 'remplace l’invitation');
  });

  testWidgets('US-40 CA-4 : chaque ligne se lit avec son numéro', (tester) async {
    final semantique = tester.ensureSemantics();
    await lancer(tester);
    for (final (i, l) in chemin.indexed) {
      expect(find.bySemanticsLabel('${i + 1} sur 4, $l'), findsOneWidget);
    }
    semantique.dispose();
  });
}
