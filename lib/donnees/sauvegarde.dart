// Sauvegarder et restaurer ses données (US-34, remplace DT-14) : une copie de la base dans un fichier, à ranger hors
// du téléphone, puis rechargée à la place de la base. La clé d'accès vit dans le coffre d'Android, hors de la base
// (DT-12) : elle n'est jamais dans la copie (CA-7).
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'base_strata.dart';
import 'schema.dart' show maintenant;

/// Une sauvegarde est refusée (CA-5) : le message dit pourquoi ; rien n'a changé.
class SauvegardeRefusee implements Exception {
  const SauvegardeRefusee(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Ce que contient une base : de quoi comparer une sauvegarde aux données d'aujourd'hui (CA-4).
class ContenuSauvegarde {
  const ContenuSauvegarde({required this.cours, required this.cartes, required this.seances, this.date});
  final int cours;
  final int cartes;

  /// Les séances où au moins une carte a été révisée (RG-33).
  final int seances;

  /// Quand la copie a été faite ; null pour les données d'aujourd'hui.
  final DateTime? date;
}

/// « strata-2026-12-02.db » : le nom proposé au sélecteur d'Android (CA-2).
String nomSauvegarde(DateTime jour) {
  String deux(int n) => n.toString().padLeft(2, '0');
  return 'strata-${jour.year}-${deux(jour.month)}-${deux(jour.day)}.db';
}

/// Plus de 30 jours sans sauvegarde : la pastille repasse à l'ambre (CA-3).
const joursAvantRappel = 30;

/// La pastille du cadre de la sauvegarde (CA-1, CA-3) : ambre (à faire) jamais faite ou trop ancienne, verte sinon.
({bool ambre, String texte}) etatSauvegarde(DateTime? derniere, DateTime aujourdhui) {
  if (derniere == null) return (ambre: true, texte: 'Jamais sauvegardées');
  final d = derniere.toLocal();
  final a = aujourdhui.toLocal();
  final jours = DateTime(a.year, a.month, a.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  if (jours > joursAvantRappel) return (ambre: true, texte: 'Dernière sauvegarde il y a $jours jours');
  String deux(int n) => n.toString().padLeft(2, '0');
  return (ambre: false, texte: 'Sauvegardées le ${deux(d.day)}/${deux(d.month)}');
}

class DepotSauvegarde {
  DepotSauvegarde(this._base, {DatabaseFactory? fabrique, DateTime Function()? horloge})
    : _fabriqueDonnee = fabrique,
      _horloge = horloge ?? DateTime.now;

  final Database _base;

  /// La fabrique des bases ; celle de sqflite par défaut, demandée seulement au moment de s'en servir.
  final DatabaseFactory? _fabriqueDonnee;
  DatabaseFactory get _fabrique => _fabriqueDonnee ?? databaseFactory;
  final DateTime Function() _horloge;

  /// La date de la dernière sauvegarde enregistrée ; null si jamais (CA-1).
  Future<DateTime?> derniereSauvegarde() async {
    final v = (await _base.query('parametres', columns: ['date_sauvegarde'])).single['date_sauvegarde'] as String?;
    return v == null ? null : DateTime.parse(v).toLocal();
  }

  /// Note la sauvegarde, une fois le fichier enregistré par Android (CA-2).
  Future<void> noterSauvegarde() => _base.rawUpdate(
    'UPDATE parametres SET date_sauvegarde = ?, date_modification = $maintenant WHERE parametres_id = 1',
    [_horloge().toUtc().toIso8601String()],
  );

  /// Ce que contiennent les données d'aujourd'hui (CA-4).
  Future<ContenuSauvegarde> contenu() => _compter(_base, avecDate: false);

  /// Une copie cohérente de la base (`VACUUM INTO`), datée de maintenant, en octets (CA-2). Le fichier temporaire
  /// est effacé.
  Future<Uint8List> copier() async {
    final temporaire = p.join(p.dirname(_base.path), 'sauvegarde-${_horloge().microsecondsSinceEpoch}.db');
    try {
      await _base.execute('VACUUM INTO ?', [temporaire]);
      final copie = await _fabrique.openDatabase(temporaire);
      await copie.rawUpdate('UPDATE parametres SET date_sauvegarde = ? WHERE parametres_id = 1', [
        _horloge().toUtc().toIso8601String(),
      ]);
      await copie.close();
      return await File(temporaire).readAsBytes();
    } finally {
      await _effacer(temporaire);
    }
  }

  /// Lit une sauvegarde [octets] sans rien changer (CA-4, CA-5) : ce qu'elle contient, ou un refus.
  Future<ContenuSauvegarde> lire(Uint8List octets) =>
      lireSauvegarde(octets, dossier: p.dirname(_base.path), fabrique: _fabrique);
}

/// Lit une sauvegarde : refuse un fichier qui n'est pas une base Strata, abîmé, ou d'une version du schéma plus
/// récente que l'application (CA-5) ; sinon, dit ce qu'il contient. Le fichier temporaire, dans [dossier], est effacé.
Future<ContenuSauvegarde> lireSauvegarde(Uint8List octets, {required String dossier, DatabaseFactory? fabrique}) async {
  const pasStrata = SauvegardeRefusee('Ce fichier n’est pas une sauvegarde de Strata. Rien n’a changé.');
  if (octets.length < 16 || String.fromCharCodes(octets.take(15)) != 'SQLite format 3') throw pasStrata;
  final temporaire = p.join(dossier, 'lecture-${DateTime.now().microsecondsSinceEpoch}.db');
  final f = fabrique ?? databaseFactory;
  try {
    await File(temporaire).writeAsBytes(octets, flush: true);
    final Database copie;
    try {
      copie = await f.openDatabase(temporaire, options: OpenDatabaseOptions(readOnly: true));
    } catch (_) {
      throw const SauvegardeRefusee('Ce fichier est abîmé : il ne peut pas être lu. Rien n’a changé.');
    }
    try {
      final tables = {
        for (final l in await copie.rawQuery("SELECT name FROM sqlite_master WHERE type = 'table'")) l['name'],
      };
      if (!tables.containsAll(['cours', 'module', 'carte', 'seance', 'parametres'])) throw pasStrata;
      final version = await copie.getVersion();
      if (version > versionSchema) {
        throw const SauvegardeRefusee(
          'Cette sauvegarde vient d’une version plus récente de Strata : mettez l’application à jour. Rien n’a changé.',
        );
      }
      return await _compter(copie, avecDate: true);
    } on SauvegardeRefusee {
      rethrow;
    } catch (_) {
      throw const SauvegardeRefusee('Ce fichier est abîmé : il ne peut pas être lu. Rien n’a changé.');
    } finally {
      await copie.close();
    }
  } finally {
    await _effacer(temporaire);
  }
}

/// Remplace la base par la sauvegarde [octets] (CA-4) : la sauvegarde est d'abord lue (un refus laisse la base
/// ouverte et intacte, CA-5), puis la base est fermée, son fichier remplacé, et elle est rouverte, mise à jour si la
/// sauvegarde vient d'une version plus ancienne du schéma (CA-6). Rend la base rouverte.
Future<Database> remplacerBase(Database base, Uint8List octets, {DatabaseFactory? fabrique}) async {
  final chemin = base.path;
  await lireSauvegarde(octets, dossier: p.dirname(chemin), fabrique: fabrique);
  await base.close();
  for (final suffixe in ['-wal', '-shm', '-journal']) {
    await _effacer('$chemin$suffixe');
  }
  await File(chemin).writeAsBytes(octets, flush: true);
  return ouvrirBase(fabrique: fabrique, chemin: chemin);
}

/// Compte ce que contient la base [b] ; avec [avecDate], la date de la copie (une sauvegarde d'avant la version 7
/// du schéma n'en a pas).
Future<ContenuSauvegarde> _compter(DatabaseExecutor b, {required bool avecDate}) async {
  Future<int> n(String sql) async => (await b.rawQuery(sql)).single['n']! as int;
  final colonnes = {for (final c in await b.rawQuery('PRAGMA table_info(parametres)')) c['name']};
  DateTime? faite;
  if (avecDate && colonnes.contains('date_sauvegarde')) {
    final v = (await b.query('parametres', columns: ['date_sauvegarde'])).firstOrNull?['date_sauvegarde'] as String?;
    if (v != null) faite = DateTime.parse(v).toLocal();
  }
  return ContenuSauvegarde(
    cours: await n('SELECT COUNT(*) AS n FROM cours'),
    cartes: await n('SELECT COUNT(*) AS n FROM carte'),
    seances: await n('SELECT COUNT(*) AS n FROM seance WHERE nb_cartes_revisees > 0'),
    date: faite,
  );
}

Future<void> _effacer(String chemin) async {
  final f = File(chemin);
  if (await f.exists()) await f.delete();
}
