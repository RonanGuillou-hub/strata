// US-22 : régler le plafond de cartes par module, côté données (DepotParametres). Base en mémoire sur le PC.
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/configuration.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_parametres.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotParametres depot;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotParametres(base);
  });
  tearDown(() => base.close());

  test('US-22 CA-1 : sur une installation neuve, le plafond vaut 30', () async {
    expect(await depot.plafondCartes(), 30);
  });

  test('US-22 CA-2 : seules les valeurs de 5 à 100 sont acceptées', () async {
    for (final valeur in [5, 100, 20]) {
      await depot.reglerPlafond(valeur);
      expect(await depot.plafondCartes(), valeur);
    }
    for (final valeur in [4, 101, 0, -3]) {
      await expectLater(depot.reglerPlafond(valeur), throwsA(isA<PlafondHorsBornes>()), reason: '$valeur');
    }
    expect(await depot.plafondCartes(), 20, reason: 'valeur refusée : rien ne change');
  });

  test('US-22 CA-3 : la valeur enregistrée est écrite dans les paramètres, avec la date de modification', () async {
    final avant = (await base.query('parametres')).single['date_modification'];
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await depot.reglerPlafond(25);
    final ligne = (await base.query('parametres')).single;
    expect(ligne['plafond_cartes'], 25);
    expect(ligne['date_modification'], isNot(avant));
  });

  test('US-18 CA-6 : le bandeau est déplié au départ, et le choix de le réduire est gardé', () async {
    expect(await depot.bandeauReduit(), isFalse);
    await depot.reglerBandeau(reduit: true);
    expect(await DepotParametres(base).bandeauReduit(), isTrue);
    await depot.reglerBandeau(reduit: false);
    expect(await depot.bandeauReduit(), isFalse);
  });

  test('US-39 CA-4 : sans choix, le modèle est celui fixé à la construction', () async {
    expect(await depot.modele(Fournisseur.claude), modeleClaude);
    expect(await depot.modele(Fournisseur.mistral), modeleMistral);
  });

  test('US-39 CA-5 : un modèle par fournisseur, gardé quand on change de clé', () async {
    await depot.reglerModele(Fournisseur.claude, 'claude-sonnet-5-5');
    await depot.reglerModele(Fournisseur.mistral, 'mistral-small-latest');
    expect(await depot.modele(Fournisseur.claude), 'claude-sonnet-5-5');
    expect(await depot.modele(Fournisseur.mistral), 'mistral-small-latest');
  });
}
