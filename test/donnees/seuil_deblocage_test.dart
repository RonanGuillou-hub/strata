// US-61 : le seuil de déblocage et les cartes par module de chaque cours, côté données. Base en mémoire sur le PC.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/regles/prochain_cap.dart';
import 'package:strata/regles/repetition_espacee.dart' show RepetitionEspacee;

import '../aides/cours_revisable.dart';

final maintenant = DateTime(2026, 12, 9, 8);

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotCours depot;
  late DepotSeances seances;
  late DepotModules modules;
  late int cours;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    depot = DepotCours(base);
    seances = DepotSeances(base, horloge: () => maintenant, fsrs: RepetitionEspacee(flou: false));
    modules = DepotModules(base, horloge: () => maintenant);
    cours = (await depot.creer(nom: 'Machine learning')).id;
  });
  tearDown(() => base.close());

  /// Les cartes du module : le QCM (poids 2), puis deux questions ouvertes (poids 1).
  Future<List<int>> cartesDe(int module) async => [
    for (final l in await base.query('carte', where: 'module_id = ?', whereArgs: [module], orderBy: 'carte_id'))
      l['carte_id']! as int,
  ];

  /// La carte est vue et retenue durablement (prochaine révision dans 30 jours).
  Future<void> memoriser(int carte) => base.update(
    'carte',
    {
      'etat_memorisation': 'revision',
      'date_revision': maintenant.subtract(const Duration(days: 1)).toUtc().toIso8601String(),
      'date_echeance': maintenant.add(const Duration(days: 30)).toUtc().toIso8601String(),
      'stabilite': 30.0,
      'difficulte': 5.0,
    },
    where: 'carte_id = ?',
    whereArgs: [carte],
  );

  Future<String> etat(int module) async =>
      (await base.query('module', where: 'module_id = ?', whereArgs: [module])).single['etat_progression']! as String;

  Future<Cours> regler({int? seuil, int? plafond}) async {
    final c = await depot.lire(cours);
    return depot.enregistrerReglages(
      cours,
      c.copie(seuilChoisi: seuil == null ? null : () => seuil, plafondChoisi: plafond == null ? null : () => plafond),
    );
  }

  test('US-61 CA-2 : 50 % pour un cours de ressources, dès ses cartes pour un cours de langue, sauf choix', () async {
    expect((await depot.lire(cours)).seuilDeblocageDuCours, 50);
    final langue = await depot.reglerLangueApprise(cours, 'en');
    expect(langue.seuilDeblocageDuCours, 0, reason: 'le type change le seuil tant qu’il n’est pas choisi');
    expect((await regler(seuil: 30)).seuilDeblocageDuCours, 30);
    expect((await depot.reglerLangueApprise(cours, null)).seuilDeblocageDuCours, 30, reason: 'choisi à la main');
  });

  test('US-97 CA-9 : 100 cartes pour un module de mots ; des documents suivent le cours, sinon Paramètres', () async {
    await DepotParametres(base).reglerPlafond(40);
    final id = await creerModuleValide(base, cours, 'Preprocessing');
    expect(await plafondDuModule(base, id), 40);
    await depot.reglerLangueApprise(cours, 'en');
    expect(await plafondDuModule(base, id), 100);
    final fiche = (await DepotModules(base).creer(coursId: cours, nom: 'Fiche', documents: true)).id;
    expect(await plafondDuModule(base, fiche), 40, reason: 'la valeur de Paramètres, cours de langue compris');
    await regler(plafond: 25);
    expect(await plafondDuModule(base, fiche), 25);
    expect(await plafondDuModule(base, id), 100, reason: 'un module de mots n’a pas de réglage');
  });

  test('US-61 CA-3 : un seuil baissé débloque aussitôt, au journal ; un seuil monté ne rebloque pas', () async {
    final premier = await creerModuleValide(base, cours, 'Preprocessing');
    final suivant = await creerModuleValide(base, cours, 'Linear regressions');
    final [_, ouverte, _] = await cartesDe(premier);
    await memoriser(ouverte); // 1 sur 4 : 25 %
    await seances.commencer(cours, await seances.serieDuJour(cours));
    await ajusterDeblocage(base, cours, quand: maintenant);
    expect(await etat(suivant), 'bloque');
    await regler(seuil: 30);
    expect(await etat(suivant), 'bloque', reason: '25 % n’atteint pas 30 %');
    await regler(seuil: 0);
    expect(await etat(suivant), 'debloque', reason: 'dès ses cartes acceptées');
    final journal = await base.query('changement_etat', where: 'module_id = ?', whereArgs: [suivant]);
    expect(journal.single['nouvel_etat'], 'debloque');
    await regler(seuil: 70);
    expect(await etat(suivant), 'debloque', reason: 'le déblocage est définitif');
  });

  test('US-61 CA-3 : dès ses cartes acceptées, avant toute séance, chaque module suit le précédent', () async {
    await depot.reglerLangueApprise(cours, 'en');
    final premier = await creerModuleValide(base, cours, 'Semaine 1');
    final deuxieme = await creerModuleValide(base, cours, 'Semaine 2');
    final troisieme = await modules.creer(coursId: cours, nom: 'Semaine 3');
    expect(await etat(premier), 'debloque');
    expect(await etat(deuxieme), 'debloque');
    expect(await etat(troisieme.id), 'bloque', reason: 'en préparation : sauté (US-80 CA-3)');
    final quatrieme = await creerModuleValide(base, cours, 'Semaine 4');
    expect(await etat(quatrieme), 'debloque', reason: 'Semaine 2 est débloquée et a des cartes acceptées');
  });

  test('US-61 CA-4 : le prochain cap vise le seuil du cours ; dès ses cartes, pas de cap de déblocage', () async {
    final premier = await creerModuleValide(base, cours, 'Preprocessing');
    await creerModuleValide(base, cours, 'Linear regressions');
    final [_, ouverte, _] = await cartesDe(premier);
    await memoriser(ouverte); // 25 %
    await seances.commencer(cours, await seances.serieDuJour(cours));
    await regler(seuil: 30);
    var cap = prochainCap([await modules.lister(cours)])!;
    expect((cap.seuil, cap.deblocage, cap.reste), (30, true, 'encore 5 points pour débloquer le suivant'));
    final liste = await modules.lister(cours);
    expect(liste.first.seuilDeblocage, 30);
    await base.update('module', {'choix_manuel': 'bloque', 'etat_progression': 'bloque'}, where: 'rang = 2');
    await regler(seuil: 0);
    cap = prochainCap([await modules.lister(cours)])!;
    expect((cap.seuil, cap.deblocage), (80, false), reason: 'suivant bloqué à la main : on vise la maîtrise');
  });
}
