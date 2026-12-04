// Accès aux cours (table cours) pour les écrans : les lister, en créer un (US-01, EF-01), en modifier un (US-25).
import 'package:sqflite/sqflite.dart';

import 'schema.dart' show maintenant;

/// Un cours, tel que l'affichent les écrans.
class Cours {
  const Cours({required this.id, required this.nom, this.description, this.origine, this.creation});

  final int id;
  final String nom;
  final String? description;
  final String? origine;

  /// Date de création (bloc « Informations » de la fiche du cours, US-25 CA-2).
  final DateTime? creation;
}

/// Refus : un autre cours porte déjà ce nom, aux majuscules et aux espaces près (US-01 CA-4).
class NomDejaPris implements Exception {
  const NomDejaPris(this.nom, {this.archive = false});
  final String nom;

  /// Le nom est pris par un cours ou un module archivé : le refus invite à le réactiver (US-32 CA-8, US-36 CA-4).
  final bool archive;
  @override
  String toString() => 'Un cours porte déjà le nom « $nom ».';
}

/// Refus : le nom est vide ou fait d'espaces (US-01 CA-5).
class NomVide implements Exception {
  const NomVide();
  @override
  String toString() => 'Le nom du cours est obligatoire.';
}

class DepotCours {
  DepotCours(this._base);

  final Database _base;

  /// Les cours non archivés, par ordre alphabétique sans tenir compte des majuscules.
  Future<List<Cours>> lister() async {
    final lignes = await _base.query('cours', where: 'archive = 0');
    final cours = lignes.map(_versCours).toList()..sort((a, b) => _cle(a.nom).compareTo(_cle(b.nom)));
    return cours;
  }

  /// Crée un cours. Le nom est obligatoire et unique, aux majuscules et aux espaces près (cours archivés compris) ;
  /// description et origine sont facultatives, et une valeur faite d'espaces est enregistrée vide.
  Future<Cours> creer({required String nom, String? description, String? origine}) async {
    final propre = nom.trim();
    if (propre.isEmpty) throw const NomVide();
    _refuserSiPris(await _base.query('cours', columns: ['nom', 'archive']), propre);
    final ligne = {'nom': propre, 'description': _facultatif(description), 'origine': _facultatif(origine)};
    final id = await _base.insert('cours', ligne);
    return lire(id); // relu pour avoir la date de création posée par la base (US-38 CA-3)
  }

  /// Un cours, archivé ou non.
  Future<Cours> lire(int id) async =>
      _versCours((await _base.query('cours', where: 'cours_id = ?', whereArgs: [id])).single);

  /// Modifie le nom, la description et l'origine d'un cours (US-25), avec les règles de la création : nom
  /// obligatoire (CA-4 d'US-01) et unique parmi les autres cours (CA-5 d'US-01). Un cours ne se fige jamais (CA-5).
  Future<Cours> modifier(int id, {required String nom, String? description, String? origine}) async {
    final propre = nom.trim();
    if (propre.isEmpty) throw const NomVide();
    _refuserSiPris(
      await _base.query('cours', columns: ['nom', 'archive'], where: 'cours_id != ?', whereArgs: [id]),
      propre,
    );
    await _base.rawUpdate(
      'UPDATE cours SET nom = ?, description = ?, origine = ?, date_modification = $maintenant WHERE cours_id = ?',
      [propre, _facultatif(description), _facultatif(origine), id],
    );
    return lire(id);
  }

  /// Les cours archivés (US-36 CA-3), par ordre alphabétique.
  Future<List<Cours>> listerArchives() async {
    final lignes = await _base.query('cours', where: 'archive = 1');
    return lignes.map(_versCours).toList()..sort((a, b) => _cle(a.nom).compareTo(_cle(b.nom)));
  }

  /// Archive un cours (US-36, RG-14) : il sort des listes, des séances et de la carte du jour ; ses modules, ses
  /// cartes et ses séances passées restent tels quels.
  Future<void> archiver(int id) => _base.rawUpdate(
    'UPDATE cours SET archive = 1, date_archivage = $maintenant, date_modification = $maintenant WHERE cours_id = ?',
    [id],
  );

  /// Réactive un cours archivé (US-36 CA-3) : il revient avec ses modules, dans l'état où il les avait laissés.
  Future<void> reactiver(int id) => _base.rawUpdate(
    'UPDATE cours SET archive = 0, date_archivage = NULL, date_modification = $maintenant WHERE cours_id = ?',
    [id],
  );

  /// Refuse un nom déjà porté par un des [cours], archivé ou non (US-01 CA-4, US-36 CA-4).
  static void _refuserSiPris(List<Map<String, Object?>> cours, String nom) {
    for (final l in cours) {
      if (_cle(l['nom']! as String) == _cle(nom)) throw NomDejaPris(nom, archive: l['archive'] == 1);
    }
  }

  static String _cle(String nom) => nom.trim().toLowerCase();

  static String? _facultatif(String? texte) {
    final propre = texte?.trim() ?? '';
    return propre.isEmpty ? null : propre;
  }

  static Cours _versCours(Map<String, Object?> l) => Cours(
    id: l['cours_id'] as int,
    nom: l['nom'] as String,
    description: l['description'] as String?,
    origine: l['origine'] as String?,
    creation: l['date_creation'] == null ? null : DateTime.parse(l['date_creation']! as String),
  );
}
