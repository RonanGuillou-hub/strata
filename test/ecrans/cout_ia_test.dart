// US-78 : ce que coûte le service d'IA, dans le bloc « Intelligence artificielle » de Paramètres, ouvert depuis l'accueil.
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/app.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/ecrans/parametres.dart';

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

  testWidgets('US-78 CA-1 : « Intelligence artificielle » dit le coût du mois et celui du mois précédent', (
    tester,
  ) async {
    final maintenant = DateTime.now();
    await appel('claude-sonnet-5-5', 100000, 22000);
    await appel('claude-sonnet-5-5', 50000, 8000, date: DateTime(maintenant.year, maintenant.month - 1, 10));
    await ouvrirParametres(tester);
    expect(find.text('Coût ce mois-ci'), findsOneWidget);
    expect(find.text('environ 0,42 \$'), findsOneWidget);
    expect(find.textContaining('Mois dernier : environ 0,18 \$.'), findsOneWidget);
    expect(find.textContaining('La facture du fournisseur fait foi.'), findsOneWidget);
    expect(find.textContaining('pas chiffrée'), findsNothing);
  });

  testWidgets('US-78 CA-4 : un modèle au prix inconnu est dit non chiffré, sans coût inventé', (tester) async {
    await appel('mistral-large-latest', 100000, 22000);
    await ouvrirParametres(tester);
    expect(find.text('0 \$'), findsOneWidget);
    expect(find.textContaining('Une partie n’est pas chiffrée : prix du modèle inconnu.'), findsOneWidget);
  });

  test('US-78 CA-5 : le montant est toujours dit « environ »', () {
    expect(montantEnClair(0.4234), 'environ 0,42 \$');
    expect(montantEnClair(0.003), 'moins de 0,01 \$');
    expect(montantEnClair(0), '0 \$');
  });
}
