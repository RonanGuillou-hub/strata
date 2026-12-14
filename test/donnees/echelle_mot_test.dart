// US-59 : réviser un mot échelon par échelon, une seule carte active à la fois. Base en mémoire.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/depot_parametres.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/donnees/echelle_mot.dart' show Echelon, RythmeMots;

import '../aides/cours_revisable.dart';

void main() {
  sqfliteFfiInit();
  final maintenant = DateTime(2026, 12, 10, 9);
  late Database base;
  late DepotVerification verification;
  late DepotSeances seances;
  late int coursId;
  late int module;
  late List<int> autres;

  setUp(() async {
    base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: inMemoryDatabasePath);
    verification = DepotVerification(base);
    seances = DepotSeances(base, horloge: () => maintenant);
    final depot = DepotCours(base);
    coursId = (await depot.reglerLangueApprise((await depot.creer(nom: 'Anglais')).id, 'en')).id;
    module = await creerModuleValide(base, coursId, 'Semaine 1');
    autres = [for (final c in await verification.cartes(module)) c.id];
  });
  tearDown(() => base.close());

  /// Les cartes d'un mot, dans l'ordre des [types], pas encore vérifiées ; rend leurs identifiants par type.
  Future<Map<String, int>> genererMot(String mot, List<String> types) async {
    final m = await DepotMots(base).ajouter(module, mot);
    final depot = DepotGenerations(base);
    final g = await depot.commencer(moduleId: module, serviceIa: 'claude', sujet: 'mot');
    await depot.terminer(
      g,
      serviceIa: 'claude-sonnet-5-5',
      cartes: [
        for (final type in types)
          CarteGeneree(
            motId: m.id,
            type: type,
            question: '$mot $type ?',
            reponse: 'r',
            palier: 'simple',
            propositions: null,
            eclaircissement: 'e',
          ),
      ],
    );
    final lignes = await base.query('carte', where: 'ressource_id = ?', whereArgs: [m.id], orderBy: 'carte_id');
    return {for (final (i, l) in lignes.indexed) types[i]: l['carte_id']! as int};
  }

  Future<Map<String, int>> motAccepte(String mot, List<String> types) async {
    final ids = await genererMot(mot, types);
    for (final id in ids.values) {
      await verification.accepter(id);
    }
    return ids;
  }

  /// La carte [id] révisée il y a [depuis] jours, à revoir [intervalle] jours après.
  Future<void> reviser(int id, {required int depuis, required int intervalle}) async {
    final le = maintenant.subtract(Duration(days: depuis));
    await base.update(
      'carte',
      {
        'etat_memorisation': 'revision',
        'date_revision': le.toUtc().toIso8601String(),
        'date_echeance': le.add(Duration(days: intervalle)).toUtc().toIso8601String(),
        'stabilite': intervalle.toDouble(),
        'difficulte': 5.0,
      },
      where: 'carte_id = ?',
      whereArgs: [id],
    );
  }

  Future<List<int>> serie() async => (await seances.serieDuJour(coursId)).ids;

  test('US-59 CA-1 : une seule carte d’un mot dans la série, la première de l’échelle', () async {
    final c = await motAccepte('bank', ['definition', 'sens', 'reconnaissance']);
    // Le mot, ajouté après les cartes du module, passe devant elles (US-81 CA-4).
    expect(await serie(), [c['reconnaissance'], ...autres]);
    expect((await seances.serieDePlus(coursId)).ids, [c['reconnaissance'], ...autres]);
  });

  test(
    'US-59 CA-1 : sans reconnaissance, le premier échelon est le premier type du mot ; chaque mot a son échelle',
    () async {
      final a = await motAccepte('bank', ['sens', 'definition']);
      final b = await motAccepte('wear', ['definition', 'formes']);
      expect(await serie(), [b['definition'], a['sens'], ...autres], reason: 'le plus récent d’abord (US-81 CA-4)');
    },
  );

  test(
    'US-59 CA-1 : une carte déjà vue d’un échelon suivant attend aussi, et ne compte pas dans la prochaine révision',
    () async {
      final c = await motAccepte('bank', ['reconnaissance', 'sens']);
      for (final id in autres) {
        await base.delete('carte', where: 'carte_id = ?', whereArgs: [id]);
      }
      await reviser(c['reconnaissance']!, depuis: 1, intervalle: 5);
      await reviser(c['sens']!, depuis: 5, intervalle: 3);
      expect(await serie(), isEmpty);
      expect((await seances.prochaineRevision(coursId))!.jour, DateTime(2026, 12, 14));
    },
  );

  test('US-59 CA-2 : à 7 jours, l’échelon suivant devient actif, la carte acquise n’est plus proposée', () async {
    final c = await motAccepte('bank', ['reconnaissance', 'sens']);
    await reviser(c['reconnaissance']!, depuis: 6, intervalle: 6);
    expect(await serie(), [c['reconnaissance'], ...autres], reason: '6 jours : pas encore solide');
    await reviser(c['reconnaissance']!, depuis: 30, intervalle: 7);
    expect(await serie(), [c['sens'], ...autres], reason: 'acquise, même échue');
    final retention = (await retentionsDe(base, coursId))[module]!;
    expect((retention.cartes, retention.retenues), (5, 1));
  });

  test('US-59 CA-2 : l’échelon suivant n’arrive pas le jour où la carte est acquise', () async {
    final c = await motAccepte('bank', ['reconnaissance', 'sens']);
    await reviser(c['reconnaissance']!, depuis: 0, intervalle: 25);
    expect(await serie(), autres);
    expect((await seances.serieDePlus(coursId)).ids, autres);
  });

  test('US-59 CA-2 : le rythme des Paramètres vaut pour tous les cours, celui du cours l’emporte', () async {
    final c = await motAccepte('bank', ['reconnaissance', 'sens']);
    final parametres = DepotParametres(base);
    expect(await parametres.rythmeMots(), RythmeMots.normal);
    await reviser(c['reconnaissance']!, depuis: 3, intervalle: 2);
    expect(await serie(), [c['reconnaissance'], ...autres], reason: 'normal : 7 jours');
    await parametres.reglerRythmeMots(RythmeMots.rapide);
    expect(await serie(), [c['sens'], ...autres], reason: 'rapide : 2 jours, une seule bonne réponse');
    final depot = DepotCours(base);
    final cours = await depot.lire(coursId);
    expect(cours.rythmeMots, isNull);
    await depot.enregistrerReglages(coursId, cours.copie(rythmeMots: () => RythmeMots.approfondi));
    expect((await depot.lire(coursId)).rythmeMots, RythmeMots.approfondi);
    await reviser(c['reconnaissance']!, depuis: 20, intervalle: 20);
    expect(await serie(), [c['reconnaissance'], ...autres], reason: 'approfondi : 21 jours');
    await depot.enregistrerReglages(coursId, cours.copie(rythmeMots: () => null));
    expect(await serie(), [c['sens'], ...autres], reason: 'de nouveau celui des Paramètres');
  });

  test('US-59 CA-2 : la dernière carte de l’échelle continue de revenir', () async {
    final c = await motAccepte('bank', ['reconnaissance', 'sens']);
    await reviser(c['reconnaissance']!, depuis: 60, intervalle: 25);
    await reviser(c['sens']!, depuis: 30, intervalle: 30);
    expect(await serie(), [c['sens'], ...autres]);
    final cartes = await verification.cartes(module);
    CarteAVerifier de(String type) => cartes.firstWhere((x) => x.id == c[type]);
    expect((de('reconnaissance').retenue, de('sens').retenue), (true, true), reason: 'acquise ; 30 jours');
    expect((de('reconnaissance').echelon!.acquise, de('sens').echelon!.acquise), (true, false));
  });

  test('US-59 CA-3 : chaque carte d’un mot connaît son échelon ; une autre carte n’en a pas', () async {
    final c = await motAccepte('bank', ['definition', 'reconnaissance', 'sens']);
    final cartes = await verification.cartes(module);
    for (final (type, rang) in [('reconnaissance', 1), ('sens', 2), ('definition', 3)]) {
      final e = cartes.firstWhere((x) => x.id == c[type]).echelon!;
      expect((e.rang, e.total, e.acquise), (rang, 3, false), reason: type);
    }
    expect(cartes.firstWhere((x) => x.id == autres.first).echelon, isNull);
  });

  test('US-59 CA-4 : l’échelle saute une carte rejetée', () async {
    final c = await genererMot('bank', ['reconnaissance', 'sens', 'definition']);
    await verification.rejeter(c['reconnaissance']!, 'fausse');
    await verification.accepter(c['sens']!);
    await verification.accepter(c['definition']!);
    expect(await serie(), [c['sens'], ...autres]);
    final cartes = await verification.cartes(module);
    expect(cartes.firstWhere((x) => x.id == c['reconnaissance']).echelon, isNull);
    final e = cartes.firstWhere((x) => x.id == c['sens']).echelon!;
    expect((e.rang, e.total), (1, 2));
  });

  test('US-09 CA-1 : une carte est « retenue » à 21 jours, comme sur la fiche du module', () async {
    await reviser(autres[0], depuis: 30, intervalle: 21);
    await reviser(autres[1], depuis: 30, intervalle: 20);
    final cartes = await verification.cartes(module);
    expect([for (final c in cartes) c.retenue], [true, false, false]);
    expect((await retentionsDe(base, coursId))[module]!.retenues, 1);
  });

  test('US-59 CA-5 : les cartes d’une même ressource qui n’est pas un mot sont toutes actives', () async {
    expect(await serie(), autres);
    expect([for (final c in await verification.cartes(module)) c.echelon], everyElement(isNull));
  });

  group('US-74 : après la reconnaissance, les autres cartes du mot sans ordre', () {
    test('US-74 CA-1 : tant que la reconnaissance n’est pas passée, les autres cartes attendent', () async {
      final c = await motAccepte('bank', ['reconnaissance', 'sens', 'definition']);
      await reviser(c['reconnaissance']!, depuis: 3, intervalle: 3);
      final cartes = await verification.cartes(module);
      Echelon de(String type) => cartes.firstWhere((x) => x.id == c[type]).echelon!;
      expect((de('reconnaissance').active, de('reconnaissance').enAttente), (true, false));
      for (final type in ['sens', 'definition']) {
        expect((de(type).active, de(type).enAttente), (false, true), reason: type);
      }
    });

    test('US-74 CA-2 : la reconnaissance passée, toutes les autres cartes deviennent actives ensemble', () async {
      final c = await motAccepte('bank', ['reconnaissance', 'sens', 'definition', 'phrase_a_reconstruire']);
      await reviser(c['reconnaissance']!, depuis: 10, intervalle: 7);
      final cartes = await verification.cartes(module);
      Echelon de(String type) => cartes.firstWhere((x) => x.id == c[type]).echelon!;
      expect(de('reconnaissance').acquise, isTrue);
      for (final type in ['sens', 'definition', 'phrase_a_reconstruire']) {
        expect((de(type).active, de(type).enAttente), (true, false), reason: type);
      }
    });

    test(
      'US-74 CA-3 : une seule carte du mot dans la série : une nouvelle tirée au hasard, la même toute la journée',
      () async {
        final c = await motAccepte('bank', ['reconnaissance', 'sens', 'definition', 'phrase_a_reconstruire']);
        await reviser(c['reconnaissance']!, depuis: 10, intervalle: 7);
        final duMot = {c['sens'], c['definition'], c['phrase_a_reconstruire']};
        final ids = await serie();
        expect(ids.where(duMot.contains), hasLength(1));
        expect(await serie(), ids, reason: 'le tirage ne change pas dans la journée');
        expect((await seances.serieDePlus(coursId)).ids.where(duMot.contains), hasLength(1));
      },
    );

    test(
      'US-74 CA-3 : une carte à revoir du mot passe avant ses cartes nouvelles, la plus en retard d’abord',
      () async {
        final c = await motAccepte('bank', ['reconnaissance', 'sens', 'definition', 'phrase_a_reconstruire']);
        await reviser(c['reconnaissance']!, depuis: 10, intervalle: 7);
        await reviser(c['sens']!, depuis: 3, intervalle: 2);
        await reviser(c['definition']!, depuis: 4, intervalle: 2);
        final ids = await serie();
        expect(ids.where({c['sens'], c['definition'], c['phrase_a_reconstruire']}.contains), [c['definition']]);
      },
    );

    test('US-74 CA-4 : une carte passée est acquise ; la dernière non acquise du mot continue de revenir', () async {
      final c = await motAccepte('bank', ['reconnaissance', 'sens', 'definition']);
      await reviser(c['reconnaissance']!, depuis: 40, intervalle: 7);
      await reviser(c['sens']!, depuis: 20, intervalle: 10);
      await reviser(c['definition']!, depuis: 1, intervalle: 3);
      var cartes = await verification.cartes(module);
      Echelon de(String type) => cartes.firstWhere((x) => x.id == c[type]).echelon!;
      expect((de('sens').acquise, de('definition').active), (true, true));
      await reviser(c['definition']!, depuis: 20, intervalle: 15);
      cartes = await verification.cartes(module);
      expect((de('sens').acquise, de('definition').acquise, de('definition').active), (true, false, true));
      expect(await serie(), [c['definition'], ...autres]);
    });
  });
}
