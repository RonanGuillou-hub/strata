// US-78 : ce que coûte le service d'IA, côté données (appels notés, coût du mois, prix inconnu, recopie des
// générations déjà faites).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/cle_acces.dart';
import 'package:strata/donnees/depot_couts.dart';
import 'package:strata/donnees/modeles_ia.dart';

import '../aides/service_ia.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotCouts couts;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    couts = DepotCouts(base);
  });
  tearDown(() => base.close());

  Future<void> appel(String modele, int? entree, int? sortie, {String? date}) => base.insert('appel_ia', {
    'modele': modele,
    'jetons_entree': entree,
    'jetons_sortie': sortie,
    'date_creation': ?date,
  });

  test('US-78 CA-2 : le coût d’un appel suit le prix du modèle qui a répondu', () {
    expect(coutAppel('claude-sonnet-5-5', 1000000, 100000), closeTo(3.0, 1e-9));
    expect(coutAppel('claude-opus-5-5', 1000, 100), closeTo(0.006, 1e-9));
    expect(coutAppel('claude-haiku-5-5', 1000000, 1000000), closeTo(0.6, 1e-9));
  });

  test('US-78 CA-4 : un modèle au prix inconnu, ou des jetons inconnus, ne sont pas chiffrés', () {
    expect(coutAppel('mistral-large-latest', 1000, 100), isNull);
    expect(coutAppel('claude-sonnet-5', 1000, 100), isNull);
    expect(coutAppel('claude-sonnet-5-5', null, 100), isNull);
  });

  test('US-78 CA-1 : le coût du mois ne compte que les appels de ce mois-là', () async {
    final maintenant = DateTime.now();
    await appel('claude-sonnet-5-5', 1000000, 100000);
    await appel('claude-sonnet-5-5', 1000000, 0, date: '2020-01-15T10:00:00.000Z');
    await appel('mistral-large-latest', 1000, 100);
    final mois = await couts.duMois(maintenant);
    expect(mois.dollars, closeTo(3.0, 1e-9));
    expect(mois.nonChiffres, 1);
    expect(mois.appels, 2);
    final ancien = await couts.duMois(DateTime(2020, 1, 20));
    expect(ancien.dollars, closeTo(2.0, 1e-9));
  });

  test('US-78 CA-3 : chaque réponse du service est notée, avec le modèle qui a répondu et ses jetons', () async {
    final factice = ServiceIaFactice();
    final service = ServiceIaCompte(factice, couts);
    final attente = service.generer(
      cle: 'sk-ant-cle',
      fournisseur: Fournisseur.claude,
      consigne: 'c',
      message: 'm',
      schema: const {},
    );
    await pumpEventQueue();
    factice.repondre('{}', modele: 'claude-sonnet-5-5', jetonsEntree: 970, jetonsSortie: 90);
    expect((await attente).texte, '{}');
    final lignes = await base.query('appel_ia');
    expect(lignes.single['modele'], 'claude-sonnet-5-5');
    expect(lignes.single['jetons_entree'], 970);
    expect(lignes.single['jetons_sortie'], 90);
  });

  test('US-78 CA-2 : les générations déjà faites sont recopiées au passage au schéma 35', () async {
    final dossier = await Directory.systemTemp.createTemp('strata_couts');
    addTearDown(() => dossier.delete(recursive: true));
    final chemin = p.join(dossier.path, 'strata.db');
    final ancienne = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: chemin, version: 34);
    final cours = await ancienne.insert('cours', {'nom': 'Anglais'});
    final module = await ancienne.insert('module', {'cours_id': cours, 'nom': 'Semaine 1', 'rang': 1});
    final consigne = (await ancienne.query('consigne', limit: 1)).single['consigne_id'];
    await ancienne.insert('generation', {
      'module_id': module,
      'consigne_id': consigne,
      'service_ia': 'claude-sonnet-5-5',
      'issue': 'terminee',
      'jetons_entree': 20000,
      'jetons_sortie': 8000,
      'date_fin': '2026-12-10T09:00:00.000Z',
    });
    await ancienne.insert('generation', {
      'module_id': module,
      'consigne_id': consigne,
      'service_ia': 'claude-sonnet-5-5',
    });
    await ancienne.close();
    final remise = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: chemin);
    final lignes = await remise.query('appel_ia');
    expect(lignes, hasLength(1), reason: 'une génération sans jetons n’est pas recopiée');
    expect(lignes.single['date_creation'], '2026-12-10T09:00:00.000Z');
    expect((await DepotCouts(remise).duMois(DateTime(2026, 12, 14))).dollars, closeTo(0.12, 1e-9));
    await remise.close();
  });
}
