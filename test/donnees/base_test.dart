// T-04 : base de données SQLite (DT-11, DT-15). Tests lancés sur le PC grâce à sqflite_common_ffi.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/configuration.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/consignes.dart';

/// Dictionnaire des données du cahier des charges (partie 6), exporté par iFastLearn/outils/export_donnees.py.
final dictionnaire =
    (jsonDecode(File('docs/donnees.json').readAsStringSync()) as Map<String, dynamic>)['tables'] as List<dynamic>;

/// Type SQLite attendu pour chaque nature de champ du dictionnaire.
String typeAttendu(String nature) {
  if (nature.startsWith('Identifiant') || nature == 'Entier' || nature == 'Booléen') return 'INTEGER';
  if (nature == 'Réel') return 'REAL';
  return 'TEXT'; // texte, listes, code de langue, dates (DT-10 : texte ISO 8601)
}

void main() {
  sqfliteFfiInit();
  late Directory dossier;
  late String chemin;

  setUp(() {
    dossier = Directory.systemTemp.createTempSync('strata_base_');
    chemin = p.join(dossier.path, 'strata.db');
  });
  tearDown(() => dossier.deleteSync(recursive: true));

  Future<Database> ouvrir({int version = versionSchema, Map<int, List<String>>? migrations}) =>
      ouvrirBase(fabrique: databaseFactoryFfi, chemin: chemin, version: version, migrations: migrations);

  test('T-04 CA-1 : la base neuve a les 15 tables du dictionnaire, avec leurs champs, types et obligations', () async {
    final base = await ouvrir();
    final tables = (await base.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name != 'android_metadata'",
    )).map((t) => t['name']).toSet();
    expect(tables, dictionnaire.map((t) => t['nom']).toSet());
    expect(tables, hasLength(15));

    for (final table in dictionnaire) {
      final colonnes = {for (final c in await base.rawQuery('PRAGMA table_info(${table['nom']})')) c['name']: c};
      final champs = (table['champs'] as List).cast<Map<String, dynamic>>();
      expect(colonnes.keys.toSet(), champs.map((c) => c['nom']).toSet(), reason: 'champs de ${table['nom']}');
      for (final champ in champs) {
        final colonne = colonnes[champ['nom']]!;
        final lieu = '${table['nom']}.${champ['nom']}';
        expect(colonne['type'], typeAttendu(champ['nature'] as String), reason: 'type de $lieu');
        final estCle = champ['nom'] == '${table['nom']}_id';
        expect(colonne['pk'], estCle ? 1 : 0, reason: 'clé primaire de $lieu');
        if (!estCle) {
          expect(colonne['notnull'], champ['obligatoire'] == true ? 1 : 0, reason: 'obligation de $lieu');
        }
      }
    }
    await base.close();
  });

  test('T-04 CA-1 : chaque identifiant externe désigne la clé de la table visée', () async {
    final base = await ouvrir();
    for (final table in dictionnaire) {
      final liens = {
        for (final l in await base.rawQuery('PRAGMA foreign_key_list(${table['nom']})'))
          l['from']: '${l['table']}.${l['to']}',
      };
      final attendus = {
        for (final c in (table['champs'] as List).cast<Map<String, dynamic>>().where((c) => c.containsKey('reference')))
          c['nom']: '${c['reference']}.${c['reference']}_id',
      };
      expect(liens, attendus, reason: 'identifiants externes de ${table['nom']}');
    }
    await base.close();
  });

  test('T-04 CA-1 : la base refuse un identifiant externe qui ne désigne rien et une valeur hors liste', () async {
    final base = await ouvrir();
    await expectLater(
      base.insert('module', {'cours_id': 999, 'nom': 'Orphelin', 'rang': 1}),
      throwsA(isA<DatabaseException>()),
    );
    final cours = await base.insert('cours', {'nom': 'Cours'});
    await expectLater(
      base.insert('module', {'cours_id': cours, 'nom': 'M1', 'rang': 1, 'etat_progression': 'inconnu'}),
      throwsA(isA<DatabaseException>()),
    );
    await base.close();
  });

  test('T-04 CA-2 : date_creation est remplie automatiquement, en temps universel (DT-10)', () async {
    final base = await ouvrir();
    final avant = DateTime.now().millisecondsSinceEpoch;
    final id = await base.insert('cours', {'nom': 'Machine learning'});
    final ligne = (await base.query('cours', where: 'cours_id = ?', whereArgs: [id])).single;
    final apres = DateTime.now().millisecondsSinceEpoch;
    final creation = DateTime.parse(ligne['date_creation'] as String);
    expect(creation.isUtc, isTrue);
    // Bornes lues juste avant et juste après, à la milliseconde, comme SQLite : sans marge (T-18 CA-1).
    expect(creation.millisecondsSinceEpoch, inInclusiveRange(avant, apres));
    expect(ligne['date_modification'], ligne['date_creation']);
    expect(ligne['archive'], 0);

    // Toutes les tables : date_creation (et date_modification si elle existe) ont une valeur par défaut.
    for (final table in dictionnaire) {
      for (final c in await base.rawQuery('PRAGMA table_info(${table['nom']})')) {
        if (c['name'] == 'date_creation' || c['name'] == 'date_modification') {
          expect(c['dflt_value'], isNotNull, reason: '${table['nom']}.${c['name']}');
        }
      }
    }
    await base.close();
  });

  test('T-04 CA-3 : les tables de référence et les paramètres ont leurs valeurs de départ', () async {
    final base = await ouvrir();
    List<Object?> codes(List<Map<String, Object?>> lignes) => lignes.map((l) => l['code']).toList();

    final types = await base.query('type_ressource', orderBy: 'code');
    expect(
      codes(types),
      ['markdown', 'mot', 'notebook', 'pdf', 'photos', 'sujet'],
      reason: 'Markdown depuis la version 8 (US-37), mot depuis la 12 (T-17), sujet depuis la 26 (US-56), photos depuis la 41 (US-82)',
    );
    expect(
      types.every((t) => t['structure'] == ({'mot', 'sujet'}.contains(t['code']) ? 0 : 1)),
      isTrue,
      reason: 'ni un mot ni un sujet n’ont de sections',
    );

    final cartes = await base.query('type_carte', orderBy: 'code');
    expect(cartes.map((c) => [c['code'], c['juge_par'], c['poids']]), [
      ['definition', 'apprenant', 1],
      ['dictee', 'application', 2],
      ['formes', 'apprenant', 1],
      ['lecture', 'application', 2],
      ['phrase_a_completer', 'application', 2],
      ['phrase_a_reconstruire', 'application', 2],
      ['phrase_a_trous', 'application', 2],
      ['qcm', 'application', 2],
      ['question_ouverte', 'apprenant', 1],
      ['reconnaissance', 'apprenant', 1],
      ['regle', 'apprenant', 1],
      ['sens', 'application', 2],
    ]);

    final motifs = await base.query('motif_rejet', orderBy: 'code');
    expect(codes(motifs), ['en_double', 'fausse', 'hors_sujet', 'mal_formulee']);
    expect(
      motifs.every((m) => (m['definition'] as String).isNotEmpty && (m['regle_consigne'] as String).isNotEmpty),
      isTrue,
    );

    final parametres = await base.query('parametres');
    expect(parametres, hasLength(1));
    expect(parametres.single['plafond_cartes'], 30);
    expect(parametres.single['cle_verifiee'], 0);
    await base.close();
  });

  test('T-04 CA-3 : le plafond de cartes de départ et ses bornes viennent de la configuration (RG-44)', () async {
    final base = await ouvrir();
    expect((await base.query('parametres')).single['plafond_cartes'], plafondCartesDepart);
    for (final hors in [plafondCartesMin - 1, plafondCartesMax + 1]) {
      await expectLater(
        base.update('parametres', {'plafond_cartes': hors}),
        throwsA(isA<DatabaseException>()),
        reason: 'plafond $hors',
      );
    }
    for (final borne in [plafondCartesMin, plafondCartesMax]) {
      expect(await base.update('parametres', {'plafond_cartes': borne}), 1);
    }
    await base.close();
  });

  test('T-04 CA-4 : une nouvelle version du schéma met la base à jour sans perte de données', () async {
    final v1 = await ouvrir(version: 1, migrations: const {});
    final cours = await v1.insert('cours', {'nom': 'Cours existant'});
    await v1.insert('module', {'cours_id': cours, 'nom': 'Module 1', 'rang': 1});
    await v1.close();

    final v2 = await ouvrir(
      version: 2,
      migrations: {
        2: ["ALTER TABLE cours ADD COLUMN couleur TEXT NOT NULL DEFAULT 'marine'"],
      },
    );
    expect(await v2.getVersion(), 2);
    final ligne = (await v2.query('cours')).single;
    expect(ligne['nom'], 'Cours existant');
    expect(ligne['couleur'], 'marine');
    expect(await v2.query('module'), hasLength(1));
    expect(await v2.query('motif_rejet'), hasLength(4));
    await v2.close();
  });

  test('T-04 CA-4 : une base redescendue par une version plus ancienne de l’application se remet à jour', () async {
    // Cas du Galaxy, 6/12 : la 1.0.0 (4), en schéma 9, réinstallée par App Tester, a ouvert une base en version 10 ;
    // sqflite a noté la version 9 sans retirer les colonnes de la 10, que la mise à jour suivante voulait rajouter.
    final recente = await ouvrir();
    await recente.insert('cours', {'nom': 'Certification'});
    await recente.setVersion(9);
    await recente.close();
    final remise = await ouvrir();
    expect(await remise.getVersion(), versionSchema);
    expect((await remise.query('cours')).single['nom'], 'Certification');
    await remise.close();
  });

  test(
    'T-04 CA-4 : une version plus ancienne de l’application refuse une base plus récente, sans la toucher',
    () async {
      final recente = await ouvrir();
      await recente.close();
      await expectLater(ouvrir(version: versionSchema - 1), throwsA(isA<BasePlusRecente>()));
      final relue = await ouvrir();
      expect(await relue.getVersion(), versionSchema, reason: 'la version notée ne redescend pas');
      await relue.close();
    },
  );

  test('T-04 CA-4 : une base neuve passe par toutes les mises à jour du schéma', () async {
    final base = await ouvrir(
      version: 2,
      migrations: {
        2: ["ALTER TABLE cours ADD COLUMN couleur TEXT NOT NULL DEFAULT 'marine'"],
      },
    );
    expect(await base.getVersion(), 2);
    final colonnes = (await base.rawQuery('PRAGMA table_info(cours)')).map((c) => c['name']);
    expect(colonnes, contains('couleur'));
    await base.close();
  });

  test(
    'US-05 CA-3 : une base version 2 remplie passe en version 3 sans rien perdre, avec les colonnes des cartes',
    () async {
      final v2 = await ouvrir(version: 2);
      final cours = await v2.insert('cours', {'nom': 'Python'});
      final module = await v2.insert('module', {'cours_id': cours, 'nom': 'Preprocessing', 'rang': 1});
      final ressource = await v2.insert('ressource', {
        'module_id': module,
        'type_ressource_id': 1,
        'titre': 'cours.pdf',
        'contenu': 'Le cours',
      });
      await v2.insert('section', {'ressource_id': ressource, 'rang': 1, 'contenu': 'Section'});
      await v2.close();

      final v3 = await ouvrir(version: 3);
      expect(await v3.getVersion(), 3);
      expect((await v3.query('cours')).single['nom'], 'Python');
      expect((await v3.query('module')).single['nom'], 'Preprocessing');
      expect(await v3.query('section'), hasLength(1));
      final colonnes = (await v3.rawQuery('PRAGMA table_info(carte)')).map((c) => c['name']);
      expect(colonnes, containsAll(['palier', 'palier_corrige', 'eclaircissement']));
      expect(await v3.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      await v3.close();
    },
  );

  test('US-05 CA-12 : une base version 3 passe en version 4, modules figés en tête, premier module débloqué', () async {
    final v3 = await ouvrir(version: 3);
    final cours = await v3.insert('cours', {'nom': 'Python'});
    // L'ordre de l'essai du 27/11 : deux modules en préparation, puis trois générés.
    final etats = {
      'Neuf': 'en_preparation',
      'I': 'en_preparation',
      'Tests': 'genere',
      'XGBoost': 'genere',
      'Arbres': 'genere',
    };
    for (final (i, MapEntry(key: nom, value: etat)) in etats.entries.indexed) {
      await v3.insert('module', {
        'cours_id': cours,
        'nom': nom,
        'rang': i + 1,
        'etat_preparation': etat,
        'etat_progression': i == 0 ? 'debloque' : 'bloque',
      });
    }
    final autre = await v3.insert('cours', {'nom': 'SQL'});
    await v3.insert('module', {'cours_id': autre, 'nom': 'Seul', 'rang': 1, 'etat_progression': 'debloque'});
    await v3.close();

    final v4 = await ouvrir(version: 4);
    expect(await v4.getVersion(), 4);
    final lignes = await v4.query('module', where: 'cours_id = ?', whereArgs: [cours], orderBy: 'rang');
    expect([for (final l in lignes) l['nom']], ['Tests', 'XGBoost', 'Arbres', 'Neuf', 'I']);
    expect([for (final l in lignes) l['rang']], [1, 2, 3, 4, 5]);
    expect([for (final l in lignes) l['etat_progression']], ['debloque', 'bloque', 'bloque', 'bloque', 'bloque']);
    expect(lignes.first['date_deblocage'], isNotNull);
    expect(lignes[3]['date_deblocage'], isNull, reason: 'Neuf, débloqué avant, ne l’est plus');
    expect(
      (await v4.query('module', where: 'cours_id = ?', whereArgs: [autre])).single['etat_progression'],
      'debloque',
    );
    await v4.close();
  });

  test('US-15 CA-6 : une base version 4 passe en version 5, séances gardées, série et durée en plus', () async {
    final v4 = await ouvrir(version: 4);
    final cours = await v4.insert('cours', {'nom': 'Python'});
    await v4.insert('seance', {'cours_id': cours, 'date_jour': '2026-11-28', 'nb_cartes_prevues': 3});
    await v4.close();
    final v5 = await ouvrir();
    expect(await v5.getVersion(), greaterThanOrEqualTo(5));
    final seance = (await v5.query('seance')).single;
    expect([seance['nb_cartes_prevues'], seance['serie'], seance['duree_secondes']], [3, null, null]);
    await v5.close();
  });

  test('US-18 CA-6 : une base version 5 passe en version 6, réglages gardés, bandeau déplié', () async {
    final v5 = await ouvrir(version: 5);
    await v5.update('parametres', {'plafond_cartes': 40});
    await v5.close();
    final v6 = await ouvrir();
    expect(await v6.getVersion(), greaterThanOrEqualTo(6));
    final p = (await v6.query('parametres')).single;
    expect([p['plafond_cartes'], p['bandeau_reduit']], [40, 0]);
    await v6.close();
  });

  test('US-35 CA-1 : une base version 8 passe en version 9, rappel désactivé', () async {
    final v8 = await ouvrir(version: 8);
    await v8.close();
    final v9 = await ouvrir();
    expect(await v9.getVersion(), greaterThanOrEqualTo(9));
    expect((await v9.query('parametres')).single['heure_rappel'], isNull);
    await v9.close();
  });

  test('US-37 CA-1 : une base version 7 passe en version 8, avec le type de ressource Markdown', () async {
    final v7 = await ouvrir(version: 7);
    expect((await v7.query('type_ressource', where: "code = 'markdown'")), isEmpty);
    await v7.close();
    final v8 = await ouvrir();
    expect(await v8.getVersion(), greaterThanOrEqualTo(8));
    final md = (await v8.query('type_ressource', where: "code = 'markdown'")).single;
    expect([md['libelle'], md['structure'], md['archive']], ['Markdown', 1, 0]);
    await v8.close();
  });

  test('US-34 CA-6 : une base version 6 passe en version 7, réglages gardés, jamais sauvegardée', () async {
    final v6 = await ouvrir(version: 6);
    await v6.update('parametres', {'plafond_cartes': 40, 'bandeau_reduit': 1});
    await v6.close();
    final v7 = await ouvrir();
    expect(await v7.getVersion(), greaterThanOrEqualTo(7));
    final p = (await v7.query('parametres')).single;
    expect([p['plafond_cartes'], p['bandeau_reduit'], p['date_sauvegarde']], [40, 1, null]);
    await v7.close();
  });

  test('T-09 CA-4 : une base neuve contient la consigne 1.0, issue du prototype, en vigueur', () async {
    final base = await ouvrir();
    final consignes = await base.query('consigne', where: "sujet = 'module'");
    expect(consignes, hasLength(1));
    expect(consignes.single['numero_version'], '1.0');
    expect(consignes.single['contenu'], consigneV1);
    expect(consignes.single['archive'], 0);
    await base.close();
  });

  test(
    'T-09 CA-4 : la consigne 1.0 demande palier et éclaircissement, et laisse les motifs à la table motif_rejet',
    () {
      for (final attendu in [
        '« qcm »',
        '« question_ouverte »',
        'palier',
        '« simple »',
        '« intermédiaire »',
        '« expert »',
        'éclaircissement',
        '« En savoir plus »',
        'bloc de code',
        'plafond',
        'en français',
      ]) {
        expect(consigneV1, contains(attendu), reason: attendu);
      }
      expect(consigneV1, isNot(contains('Motifs pour lesquels')));
      expect(consigneV1, isNot(contains("'")), reason: 'apostrophes typographiques seulement');
    },
  );

  test('T-09 CA-4 : une base existante reçoit la consigne et les règles affinées des motifs, sans perte', () async {
    final v1 = await ouvrir(version: 1, migrations: const {});
    await v1.insert('cours', {'nom': 'Cours existant'});
    expect(await v1.query('consigne'), isEmpty);
    await v1.close();

    final base = await ouvrir();
    expect(await base.getVersion(), versionSchema);
    expect((await base.query('cours')).single['nom'], 'Cours existant');
    expect((await base.query('consigne', where: "sujet = 'module'")).single['contenu'], consigneV1);
    final motifs = {for (final m in await base.query('motif_rejet')) m['code']: m};
    expect(motifs.keys, unorderedEquals(reglesMotifs.keys));
    for (final code in reglesMotifs.keys) {
      expect(motifs[code]!['regle_consigne'], reglesMotifs[code], reason: code);
    }
    expect(motifs['fausse']!['definition'], definitionFausse);
    expect(motifs['fausse']!['definition'], contains('éclaircissement'));
    await base.close();
  });

  test('T-04 ENF-03 : une écriture interrompue ne laisse ni demi-écriture ni base abîmée', () async {
    final base = await ouvrir();
    final cours = await base.insert('cours', {'nom': 'Cours enregistré'});

    // Écriture coupée au milieu d'une transaction : rien n'est gardé.
    await expectLater(
      base.transaction((txn) async {
        await txn.insert('module', {'cours_id': cours, 'nom': 'Module 1', 'rang': 1});
        throw StateError('application fermée brutalement');
      }),
      throwsStateError,
    );

    // Fermeture pendant une transaction ouverte, sans validation : rien n'est gardé.
    await base.execute('BEGIN');
    await base.insert('cours', {'nom': 'Cours jamais validé'});
    await base.close();

    final rouverte = await ouvrir();
    expect((await rouverte.rawQuery('PRAGMA integrity_check')).single.values.single, 'ok');
    expect((await rouverte.query('cours')).map((c) => c['nom']), ['Cours enregistré']);
    expect(await rouverte.query('module'), isEmpty);
    await rouverte.close();
  });
}
