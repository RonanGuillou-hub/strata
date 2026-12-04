// US-34 : sauvegarder et restaurer ses données, côté données (DepotSauvegarde). Bases dans des fichiers sur le PC.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/sauvegarde.dart';

import '../aides/cours_revisable.dart';

final maintenant = DateTime(2026, 12, 2, 11, 7);

void main() {
  sqfliteFfiInit();
  final fabrique = databaseFactoryFfiNoIsolate;
  late Directory dossier;
  late Database base;
  late DepotSauvegarde depot;

  setUp(() async {
    dossier = await Directory.systemTemp.createTemp('strata-sauvegarde');
    base = await ouvrirBase(fabrique: fabrique, chemin: p.join(dossier.path, 'strata.db'));
    depot = DepotSauvegarde(base, fabrique: fabrique, horloge: () => maintenant);
  });
  tearDown(() async {
    if (base.isOpen) await base.close();
    await dossier.delete(recursive: true);
  });

  /// Un cours, un module validé de trois cartes, une séance passée.
  Future<void> remplir(Database b, String nom) async {
    final cours = (await DepotCours(b).creer(nom: nom)).id;
    await creerModuleValide(b, cours, 'Régression');
    await b.insert('seance', {
      'cours_id': cours,
      'date_jour': '2026-11-28',
      'nb_cartes_prevues': 1,
      'nb_cartes_revisees': 1,
      'comptee': 1,
    });
  }

  test('US-34 CA-2 : la copie est une base Strata complète, datée du jour, au nom daté', () async {
    await remplir(base, 'Machine learning');
    expect(await depot.derniereSauvegarde(), isNull, reason: 'jamais sauvegardées (CA-1)');
    final octets = await depot.copier();
    expect(String.fromCharCodes(octets.take(15)), 'SQLite format 3');
    final contenu = await depot.lire(octets);
    expect([contenu.cours, contenu.cartes, contenu.seances], [1, 3, 1]);
    expect(contenu.date, maintenant, reason: 'la copie porte sa date');
    expect(nomSauvegarde(maintenant), 'strata-2026-12-02.db');
    expect(await depot.derniereSauvegarde(), isNull, reason: 'notée seulement une fois le fichier enregistré');
    await depot.noterSauvegarde();
    expect(await depot.derniereSauvegarde(), maintenant);
    expect(dossier.listSync().map((f) => p.basename(f.path)), ['strata.db'], reason: 'pas de fichier temporaire');
  });

  test('US-34 CA-3 : la pastille dit jamais, la date, ou l’ancienneté après 30 jours', () {
    expect(etatSauvegarde(null, maintenant), (ambre: true, texte: 'Jamais sauvegardées'));
    expect(etatSauvegarde(DateTime(2026, 12, 2, 9), maintenant), (ambre: false, texte: 'Sauvegardées le 02/12'));
    expect(etatSauvegarde(DateTime(2026, 11, 2, 12), maintenant), (ambre: false, texte: 'Sauvegardées le 02/11'));
    expect(etatSauvegarde(DateTime(2026, 10, 28), maintenant), (
      ambre: true,
      texte: 'Dernière sauvegarde il y a 35 jours',
    ));
  });

  test('US-34 CA-4 : le contenu d’aujourd’hui, pour la comparaison avant de restaurer', () async {
    await remplir(base, 'Machine learning');
    await remplir(base, 'Python');
    final c = await depot.contenu();
    expect([c.cours, c.cartes, c.seances], [2, 6, 2]);
  });

  test('US-34 CA-5 : un fichier qui n’est pas une base Strata est refusé', () async {
    await expectLater(
      depot.lire(Uint8List.fromList('Bonjour'.codeUnits)),
      throwsA(isA<SauvegardeRefusee>().having((e) => e.message, 'message', contains('pas une sauvegarde de Strata'))),
    );
    final autre = await fabrique.openDatabase(p.join(dossier.path, 'autre.db'));
    await autre.execute('CREATE TABLE notes (texte TEXT)');
    await autre.close();
    final octets = await File(p.join(dossier.path, 'autre.db')).readAsBytes();
    await expectLater(depot.lire(octets), throwsA(isA<SauvegardeRefusee>()));
  });

  test('US-34 CA-5 : une sauvegarde d’une version plus récente du schéma est refusée', () async {
    final octets = await depot.copier();
    final chemin = p.join(dossier.path, 'recente.db');
    await File(chemin).writeAsBytes(octets);
    final recente = await fabrique.openDatabase(chemin);
    await recente.setVersion(versionSchema + 1);
    await recente.close();
    await expectLater(
      depot.lire(await File(chemin).readAsBytes()),
      throwsA(isA<SauvegardeRefusee>().having((e) => e.message, 'message', contains('plus récente'))),
    );
  });

  test('US-34 CA-4 : restaurer remplace les données par celles du fichier, et rouvre la base', () async {
    await remplir(base, 'Machine learning');
    final octets = await depot.copier();
    await remplir(base, 'Python');
    final nouvelle = await remplacerBase(base, octets, fabrique: fabrique);
    base = nouvelle;
    expect([for (final c in await DepotCours(nouvelle).lister()) c.nom], ['Machine learning']);
    expect(await DepotSauvegarde(nouvelle, fabrique: fabrique).derniereSauvegarde(), maintenant);
  });

  test('US-34 CA-6 : une sauvegarde d’une version plus ancienne du schéma est mise à jour', () async {
    final chemin = p.join(dossier.path, 'ancienne.db');
    final ancienne = await ouvrirBase(fabrique: fabrique, chemin: chemin, version: 5);
    await DepotCours(ancienne).creer(nom: 'Statistiques');
    await ancienne.close();
    final octets = await File(chemin).readAsBytes();
    expect((await depot.lire(octets)).cours, 1);
    final nouvelle = await remplacerBase(base, octets, fabrique: fabrique);
    base = nouvelle;
    expect(await nouvelle.getVersion(), versionSchema);
    expect([for (final c in await DepotCours(nouvelle).lister()) c.nom], ['Statistiques']);
  });

  test('US-34 CA-5 : un fichier refusé laisse la base telle quelle, ouverte', () async {
    await remplir(base, 'Machine learning');
    await expectLater(
      remplacerBase(base, Uint8List.fromList('Bonjour'.codeUnits), fabrique: fabrique),
      throwsA(isA<SauvegardeRefusee>()),
    );
    expect(base.isOpen, isTrue);
    expect((await DepotCours(base).lister()).single.nom, 'Machine learning');
  });
}
