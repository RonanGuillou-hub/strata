// US-57 : choisir les types de cartes d'un cours de langue, côté données et génération.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/regles/generation_mots.dart';

import '../aides/module_presque_plein.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotCours depot;
  late Cours anglais;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotCours(base);
    anglais = await depot.reglerLangueApprise((await depot.creer(nom: 'Anglais')).id, 'en');
  });
  tearDown(() => base.close());

  test('US-57 CA-4 : par défaut tous les types livrés, dans l’ordre de l’échelle ; 3 cartes par mot', () async {
    expect(anglais.typesCarte, [
      'reconnaissance',
      'sens',
      'definition',
      'formes',
      'phrase_a_trous',
      'phrase_a_reconstruire',
      'dictee',
    ]);
    expect(anglais.cartesParMot, 3, reason: 'les formes ne viennent qu’avec un verbe irrégulier');
  });

  test('US-57 CA-4 : un choix enregistré se relit, dans l’ordre de l’échelle, sans type imposé', () async {
    final r = await depot.enregistrerReglages(anglais.id, anglais.copie(typesChoisis: () => ['formes', 'sens']));
    expect(r.typesCarte, ['sens', 'formes']);
    expect(r.cartesParMot, 1);
    expect((await depot.lire(anglais.id)).typesCarte, ['sens', 'formes']);
  });

  test('US-57 CA-4 : la place d’un mot dans un module suit le nombre de types cochés', () async {
    await depot.enregistrerReglages(anglais.id, anglais.copie(typesChoisis: () => ['reconnaissance']));
    final module = await DepotModules(base).creer(coursId: anglais.id, nom: 'Semaine 1');
    await laisserPlace(base, module.id, 5);
    final mots = DepotMots(base);
    for (final m in ['bank', 'seek', 'wear', 'lawn']) {
      await mots.ajouter(module.id, m);
    }
    expect(await mots.aDeLaPlace(module.id), isTrue, reason: '4 cartes prévues, une de plus tient dans 5');
    await mots.ajouter(module.id, 'sore');
    expect(await mots.aDeLaPlace(module.id), isFalse);
  });

  test('US-62 CA-2 : un module garde ses types, même si le cours change ; sans choix, il suit le cours', () async {
    final modules = DepotModules(base);
    final verbes = await modules.creer(coursId: anglais.id, nom: 'Verbes');
    final autre = await modules.creer(coursId: anglais.id, nom: 'Semaine 1');
    final mots = DepotMots(base);
    expect(await mots.typesChoisis(verbes.id), isNull);
    await mots.reglerTypes(verbes.id, ['sens', 'formes']);
    expect((await coursPourModule(base, verbes.id)).typesCarte, ['sens', 'formes']);
    expect((await coursPourModule(base, autre.id)).typesCarte, hasLength(7));
    await depot.enregistrerReglages(anglais.id, anglais.copie(typesChoisis: () => ['reconnaissance', 'sens']));
    expect((await coursPourModule(base, verbes.id)).typesCarte, ['sens', 'formes']);
    expect((await coursPourModule(base, autre.id)).typesCarte, ['reconnaissance', 'sens']);
    await mots.reglerTypes(verbes.id, null);
    expect((await coursPourModule(base, verbes.id)).typesCarte, ['reconnaissance', 'sens']);
  });

  test('US-62 CA-3 : les cartes prévues et la place d’un mot suivent le choix du module', () async {
    final module = await DepotModules(base).creer(coursId: anglais.id, nom: 'Semaine 1');
    await laisserPlace(base, module.id, 5);
    final mots = DepotMots(base);
    await mots.ajouter(module.id, 'bank');
    expect((await mots.cartesParMot(module.id), await mots.aDeLaPlace(module.id)), (3, false));
    await mots.reglerTypes(module.id, ['sens']);
    expect((await mots.cartesParMot(module.id), await mots.aDeLaPlace(module.id)), (1, true));
  });

  test('US-57 CA-4 : la génération ne demande et ne garde que les types cochés', () {
    final bank = Mot(id: 1, mot: 'bank', ajoute: DateTime(2026, 12, 9));
    final message = messageMots(
      langueApprise: 'en',
      langueApprenant: 'fr',
      niveau: 'B1',
      mots: [bank],
      types: ['reconnaissance', 'sens'],
    );
    expect(message, contains('Types de cartes voulus : reconnaissance, sens\n'));
    final lues = lireCartesMots(
      '{"cartes":['
      '{"mot":1,"type":"reconnaissance","palier":"simple","question":"bank","reponse":"la banque",'
      '"propositions":[],"eclaircissement":"x"},'
      '{"mot":1,"type":"definition","palier":"simple","question":"banque (définition)","reponse":"bank",'
      '"propositions":[],"eclaircissement":"x"}]}',
      mots: [bank],
      types: ['reconnaissance', 'sens'],
    );
    expect([for (final c in lues.cartes) c.type], ['reconnaissance']);
    expect(lues.ecartees, 1);
  });
}
