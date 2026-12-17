// Accès aux ressources d'un module (tables ressource et section) : les lister, en ajouter une lue et découpée
// (US-03, EF-03, EF-04), en retirer une avant la génération (US-04).
import 'package:sqflite/sqflite.dart';

import 'depot_modules.dart' show ModuleFige;
import 'lecture_ressources.dart';

export 'depot_modules.dart' show ModuleFige;
export 'lecture_ressources.dart' show DejaDansLeModule;

/// Une ressource, telle que l'affiche la fiche du module.
class Ressource {
  const Ressource({
    required this.id,
    required this.titre,
    required this.codeType,
    required this.libelleType,
    required this.nbSections,
  });

  final int id;

  /// Nom affiché : le nom du fichier par défaut.
  final String titre;
  final String codeType;
  final String libelleType;
  final int nbSections;
}

class DepotRessources {
  DepotRessources(this._base);

  final Database _base;

  /// Les types de fichier proposés à l'ajout (RG-04) : (code, libellé), types archivés et apports exclus (T-17),
  /// photos aussi (elles ne viennent pas d'un fichier, US-82).
  Future<List<(String, String)>> types() async => [
    for (final l in await _base.query(
      'type_ressource',
      where: "archive = 0 AND apport = 0 AND code <> 'photos'",
      orderBy: 'type_ressource_id',
    ))
      (l['code']! as String, l['libelle']! as String),
  ];

  /// Les ressources du module, dans l'ordre d'ajout, avec leur type et leur nombre de sections.
  Future<List<Ressource>> lister(int moduleId) async {
    final lignes = await _base.rawQuery(
      '''
      SELECT r.ressource_id, r.titre, t.code, t.libelle,
             (SELECT COUNT(*) FROM section s WHERE s.ressource_id = r.ressource_id) AS nb_sections
      FROM ressource r JOIN type_ressource t ON t.type_ressource_id = r.type_ressource_id
      WHERE r.module_id = ?
      ORDER BY r.ressource_id''',
      [moduleId],
    );
    return [
      for (final l in lignes)
        Ressource(
          id: l['ressource_id']! as int,
          titre: l['titre']! as String,
          codeType: l['code']! as String,
          libelleType: l['libelle']! as String,
          nbSections: l['nb_sections']! as int,
        ),
    ];
  }

  /// Le texte d'une ressource, pour le voir depuis la fiche du module (demande du 17/12/2026, avec US-82).
  Future<String> contenu(int ressourceId) async =>
      (await _base.query(
            'ressource',
            columns: ['contenu'],
            where: 'ressource_id = ?',
            whereArgs: [ressourceId],
          )).single['contenu']!
          as String;

  /// Le module contient-il déjà un fichier de ce nom (RG-52) ? Les majuscules ne comptent pas.
  /// Sert aussi avant la lecture, pour ne pas lire un fichier qui sera refusé.
  Future<bool> dejaPresent(int moduleId, String nomFichier) async {
    final n = Sqflite.firstIntValue(
      await _base.rawQuery('SELECT COUNT(*) FROM ressource WHERE module_id = ? AND lower(nom_fichier) = lower(?)', [
        moduleId,
        nomFichier,
      ]),
    );
    return (n ?? 0) > 0;
  }

  /// Enregistre la ressource [lue] et ses sections dans le module. Lève [ModuleFige] si le module n'est plus en
  /// préparation (RG-06), [DejaDansLeModule] si le fichier y est déjà (RG-52).
  Future<Ressource> ajouter(int moduleId, RessourceLue lue) => _base.transaction((txn) async {
    final etat = (await txn.query(
      'module',
      columns: ['etat_preparation'],
      where: 'module_id = ?',
      whereArgs: [moduleId],
    )).single['etat_preparation'];
    if (etat != 'en_preparation') throw const ModuleFige();
    final doublon = Sqflite.firstIntValue(
      await txn.rawQuery('SELECT COUNT(*) FROM ressource WHERE module_id = ? AND lower(nom_fichier) = lower(?)', [
        moduleId,
        lue.nomFichier,
      ]),
    );
    if ((doublon ?? 0) > 0) throw const DejaDansLeModule();
    final type = (await txn.query(
      'type_ressource',
      where: 'code = ? AND archive = 0',
      whereArgs: [lue.codeType],
    )).single;
    final id = await txn.insert('ressource', {
      'module_id': moduleId,
      'type_ressource_id': type['type_ressource_id'],
      'titre': lue.nomFichier,
      'nom_fichier': lue.nomFichier,
      'contenu': lue.contenu,
    });
    final lot = txn.batch();
    for (final s in lue.sections) {
      lot.insert('section', {'ressource_id': id, 'rang': s.rang, 'titre': s.titre, 'contenu': s.contenu});
    }
    await lot.commit(noResult: true);
    return Ressource(
      id: id,
      titre: lue.nomFichier,
      codeType: lue.codeType,
      libelleType: type['libelle']! as String,
      nbSections: lue.sections.length,
    );
  });

  /// Enregistre un apport (T-17 CA-3) : une ressource courte d'un type `apport` (un mot), sans sections, dans un
  /// module en préparation ou validé (RG-06 assouplie). Lève [ModuleFige] pour un module généré, qui attend la
  /// vérification de ses cartes, et pour un type qui n'est pas un apport (un fichier).
  Future<Ressource> ajouterApport(
    int moduleId, {
    required String codeType,
    required String titre,
    required String contenu,
  }) => _base.transaction((txn) async {
    final etat = (await txn.query(
      'module',
      columns: ['etat_preparation'],
      where: 'module_id = ?',
      whereArgs: [moduleId],
    )).single['etat_preparation'];
    final type = (await txn.query(
      'type_ressource',
      where: 'code = ? AND archive = 0 AND apport = 1',
      whereArgs: [codeType],
    )).firstOrNull;
    if (type == null || etat == 'genere') throw const ModuleFige();
    final id = await txn.insert('ressource', {
      'module_id': moduleId,
      'type_ressource_id': type['type_ressource_id'],
      'titre': titre,
      'contenu': contenu,
    });
    return Ressource(id: id, titre: titre, codeType: codeType, libelleType: type['libelle']! as String, nbSections: 0);
  });

  /// Retire la ressource [ressourceId] du module, avec ses sections (effacées par la base, EF-04) : elle ne sert
  /// plus à la génération. Lève [ModuleFige] si le module n'est plus en préparation (RG-06).
  Future<void> retirer(int moduleId, int ressourceId) => _base.transaction((txn) async {
    final etat = (await txn.query(
      'module',
      columns: ['etat_preparation'],
      where: 'module_id = ?',
      whereArgs: [moduleId],
    )).single['etat_preparation'];
    if (etat != 'en_preparation') throw const ModuleFige();
    await txn.delete('ressource', where: 'ressource_id = ? AND module_id = ?', whereArgs: [ressourceId, moduleId]);
  });
}
