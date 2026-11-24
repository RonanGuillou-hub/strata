// Accès aux cours (table cours) pour les écrans : les lister, en créer un (US-01, EF-01).
import 'package:sqflite/sqflite.dart';

/// Un cours, tel que l'affichent les écrans.
class Cours {
  const Cours({required this.id, required this.nom, this.description, this.origine});

  final int id;
  final String nom;
  final String? description;
  final String? origine;
}

/// Refus : un autre cours porte déjà ce nom, aux majuscules et aux espaces près (US-01 CA-4).
class NomDejaPris implements Exception {
  const NomDejaPris(this.nom);
  final String nom;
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
    final cours = lignes.map(_versCours).toList()
      ..sort((a, b) => _cle(a.nom).compareTo(_cle(b.nom)));
    return cours;
  }

  /// Crée un cours. Le nom est obligatoire et unique, aux majuscules et aux espaces près (cours archivés compris) ;
  /// description et origine sont facultatives, et une valeur faite d'espaces est enregistrée vide.
  Future<Cours> creer({required String nom, String? description, String? origine}) async {
    final propre = nom.trim();
    if (propre.isEmpty) throw const NomVide();
    final noms = await _base.query('cours', columns: ['nom']);
    if (noms.any((l) => _cle(l['nom'] as String) == _cle(propre))) throw NomDejaPris(propre);
    final ligne = {'nom': propre, 'description': _facultatif(description), 'origine': _facultatif(origine)};
    final id = await _base.insert('cours', ligne);
    return _versCours({...ligne, 'cours_id': id});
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
      );
}
