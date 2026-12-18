// Les mots d'un cours de langue (US-50) : ressources de type « mot » (apports, T-17), saisies dans un module en
// préparation ou validé. Un mot est en attente tant qu'aucune carte ne vient de lui ; « Générer » (US-51) les envoie.
import 'package:sqflite/sqflite.dart';

import 'depot_modules.dart';
import 'depot_cours.dart' show coursPourModule, plafondDuModule;
import 'depot_ressources.dart';
import 'exercices_mot.dart';
import 'schema.dart' show maintenant;

export 'depot_modules.dart' show ModuleFige;

/// Les cartes d'un sujet de grammaire (US-56 CA-2) : dix phrases à compléter.
const cartesParSujet = 10;

/// Un mot saisi, ou un sujet de grammaire ([sujet], US-56), tel que l'affichent l'écran « Mots » et la fiche du module.
class Mot {
  const Mot({
    required this.id,
    required this.mot,
    this.sens,
    required this.ajoute,
    this.nbCartes = 0,
    this.sujet = false,
    this.phrase,
  });
  final int id;
  final String mot;

  /// Le sens voulu, facultatif (« la rive, pas la banque »).
  final String? sens;

  /// Le moment de l'ajout, à l'heure du téléphone : les mots se groupent par jour (CA-4).
  final DateTime ajoute;
  final int nbCartes;
  final bool sujet;

  /// La phrase où l'apprenant a lu le mot, partagée avec lui par une autre application (US-55) ; null sans elle.
  final String? phrase;

  /// Les cartes que sa génération doit donner, [parMot] pour un mot.
  int prevues(int parMot) => sujet ? cartesParSujet : parMot;

  bool get enAttente => nbCartes == 0;
}

/// Refus : le mot est vide (CA-3).
class MotVide implements Exception {
  const MotVide();
}

/// Refus : le mot est déjà dans le cours, dans le [module] nommé (CA-5).
class MotDejaPresent implements Exception {
  const MotDejaPresent(this.module);
  final String module;
}

/// Refus : le module n'a plus la place des cartes d'un mot (CA-6).
class ModulePlein implements Exception {
  const ModulePlein();
}

/// Refus : le mot a déjà ses cartes ; il ne se retire plus (CA-4).
class MotGenere implements Exception {
  const MotGenere();
}

/// Où va le mot quand le module est plein (CA-6) : le [module] suivant s'il a de la place, sinon le [nom] du module
/// à créer.
class Suivant {
  const Suivant({this.module, required this.nom});
  final Module? module;
  final String nom;
}

/// Le nom du module suivant : le numéro suivant (« Semaine 2 » → « Semaine 3 »), ou « 2 » ajouté sans numéro.
String nomSuivant(String nom) {
  final m = RegExp(r'^(.*?)(\d+)\s*$').firstMatch(nom.trim());
  if (m == null) return '${nom.trim()} 2';
  return '${m[1]}${int.parse(m[2]!) + 1}';
}

class DepotMots {
  DepotMots(this._base);

  final Database _base;

  /// Les mots et les sujets de grammaire du module, du plus récent au plus ancien, avec le nombre de leurs cartes.
  /// Rangés par identifiant, l'ordre d'ajout, et non par date : l'horloge peut reculer (WSL, téléphone remis à l'heure),
  /// et deux mots ajoutés dans la même seconde ont la même date (T-21, tests instables).
  Future<List<Mot>> lister(int moduleId) async {
    final lignes = await _base.rawQuery(
      '''
      SELECT r.ressource_id, r.titre, r.contenu, r.date_creation, t.code,
             (SELECT COUNT(*) FROM carte c WHERE c.ressource_id = r.ressource_id) AS nb_cartes
      FROM ressource r JOIN type_ressource t ON t.type_ressource_id = r.type_ressource_id
      WHERE r.module_id = ? AND t.code IN ('mot', 'sujet')
      ORDER BY r.ressource_id DESC''',
      [moduleId],
    );
    return [
      for (final l in lignes)
        Mot(
          id: l['ressource_id']! as int,
          mot: l['titre']! as String,
          sens: _sens(l['titre']! as String, l['contenu']! as String),
          phrase: _phrase(l['contenu']! as String),
          ajoute: DateTime.parse(l['date_creation']! as String).toLocal(),
          nbCartes: l['nb_cartes']! as int,
          sujet: l['code'] == 'sujet',
        ),
    ];
  }

  /// Les mots déjà appris du cours (au moins une carte acceptée), du plus récent au plus ancien, [limite] au plus : la
  /// génération les envoie pour que les phrases exemples les réemploient (consigne « mot » 1.2).
  Future<List<String>> motsAppris(int coursId, {int limite = 30}) async {
    final lignes = await _base.rawQuery(
      '''
      SELECT r.titre
      FROM ressource r
        JOIN type_ressource t ON t.type_ressource_id = r.type_ressource_id
        JOIN module m ON m.module_id = r.module_id
      WHERE m.cours_id = ? AND t.code = 'mot'
        AND EXISTS (SELECT 1 FROM carte c WHERE c.ressource_id = r.ressource_id AND c.decision = 'acceptee')
      ORDER BY r.ressource_id DESC
      LIMIT ?''',
      [coursId, limite],
    );
    return [for (final l in lignes) l['titre']! as String];
  }

  /// Ajoute un mot au module (CA-3) : refusé s'il est vide, déjà dans un module actif du cours avec le même sens voulu
  /// (CA-5 ; un module archivé ne compte pas, retours du 18/12 ; un autre sens voulu en fait une entrée à part, essai
  /// d'US-51 : « to gather » rassembler / comprendre), si le module est plein (CA-6), ou si le module attend la vérification de ses cartes ([ModuleFige], T-17).
  ///
  /// Avec [sujet], un sujet de grammaire (US-56 CA-1), soumis aux mêmes refus. La [phrase] d'un mot partagé (US-55
  /// CA-3) suit sur la deuxième ligne du contenu ; elle ne compte pas pour reconnaître un mot déjà là.
  Future<Mot> ajouter(int moduleId, String mot, {String? sens, bool sujet = false, String? phrase}) async {
    final propre = mot.trim();
    if (propre.isEmpty) throw const MotVide();
    final sensPropre = (sens ?? '').trim();
    final contenu = sensPropre.isEmpty ? propre : '$propre : $sensPropre';
    final coursId = await _coursDe(moduleId);
    final deja = await _base.rawQuery(
      '''
      SELECT m.nom FROM ressource r
      JOIN type_ressource t ON t.type_ressource_id = r.type_ressource_id
      JOIN module m ON m.module_id = r.module_id
      WHERE m.cours_id = ? AND m.archive = 0 AND t.code = ? AND LOWER(TRIM(SUBSTR(r.contenu, 1, INSTR(r.contenu || char(10), char(10)) - 1))) = ?
      LIMIT 1''',
      [coursId, sujet ? 'sujet' : 'mot', contenu.toLowerCase()],
    );
    if (deja.isNotEmpty) throw MotDejaPresent(deja.single['nom']! as String);
    if (!await aDeLaPlace(moduleId, sujet: sujet)) throw const ModulePlein();
    final r = await DepotRessources(
      _base,
    ).ajouterApport(moduleId, codeType: sujet ? 'sujet' : 'mot', titre: propre, contenu: [contenu, ?phrase].join('\n'));
    return (await lister(moduleId)).firstWhere((m) => m.id == r.id);
  }

  /// Les mots des modules actifs du cours du module [moduleId] (pas des archivés, retours du 18/12), en minuscules, quel que soit leur sens voulu : ceux qu'une liste sur un
  /// thème retire d'avance (US-75 CA-3).
  Future<Set<String>> motsDuCours(int moduleId) async {
    final lignes = await _base.rawQuery(
      '''
      SELECT r.titre FROM ressource r
      JOIN type_ressource t ON t.type_ressource_id = r.type_ressource_id
      JOIN module m ON m.module_id = r.module_id
      WHERE m.cours_id = ? AND m.archive = 0 AND t.code = 'mot' ''',
      [await _coursDe(moduleId)],
    );
    return {for (final l in lignes) (l['titre']! as String).trim().toLowerCase()};
  }

  /// Ajoute les [mots] d'une liste sur un thème, dans l'ordre, à partir du module [moduleId] (US-75 CA-4) : quand un
  /// module est plein, la suite va dans le module suivant, créé s'il le faut ; un mot déjà dans le cours est passé.
  /// Rend le nombre de mots ajoutés à chaque module, par nom, dans l'ordre.
  Future<Map<String, int>> ajouterListe(int moduleId, List<({String mot, String sens})> mots) async {
    final ajoutes = <String, int>{};
    var module = (await DepotModules(_base).lister(await _coursDe(moduleId))).firstWhere((m) => m.id == moduleId);
    for (final m in mots) {
      if (!await aDeLaPlace(module.id)) {
        final s = await suivant(module.id);
        module = s.module ?? await creerSuivant(module.id);
      }
      try {
        await ajouter(module.id, m.mot, sens: m.sens);
        ajoutes.update(module.nom, (n) => n + 1, ifAbsent: () => 1);
      } on MotDejaPresent {
        continue;
      }
    }
    return ajoutes;
  }

  /// Retire un mot en attente (CA-4) ; un mot qui a ses cartes reste.
  Future<void> retirer(int motId) async {
    final n = Sqflite.firstIntValue(await _base.rawQuery('SELECT COUNT(*) FROM carte WHERE ressource_id = ?', [motId]));
    if (n! > 0) throw const MotGenere();
    await _base.delete('ressource', where: 'ressource_id = ?', whereArgs: [motId]);
  }

  /// Les cartes prévues pour un mot du module, d'après ses types cochés (US-62 CA-3) ou ceux de son cours (US-57
  /// CA-4).
  Future<int> cartesParMot(int moduleId) async => (await coursPourModule(_base, moduleId)).cartesParMot;

  /// Les types de cartes choisis pour le module (US-62) ; null : ceux de son cours.
  Future<List<String>?> typesChoisis(int moduleId) async =>
      ((await _base.query('module', where: 'module_id = ?', whereArgs: [moduleId])).single['types_carte'] as String?)
          ?.split(',');

  /// Choisit les types de cartes du module (US-62 CA-1) ; null : de nouveau ceux de son cours.
  Future<void> reglerTypes(int moduleId, List<String>? codes) => _base.transaction((txn) async {
    await txn.rawUpdate('UPDATE module SET types_carte = ?, date_modification = $maintenant WHERE module_id = ?', [
      codes?.join(','),
      moduleId,
    ]);
    // Un exercice coché vaut aussi pour les mots déjà acceptés : il ne coûte rien (US-53 CA-8).
    await fabriquerExercices(txn, moduleId: moduleId);
  });

  /// Le module a-t-il encore la place des cartes d'un mot (CA-6) ? Ses cartes non rejetées, plus celles prévues
  /// pour ses mots et sujets en attente et pour un mot (ou un [sujet]) de plus, sous le plafond de cartes par module. Un
  /// module vide a toujours la place d'un sujet.
  Future<bool> aDeLaPlace(int moduleId, {bool sujet = false}) async {
    final plafond = await plafondDuModule(_base, moduleId); // celui du cours (US-61 CA-6)
    final cartes = Sqflite.firstIntValue(
      await _base.rawQuery(
        "SELECT COUNT(*) FROM carte WHERE module_id = ? AND decision != 'rejetee' AND origine != 'exercice'",
        [moduleId],
      ),
    )!;
    final parMot = await cartesParMot(moduleId);
    final attendues = [
      for (final m in await lister(moduleId))
        if (m.enAttente) m.prevues(parMot),
    ].fold(0, (total, n) => total + n);
    if (sujet && cartes + attendues == 0) return true;
    return cartes + attendues + (sujet ? cartesParSujet : parMot) <= plafond;
  }

  /// Le cours et le module du dernier mot ou sujet ajouté (US-55 CA-2) ; null sans mot.
  Future<({int coursId, int moduleId})?> dernierAjout() async {
    final l = await _base.rawQuery('''
      SELECT m.cours_id, m.module_id FROM ressource r
        JOIN type_ressource t ON t.type_ressource_id = r.type_ressource_id JOIN module m ON m.module_id = r.module_id
      WHERE t.code IN ('mot', 'sujet') AND m.archive = 0 ORDER BY r.ressource_id DESC LIMIT 1''');
    return l.isEmpty ? null : (coursId: l.first['cours_id']! as int, moduleId: l.first['module_id']! as int);
  }

  /// Les modules du cours qui peuvent recevoir un mot, ou un [sujet] (US-55 CA-2, CA-6), dans leur ordre.
  Future<List<Module>> modulesOuverts(int coursId, {bool sujet = false}) async => [
    for (final m in await DepotModules(_base).lister(coursId))
      if (m.etatPreparation != EtatPreparation.genere && await aDeLaPlace(m.id, sujet: sujet)) m,
  ];

  /// Le nom d'un module de plus, à la fin du cours.
  Future<String> nomNouveauModule(int coursId) async {
    final modules = await DepotModules(_base).lister(coursId);
    if (modules.isEmpty) return 'Semaine 1';
    final pris = {for (final m in modules) m.nom.trim().toLowerCase()};
    var nom = nomSuivant(modules.last.nom);
    while (pris.contains(nom.toLowerCase())) {
      nom = nomSuivant(nom);
    }
    return nom;
  }

  /// Le module courant (CA-1) : le premier module du cours, dans l'ordre, qui peut recevoir un mot et en a la
  /// place ; null s'il n'y en a pas.
  Future<Module?> moduleCourant(int coursId) async {
    for (final m in await DepotModules(_base).lister(coursId)) {
      if (m.etatPreparation != EtatPreparation.genere && await aDeLaPlace(m.id)) return m;
    }
    return null;
  }

  /// Où va le mot quand le module [moduleId] est plein (CA-6).
  Future<Suivant> suivant(int moduleId, {bool sujet = false}) async {
    final liste = await DepotModules(_base).lister(await _coursDe(moduleId));
    final i = liste.indexWhere((m) => m.id == moduleId);
    final prochain = i + 1 < liste.length ? liste[i + 1] : null;
    if (prochain != null &&
        prochain.etatPreparation != EtatPreparation.genere &&
        await aDeLaPlace(prochain.id, sujet: sujet)) {
      return Suivant(module: prochain, nom: prochain.nom);
    }
    final pris = {for (final m in liste) m.nom.trim().toLowerCase()};
    var nom = nomSuivant(liste[i].nom);
    while (pris.contains(nom.toLowerCase())) {
      nom = nomSuivant(nom);
    }
    return Suivant(nom: nom);
  }

  /// Crée le module suivant, à la fin du cours (CA-6).
  Future<Module> creerSuivant(int moduleId, {bool sujet = false}) async => DepotModules(_base).creer(
    coursId: await _coursDe(moduleId),
    nom: (await suivant(moduleId, sujet: sujet)).nom,
  );

  Future<int> _coursDe(int moduleId) async =>
      (await _base.query(
            'module',
            columns: ['cours_id'],
            where: 'module_id = ?',
            whereArgs: [moduleId],
          )).single['cours_id']!
          as int;

  /// Le sens voulu, d'après le contenu « mot : sens » (T-17).
  static String? _sens(String mot, String contenu) =>
      contenu.startsWith('$mot : ') ? contenu.split('\n').first.substring(mot.length + 3) : null;

  static String? _phrase(String contenu) => contenu.split('\n').elementAtOrNull(1);
}
