// US-78 : le coût du service d'IA est noté (table appel_ia) mais plus affiché à l'utilisateur (décision du 17/12/2026 :
// il pourra être facturé plus cher que le coût réel).
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';

import '../aides/cle.dart';
import '../aides/ecrans.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late CoffreMemoire coffre;
  late VerificateurFactice verificateur;

  setUp(() async {
    PackageInfo.setMockInitialValues(
      appName: 'Strata',
      packageName: 'fr.strata.strata',
      version: '1.0.0',
      buildNumber: '3',
      buildSignature: '',
    );
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    coffre = CoffreMemoire();
    verificateur = VerificateurFactice();
    await DepotCle(coffre: coffre, base: base, verificateur: verificateur).enregistrer('sk-ant-cle-essai-1234');
  });
  tearDown(() => base.close());

  Future<void> appel(String modele, int entree, int sortie, {DateTime? date}) => base.insert('appel_ia', {
    'modele': modele,
    'jetons_entree': entree,
    'jetons_sortie': sortie,
    if (date != null) 'date_creation': date.toUtc().toIso8601String(),
  });

  Future<void> ouvrirParametres(WidgetTester tester) async {
    await tester.pumpWidget(StrataApp(base: base, coffre: coffre, verificateur: verificateur));
    await attendreBase(tester);
    await tester.tap(find.byTooltip('Paramètres'));
    await attendreBase(tester);
    await deplier(tester, 'Intelligence artificielle');
    await tester.pumpAndSettle();
  }

  testWidgets('US-78 CA-1 : aucun coût n’est affiché dans Paramètres (décision du 17/12/2026), l’appel reste noté', (
    tester,
  ) async {
    await appel('claude-sonnet-5-5', 100000, 22000);
    await ouvrirParametres(tester);
    expect(find.text('Intelligence artificielle'), findsOneWidget);
    expect(find.text('Coût ce mois-ci'), findsNothing);
    expect(find.textContaining('\$'), findsNothing);
    expect(find.textContaining('coût'), findsNothing);
    expect(await base.query('appel_ia'), hasLength(1), reason: 'le coût réel se mesure encore, hors de l’écran');
  });
}
