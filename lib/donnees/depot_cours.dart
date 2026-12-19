// Accès aux cours (table cours) pour les écrans : les lister, en créer un (US-01, EF-01), en modifier un (US-25),
// le régler comme cours de langue (US-49).
import 'package:sqflite/sqflite.dart';

import '../regles/alternance.dart';
import '../configuration.dart' show cartesParJourDepart, motsParJourDepart, plafondCartesMax, seuilDeblocage;
import 'depot_modules.dart' show ajusterDeblocage;
import 'depot_parametres.dart';
import 'valeurs_depart.dart' show exercicesMot, typesDeDepart, typesDocuments, typesDuMot;
import 'echelle_mot.dart' show RythmeMots;
import 'exercices_mot.dart';
import 'langues.dart';
import 'schema.dart' show maintenant;

/// Les seuils de déblocage proposés sur la fiche du cours (US-61 CA-1), en pour cent ; 0 : dès ses cartes acceptées.
const seuilsDeblocage = [0, 30, 50, 70];

/// Le seuil de déblocage du cours [coursId] : le seuil choisi, sinon 0 pour un cours de langue et 50 pour un cours
/// de ressources (US-61 CA-2). Lu sur toute la ligne : une base d'avant la version 15 (mise à jour, tests) n'a pas
/// encore la colonne, et garde 50 %.
Future<int> seuilDuCours(DatabaseExecutor base, int coursId) async =>
    DepotCours._versCours((await base.query('cours', where: 'cours_id = ?', whereArgs: [coursId])).single)
        .seuilDeblocageDuCours;

/// Les cartes par jour et le minimum de mots nouveaux du cours [coursId] (US-81 CA-2), ou null : pas un cours de
/// langue. Lu sur toute la ligne, pour une base d'avant la version 36.
Future<({int cartes, int mots})?> rythmeDuJourDuCours(DatabaseExecutor base, int coursId) async {
  final l = (await base.query('cours', where: 'cours_id = ?', whereArgs: [coursId])).firstOrNull;
  final cours = l == null ? null : DepotCours._versCours(l);
  return cours != null && cours.deLangue ? (cartes: cours.cartesParJour, mots: cours.motsParJour) : null;
}

/// Le cours du module [moduleId], avec les types de cartes de ce module s'il en a choisi (US-62) : ce que suivent sa
/// génération et les cartes prévues pour ses mots.
Future<Cours> coursPourModule(Database base, int moduleId) async {
  final m = (await base.query('module', where: 'module_id = ?', whereArgs: [moduleId])).single;
  final cours = await DepotCours(base).lire(m['cours_id']! as int);
  final choisis = (m['types_carte'] as String?)?.split(',');
  return choisis == null ? cours : cours.copie(typesChoisis: () => choisis);
}

/// Les types de cartes cochés d'un module de documents d'un cours de langue (US-97 CA-3) : les siens, sinon ceux du
/// cours.
Future<List<String>> typesDuModuleDeDocuments(Database base, int moduleId) async {
  final m = (await base.query('module', where: 'module_id = ?', whereArgs: [moduleId])).single;
  return typesDocuments(
    duModule: (m['types_carte'] as String?)?.split(','),
    duCours: (await DepotCours(base).lire(m['cours_id']! as int)).typesCarte,
  );
}

/// Les cartes au maximum du module [moduleId] (US-97 CA-9) : 100 pour un module de mots, sans réglage ; pour un module
/// de documents, le nombre choisi sur la fiche du cours, sinon celui de Paramètres.
Future<int> plafondDuModule(Database base, int moduleId) async {
  final m = (await base.query('module', where: 'module_id = ?', whereArgs: [moduleId])).single;
  final cours = await DepotCours(base).lire(m['cours_id']! as int);
  if (cours.deLangue && m['contenu'] != 'documents') return plafondCartesMax;
  return cours.plafondCartes(await DepotParametres(base).plafondCartes());
}

/// Un cours, tel que l'affichent les écrans.
class Cours {
  const Cours({
    required this.id,
    required this.nom,
    this.description,
    this.origine,
    this.creation,
    this.langueApprise,
    this.langueApprenant = langueApprenantDefaut,
    this.niveau = niveauDefaut,
    this.modele,
    this.seuilChoisi,
    this.plafondChoisi,
    this.typesChoisis,
    this.alternerTypes = false,
    this.rythmeMots,
    this.motsChoisis,
    this.cartesChoisies,
  });

  final int id;
  final String nom;
  final String? description;
  final String? origine;

  /// Date de création (bloc « Informations » de la fiche du cours, US-25 CA-2).
  final DateTime? creation;

  /// La langue que le cours sert à apprendre (code ISO 639-1), ou null : pas un cours de langue (US-49 CA-1).
  final String? langueApprise;

  /// Votre langue, celle des traductions et des éclaircissements (US-49 CA-2).
  final String langueApprenant;

  /// Le niveau du CECRL, de A1 à C2 (US-49 CA-2).
  final String niveau;

  /// La gamme du modèle de la génération, ou null : celui des Paramètres (US-49 CA-5).
  final GammeModele? modele;

  /// Le seuil de déblocage choisi sur la fiche, ou null : selon le type du cours (US-61 CA-2).
  final int? seuilChoisi;

  /// Les cartes par module choisies sur la fiche, ou null : celles de Paramètres (US-97 CA-9).
  final int? plafondChoisi;

  /// Les types de carte choisis pour chaque mot, ou null : tous les types livrés (US-57).
  final List<String>? typesChoisis;

  /// Les types alternent d'un mot à l'autre (US-64).
  final bool alternerTypes;

  /// Le rythme des mots du cours, ou null : celui des Paramètres (US-59 CA-2).
  final RythmeMots? rythmeMots;

  /// Le minimum de mots nouveaux par jour choisi sur la fiche, ou null : 3 (US-81 CA-1).
  final int? motsChoisis;

  /// Les cartes par jour choisies sur la fiche, ou null : 30 (US-81 CA-1).
  final int? cartesChoisies;

  /// Le minimum de mots nouveaux par jour d'un cours de langue, même quand les cartes à revoir sont nombreuses
  /// (US-81 CA-1).
  int get motsParJour => motsChoisis ?? motsParJourDepart;

  /// Les cartes par jour d'un cours de langue : la taille habituelle de la série du jour (US-81 CA-1).
  int get cartesParJour => cartesChoisies ?? cartesParJourDepart;

  /// Les types de carte cochés pour chaque mot, exercices compris (US-53), dans l'ordre de l'échelle. Au moins un vaut pour tout mot (US-57
  /// CA-2) : les formes seules laisseraient sans carte un mot qui n'est pas un verbe irrégulier.
  List<String> get typesCarte => [
    for (final t in typesDuMot)
      if ((typesChoisis ?? typesDeDepart).contains(t.code)) t.code,
  ];

  /// Les cartes prévues pour un mot, pour sa place dans un module (US-50 CA-6) : les types cochés, sans les formes,
  /// qui ne viennent qu'avec un verbe irrégulier.
  /// Ni les exercices, que l'application fabrique (US-53 CA-8).
  int get cartesParMot => typesPour(0).where((c) => c != 'formes' && !exercicesMot.any((e) => e.code == c)).length;

  /// Les types de carte du mot [motId] : tous ceux cochés, ou un de chaque paire s'ils alternent (US-64 CA-2).
  List<String> typesPour(int motId) => alternerTypes ? typesAlternes(typesCarte, motId) : typesCarte;

  /// La rétention qu'un module doit atteindre pour débloquer le suivant (US-61) : 0 (dès ses cartes acceptées) pour
  /// un cours de langue, 50 % pour un cours de ressources, sauf choix sur la fiche.
  int get seuilDeblocageDuCours => seuilChoisi ?? (deLangue ? 0 : seuilDeblocage);

  /// Les cartes générées au maximum par module de documents : le choix de la fiche, sinon [plafondParametres], cours de
  /// langue compris (US-97 CA-9).
  int plafondCartes(int plafondParametres) => plafondChoisi ?? plafondParametres;

  /// Le type de cours (US-49 CA-1) : « Langue » s'il a une langue apprise, sans colonne de plus.
  bool get deLangue => langueApprise != null;

  /// Les mêmes réglages, avec une autre langue apprise ; apprendre la langue qui était la vôtre remet votre langue
  /// au français (US-49 CA-3).
  Cours avecLangueApprise(String? code) => copie(
    langueApprise: () => code,
    langueApprenant: code != null && langueApprenant == code ? langueApprenantDefaut : langueApprenant,
  );

  /// Une copie dont seuls les réglages donnés changent ; [langueApprise] et [modele] sont passés par une fonction,
  /// pour pouvoir les remettre à null.
  Cours copie({
    String? Function()? langueApprise,
    String? langueApprenant,
    String? niveau,
    GammeModele? Function()? modele,
    int? Function()? seuilChoisi,
    int? Function()? plafondChoisi,
    List<String>? Function()? typesChoisis,
    bool? alternerTypes,
    RythmeMots? Function()? rythmeMots,
    int? motsChoisis,
    int? cartesChoisies,
  }) => Cours(
    id: id,
    nom: nom,
    description: description,
    origine: origine,
    creation: creation,
    langueApprise: langueApprise == null ? this.langueApprise : langueApprise(),
    langueApprenant: langueApprenant ?? this.langueApprenant,
    niveau: niveau ?? this.niveau,
    modele: modele == null ? this.modele : modele(),
    seuilChoisi: seuilChoisi == null ? this.seuilChoisi : seuilChoisi(),
    plafondChoisi: plafondChoisi == null ? this.plafondChoisi : plafondChoisi(),
    typesChoisis: typesChoisis == null ? this.typesChoisis : typesChoisis(),
    alternerTypes: alternerTypes ?? this.alternerTypes,
    rythmeMots: rythmeMots == null ? this.rythmeMots : rythmeMots(),
    motsChoisis: motsChoisis ?? this.motsChoisis,
    cartesChoisies: cartesChoisies ?? this.cartesChoisies,
  );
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

  /// Le jour, puis le numéro du cours : une horloge qui recule un peu n'inverse pas deux cours.
  static const _ordreCreation = 'substr(date_creation, 1, 10), cours_id';

  /// Les cours non archivés, dans l'ordre de leur création (US-71 CA-4), le même sur tous les écrans.
  Future<List<Cours>> lister() async {
    final lignes = await _base.query('cours', where: 'archive = 0', orderBy: _ordreCreation);
    return lignes.map(_versCours).toList();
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

  /// Règle la langue apprise (US-49 CA-1) ; null : plus un cours de langue, votre langue et le niveau gardés
  /// (CA-2). Apprendre la langue qui était la vôtre remet votre langue au français.
  Future<Cours> reglerLangueApprise(int id, String? code) async =>
      enregistrerReglages(id, (await lire(id)).avecLangueApprise(code));

  /// Règle votre langue (US-49 CA-2).
  Future<Cours> reglerLangueApprenant(int id, String code) => _regler(id, {'langue_apprenant': code});

  /// Règle le niveau du CECRL (US-49 CA-2) ; il vaut pour les prochaines cartes (CA-5).
  Future<Cours> reglerNiveau(int id, String code) => _regler(id, {'niveau': code});

  /// Règle la gamme du modèle ; null : celui des Paramètres (US-49 CA-4).
  Future<Cours> reglerModele(int id, GammeModele? gamme) => _regler(id, {'modele': gamme?.name});

  /// Enregistre d'un coup les réglages de [reglages] sur le cours [id] (langue, modèle, seuil de déblocage, cartes
  /// par module) : un choix de la fiche, « Annuler » de la notification, ou les choix d'un nouveau cours à sa
  /// création (US-49 CA-6). Le déblocage est ajusté aussitôt : un seuil baissé débloque les modules qui y ont droit
  /// (US-61 CA-3).
  Future<Cours> enregistrerReglages(int id, Cours reglages) => _regler(id, {
    'langue_apprise': reglages.langueApprise,
    'langue_apprenant': reglages.langueApprenant,
    'niveau': reglages.niveau,
    'modele': reglages.modele?.name,
    'seuil_deblocage': reglages.seuilChoisi,
    'plafond_cartes': reglages.plafondChoisi,
    'types_carte': reglages.typesChoisis?.join(','),
    'alterner_types': reglages.alternerTypes ? 1 : 0,
    'rythme_mots': reglages.rythmeMots?.name,
    'mots_par_jour': reglages.motsChoisis,
    'cartes_par_jour': reglages.cartesChoisies,
  });

  Future<Cours> _regler(int id, Map<String, Object?> valeurs) async {
    await _base.transaction((txn) async {
      await txn.update('cours', valeurs, where: 'cours_id = ?', whereArgs: [id]);
      await txn.rawUpdate('UPDATE cours SET date_modification = $maintenant WHERE cours_id = ?', [id]);
      // Un exercice coché vaut aussi pour les mots déjà acceptés : il ne coûte rien (US-53 CA-8).
      await fabriquerExercices(txn, coursId: id);
      await ajusterDeblocage(txn, id);
    });
    return lire(id);
  }

  /// Le plafond de cartes par module de Paramètres : les cartes par module d'un cours de ressources qui n'en a pas
  /// choisi (US-61 CA-5).
  Future<int> plafondParametres() => DepotParametres(_base).plafondCartes();

  /// Le rythme des mots de Paramètres, que suit un cours de langue qui n'en a pas choisi (US-59 CA-2).
  Future<RythmeMots> rythmeParametres() => DepotParametres(_base).rythmeMots();

  /// Les cours archivés (US-36 CA-3), dans l'ordre de leur création.
  Future<List<Cours>> listerArchives() async {
    final lignes = await _base.query('cours', where: 'archive = 1', orderBy: _ordreCreation);
    return lignes.map(_versCours).toList();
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
    langueApprise: l['langue_apprise'] as String?,
    langueApprenant: l['langue_apprenant'] as String? ?? langueApprenantDefaut,
    niveau: l['niveau'] as String? ?? niveauDefaut,
    modele: GammeModele.values.where((g) => g.name == l['modele']).firstOrNull,
    seuilChoisi: l['seuil_deblocage'] as int?,
    plafondChoisi: l['plafond_cartes'] as int?,
    typesChoisis: (l['types_carte'] as String?)?.split(','),
    alternerTypes: l['alterner_types'] == 1,
    rythmeMots: RythmeMots.deCode(l['rythme_mots']),
    motsChoisis: l['mots_par_jour'] as int?,
    cartesChoisies: l['cartes_par_jour'] as int?,
  );
}
