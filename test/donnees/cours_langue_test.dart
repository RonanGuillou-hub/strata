// US-49 : régler un cours de langue, côté données (DepotCours, schéma 14). Base en mémoire sur le PC.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/langues.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotCours depot;
  late Cours anglais;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotCours(base);
    anglais = await depot.creer(nom: 'Anglais');
  });
  tearDown(() => base.close());

  test('US-49 CA-1 : un cours est de type « Ressources » au départ ; les langues proposées (CA-3)', () async {
    expect(anglais.langueApprise, isNull);
    expect(anglais.deLangue, isFalse);
    expect(languesApprises.map((l) => l.nom), ['Anglais', 'Espagnol', 'Allemand', 'Italien']);
  });

  test(
    'US-49 CA-3 : votre langue (français) et le niveau (B1) par défaut ; votre langue exclut la langue apprise',
    () async {
      final c = await depot.reglerLangueApprise(anglais.id, 'en');
      expect(c.langueApprise, 'en');
      expect(c.langueApprenant, 'fr');
      expect(c.niveau, 'B1');
      expect(languesApprenant(apprise: 'en').map((l) => l.code), ['fr', 'es', 'de', 'it']);
      expect(niveaux.map((n) => n.code), ['A1', 'A2', 'B1', 'B2', 'C1', 'C2']);
    },
  );

  test('US-49 CA-3 : apprendre la langue qui était la vôtre remet votre langue au français', () async {
    await depot.reglerLangueApprise(anglais.id, 'es');
    await depot.reglerLangueApprenant(anglais.id, 'en');
    final c = await depot.reglerLangueApprise(anglais.id, 'en');
    expect(c.langueApprenant, 'fr');
  });

  test(
    'US-49 CA-1 : revenir au type « Ressources » retire la langue apprise et garde votre langue et le niveau',
    () async {
      await depot.reglerLangueApprise(anglais.id, 'en');
      await depot.reglerNiveau(anglais.id, 'C1');
      final c = await depot.reglerLangueApprise(anglais.id, null);
      expect(c.langueApprise, isNull);
      expect(c.niveau, 'C1');
    },
  );

  test('US-49 CA-4 : chaque niveau est dit en quelques mots', () {
    expect(niveaux.firstWhere((n) => n.code == 'B1').description, 'Se débrouiller dans la vie courante');
  });

  test('US-49 CA-5 : le modèle du cours est celui des paramètres au départ, puis la gamme choisie', () async {
    expect(anglais.modele, isNull);
    final c = await depot.reglerModele(anglais.id, GammeModele.equilibre);
    expect(c.modele, GammeModele.equilibre);
    expect((await depot.reglerModele(anglais.id, null)).modele, isNull);
  });

  test('US-49 CA-1 : schéma 14, les colonnes du cours de langue', () async {
    final colonnes = (await base.rawQuery('PRAGMA table_info(cours)')).map((c) => c['name']);
    expect(colonnes, containsAll(['langue_apprise', 'langue_apprenant', 'niveau', 'modele']));
    expect(versionSchema, greaterThanOrEqualTo(14));
  });
}
