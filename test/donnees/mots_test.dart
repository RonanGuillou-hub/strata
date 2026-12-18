// US-50 : ajouter des mots à un module, côté données (DepotMots). Base en mémoire sur le PC.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';

import '../aides/module_genere.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotMots mots;
  late DepotModules modules;
  late int coursId;
  late Module semaine1;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    final cours = await DepotCours(base).creer(nom: 'Anglais');
    coursId = (await DepotCours(base).reglerLangueApprise(cours.id, 'en')).id;
    modules = DepotModules(base);
    mots = DepotMots(base);
    semaine1 = await modules.creer(coursId: coursId, nom: 'Semaine 1');
  });
  tearDown(() => base.close());

  test('US-50 CA-3 : un mot ajouté est enregistré, avec son sens voulu, en attente, en tête de liste', () async {
    await mots.ajouter(semaine1.id, 'thorough');
    final bank = await mots.ajouter(semaine1.id, '  bank ', sens: ' la rive, pas la banque ');
    expect(bank.mot, 'bank');
    expect(bank.sens, 'la rive, pas la banque');
    expect(bank.enAttente, isTrue);
    final liste = await mots.lister(semaine1.id);
    expect(liste.map((m) => m.mot), ['bank', 'thorough'], reason: 'le plus récent d’abord');
    expect(liste.last.sens, isNull);
  });

  test('US-50 CA-3 : un mot vide est refusé', () async {
    await expectLater(mots.ajouter(semaine1.id, '   '), throwsA(isA<MotVide>()));
  });

  test('US-50 CA-5 : un mot déjà dans le cours est refusé, en disant dans quel module', () async {
    await mots.ajouter(semaine1.id, 'Thorough');
    final semaine2 = await modules.creer(coursId: coursId, nom: 'Semaine 2');
    await expectLater(
      mots.ajouter(semaine2.id, ' thorough'),
      throwsA(isA<MotDejaPresent>().having((e) => e.module, 'module', 'Semaine 1')),
    );
  });

  test(
    'US-50 CA-5 : un mot présent seulement dans un module archivé s’ajoute, et n’est plus retiré des listes',
    () async {
      await mots.ajouter(semaine1.id, 'thorough');
      final semaine2 = await modules.creer(coursId: coursId, nom: 'Semaine 2');
      await modules.archiver(semaine1.id);
      expect(await mots.motsDuCours(semaine2.id), isEmpty, reason: 'une liste sur un thème peut le reproposer');
      final m = await mots.ajouter(semaine2.id, 'Thorough');
      expect(m.enAttente, isTrue);
      expect(await mots.motsDuCours(semaine2.id), {'thorough'});
    },
  );

  test(
    'US-50 CA-5 : le même mot avec un autre sens voulu est une entrée à part ; avec le même, il est refusé',
    () async {
      await mots.ajouter(semaine1.id, 'to gather', sens: 'rassembler');
      await mots.ajouter(semaine1.id, 'to gather', sens: 'comprendre, déduire');
      await mots.ajouter(semaine1.id, 'to gather');
      await expectLater(mots.ajouter(semaine1.id, 'To gather ', sens: ' Rassembler'), throwsA(isA<MotDejaPresent>()));
      await expectLater(mots.ajouter(semaine1.id, 'to gather'), throwsA(isA<MotDejaPresent>()));
      expect((await mots.lister(semaine1.id)).length, 3);
    },
  );

  test('US-50 CA-4 : un mot en attente se retire', () async {
    final m = await mots.ajouter(semaine1.id, 'thorough');
    await mots.retirer(m.id);
    expect(await mots.lister(semaine1.id), isEmpty);
  });

  test('US-50 CA-6 : la place d’un module se compte en cartes ; un module plein refuse le mot', () async {
    await DepotCours(base).enregistrerReglages(
      coursId,
      (await DepotCours(base).lire(coursId)).copie(plafondChoisi: () => 5),
    ); // une place : 3 cartes par mot
    expect(await mots.aDeLaPlace(semaine1.id), isTrue);
    await mots.ajouter(semaine1.id, 'thorough');
    expect(await mots.aDeLaPlace(semaine1.id), isFalse);
    await expectLater(mots.ajouter(semaine1.id, 'bank'), throwsA(isA<ModulePlein>()));
  });

  test('US-50 CA-1 : le module courant est le premier, dans l’ordre, qui a encore la place d’un mot', () async {
    await DepotCours(base)
        .enregistrerReglages(coursId, (await DepotCours(base).lire(coursId)).copie(plafondChoisi: () => 5));
    final semaine2 = await modules.creer(coursId: coursId, nom: 'Semaine 2');
    expect((await mots.moduleCourant(coursId))?.id, semaine1.id);
    await mots.ajouter(semaine1.id, 'thorough');
    expect((await mots.moduleCourant(coursId))?.id, semaine2.id);
  });

  test('US-50 CA-1 : un module généré, qui attend la vérification, ne reçoit pas de mot', () async {
    final genere = await creerModuleGenere(base, coursId, 'Semaine 0');
    expect((await mots.moduleCourant(coursId))?.id, isNot(genere));
    await expectLater(mots.ajouter(genere, 'bank'), throwsA(isA<ModuleFige>()));
  });

  test('US-50 CA-6 : le module suivant, s’il a de la place, sinon le nom du module à créer', () async {
    await DepotCours(base)
        .enregistrerReglages(coursId, (await DepotCours(base).lire(coursId)).copie(plafondChoisi: () => 5));
    expect((await mots.suivant(semaine1.id)).module, isNull);
    expect((await mots.suivant(semaine1.id)).nom, 'Semaine 2');
    final semaine2 = await modules.creer(coursId: coursId, nom: 'Semaine 2');
    expect((await mots.suivant(semaine1.id)).module?.id, semaine2.id);
    await mots.ajouter(semaine2.id, 'bank');
    expect((await mots.suivant(semaine1.id)).module, isNull, reason: 'Semaine 2 est pleine');
    expect((await mots.suivant(semaine1.id)).nom, 'Semaine 3', reason: 'Semaine 2 est déjà pris');
  });

  test('US-50 CA-6 : le nom du module suivant prend le numéro suivant, ou « 2 » sans numéro', () {
    expect(nomSuivant('Semaine 2'), 'Semaine 3');
    expect(nomSuivant('Vocabulaire'), 'Vocabulaire 2');
    expect(nomSuivant('Lot 9'), 'Lot 10');
  });

  test('US-50 CA-6 : créer le module suivant le met à la fin du cours', () async {
    final cree = await mots.creerSuivant(semaine1.id);
    expect(cree.nom, 'Semaine 2');
    expect((await modules.lister(coursId)).map((m) => m.nom), ['Semaine 1', 'Semaine 2']);
  });
}
