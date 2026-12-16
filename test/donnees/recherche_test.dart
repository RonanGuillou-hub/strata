// US-85 : chercher un mot dans toutes les cartes acceptées (DepotRecherche). Base en mémoire sur le PC.
// Chaque module d'essai a trois cartes : un QCM (« À quel moment faut-il faire le train/test split ? », réponse
// « Avant toute transformation », éclaircissement sur pandas), puis « Question 2 ? » et « Question 3 ? ».
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/donnees/recherche.dart';

import '../aides/module_genere.dart';

void main() {
  sqfliteFfiInit();
  late Database base;
  late DepotVerification verification;

  /// Un module généré dont toutes les cartes sont acceptées.
  Future<int> moduleAccepte(int cours, String nom) async {
    final id = await creerModuleGenere(base, cours, nom);
    for (final c in await verification.cartes(id)) {
      await verification.accepter(c.id);
    }
    return id;
  }

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    verification = DepotVerification(base);
  });
  tearDown(() => base.close());

  test('US-85 CA-2 : le mot est cherché dans la question, la réponse et l’éclaircissement', () async {
    final cours = (await DepotCours(base).creer(nom: 'Python')).id;
    await moduleAccepte(cours, 'Preprocessing');
    final depot = DepotRecherche(base);

    CarteTrouvee seule(List<CoursTrouve> r) => r.single.modules.single.cartes.single;
    expect(seule(await depot.chercher('moment')).champ, ChampTrouve.question);
    expect(seule(await depot.chercher('transformation')).champ, ChampTrouve.reponse);
    expect(seule(await depot.chercher('pandas')).champ, ChampTrouve.eclaircissement);
  });

  test('US-85 CA-2 : sans tenir compte des majuscules ni des accents', () async {
    final cours = (await DepotCours(base).creer(nom: 'Python')).id;
    await moduleAccepte(cours, 'Preprocessing');
    final depot = DepotRecherche(base);

    expect((await depot.chercher('PANDAS')).single.modules.single.cartes, hasLength(1));
    // « reponse » trouve « Réponse 2 » et « Réponse 3 » ; « éclaircissement » trouve « Eclaircissement » et l'inverse.
    expect((await depot.chercher('reponse')).single.modules.single.cartes, hasLength(2));
    expect(
      (await depot.chercher('ÉCLAIRCISSEMENT')).single.modules.single.cartes.single.champ,
      ChampTrouve.eclaircissement,
    );
    // L'apostrophe droite trouve l'apostrophe typographique.
    expect(sansAccents('L’erreur Été'), "l'erreur ete");
  });

  test('US-85 CA-2 : seulement les cartes acceptées', () async {
    final cours = (await DepotCours(base).creer(nom: 'Python')).id;
    final module = await creerModuleGenere(base, cours, 'Preprocessing');
    final cartes = await verification.cartes(module);
    await verification.accepter(cartes[0].id);
    await verification.rejeter(cartes[1].id, 'en_double');
    // La troisième reste à vérifier.
    final depot = DepotRecherche(base);

    expect(await depot.chercher('reponse'), isEmpty);
    expect(await depot.chercher('split'), hasLength(1));
  });

  test('US-85 CA-2 : rien n’est cherché avant deux lettres', () async {
    final cours = (await DepotCours(base).creer(nom: 'Python')).id;
    await moduleAccepte(cours, 'Preprocessing');
    final depot = DepotRecherche(base);

    expect(await depot.chercher(''), isEmpty);
    expect(await depot.chercher(' a '), isEmpty);
    expect(await depot.chercher('  sp '), hasLength(1));
  });

  test('US-85 CA-3 : groupés par cours, puis par module, dans l’ordre de l’onglet Cours', () async {
    final python = (await DepotCours(base).creer(nom: 'Python')).id;
    final sql = (await DepotCours(base).creer(nom: 'SQL')).id;
    await moduleAccepte(sql, 'Jointures');
    await moduleAccepte(python, 'Preprocessing');
    await moduleAccepte(python, 'Numpy');
    final r = await DepotRecherche(base).chercher('question');

    expect([for (final c in r) c.nom], ['Python', 'SQL']);
    expect([for (final m in r.first.modules) m.nom], ['Preprocessing', 'Numpy']);
    expect(r.first.nbCartes, 4);
    expect(r.first.modules.first.cartes.map((c) => c.question), ['Question 2 ?', 'Question 3 ?']);
    expect(r.first.langue, isFalse);
  });

  test('US-85 CA-3 : un extrait autour du mot quand il n’est que dans la réponse ou l’éclaircissement', () async {
    final cours = (await DepotCours(base).creer(nom: 'Python')).id;
    await moduleAccepte(cours, 'Preprocessing');
    final depot = DepotRecherche(base);

    final dansQuestion = (await depot.chercher('moment')).single.modules.single.cartes.single;
    expect(dansQuestion.extrait, isNull);
    final dansReponse = (await depot.chercher('transformation')).single.modules.single.cartes.single;
    expect(dansReponse.extrait, 'Avant toute transformation');
    expect(dansReponse.question, 'À quel moment faut-il faire le train/test split ?');
    final dansEclaircissement = (await depot.chercher('exemple')).single.modules.single.cartes.single;
    // Les balises du bloc de code et les retours à la ligne n'entrent pas dans l'extrait.
    expect(dansEclaircissement.extrait, 'En savoir plus : un exemple. train_test_split(X, Y, random_state=0)');
  });

  test('US-85 CA-3 : un long texte est coupé autour du mot, aux espaces', () {
    final texte = '${List.filled(30, 'avant').join(' ')} le mot cherché ${List.filled(30, 'apres').join(' ')}';
    final e = extraitAutour(texte, 'cherche');
    expect(e, startsWith('… '));
    expect(e, endsWith(' …'));
    expect(e, contains('le mot cherché'));
    expect(e.length, lessThan(130));
    // Coupé aux espaces : pas de mot tronqué au début ni à la fin.
    expect(e.substring(2).split(' ').first, 'avant');
    expect(e.substring(0, e.length - 2).split(' ').last, 'apres');
  });

  test('US-85 CA-3 : les occurrences du mot, pour le mettre en gras', () {
    expect(occurrences('Régression et regression', 'REGRESSION'), [(0, 10), (14, 24)]);
    expect(occurrences('rien', 'mot'), isEmpty);
  });

  test('US-85 CA-5 : aucun résultat', () async {
    final cours = (await DepotCours(base).creer(nom: 'Python')).id;
    await moduleAccepte(cours, 'Preprocessing');
    expect(await DepotRecherche(base).chercher('hétéroscédasticité'), isEmpty);
  });
}
