// La partie « langue » du jeu d'essai (T-20) : deux cours d'anglais fabriqués sans service d'IA.
//
// « 1. Séance d'essai » : une séance d'une dizaine de cartes, une de chaque type, toutes à revoir aujourd'hui. Son nom
// le met en tête des cours. « 2. Types alternés » : un cours dont les types de cartes alternent, avec un mot à
// vérifier et un mot en attente de génération.
import 'package:sqflite/sqflite.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_mots.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/donnees/valeurs_depart.dart' show typesCarteMot, typesDuMot;
import 'package:strata/regles/ecoute.dart' show debutTraduction;

const nomSeanceEssai = '1. Séance d’essai';
const nomTypesAlternes = '2. Types alternés';

/// Les types de cartes de la séance d'essai, dans son ordre : l'échelle du mot, puis les autres.
final typesDeLaSeance = [for (final t in typesDuMot) t.code, 'phrase_a_completer', 'qcm', 'question_ouverte'];

/// Un mot et de quoi écrire ses cartes ; [formes] seulement pour un verbe irrégulier. [exemples] : les phrases de la
/// reconnaissance, de la définition et des formes, avec leur traduction.
typedef MotJeu = ({
  String mot,
  String sens,
  List<String> autres,
  String definition,
  String? formes,
  List<(String, String)> exemples,
});

/// Un mot par échelon, dans l'ordre de l'échelle : le premier mot est révisé en reconnaissance, le dernier à voix haute.
const _motsEssai = <MotJeu>[
  (
    mot: 'to borrow',
    sens: 'emprunter',
    autres: ['to lend', 'to steal', 'to buy'],
    definition: 'to take something and give it back later',
    formes: null,
    exemples: [
      ('Can I borrow your pen?', 'Puis-je emprunter ton stylo ?'),
      ('She borrowed a book from the library.', 'Elle a emprunté un livre à la bibliothèque.'),
    ],
  ),
  (
    mot: 'reliable',
    sens: 'fiable',
    autres: ['careful', 'generous', 'patient'],
    definition: 'that you can trust',
    formes: null,
    exemples: [
      ('My old car is still reliable.', 'Ma vieille voiture est encore fiable.'),
      ('We need a reliable person for this job.', 'Il nous faut une personne fiable pour ce travail.'),
    ],
  ),
  (
    mot: 'eager',
    sens: 'impatient, désireux',
    autres: ['tired', 'angry', 'shy'],
    definition: 'wanting to do something very much',
    formes: null,
    exemples: [
      ('The children are eager to start.', 'Les enfants ont hâte de commencer.'),
      ('He was eager to meet her parents.', 'Il avait hâte de rencontrer ses parents.'),
    ],
  ),
  (
    mot: 'to wear',
    sens: 'porter (un vêtement)',
    autres: ['to carry', 'to dress', 'to hold'],
    definition: 'to have clothes on your body',
    formes: 'wore, worn',
    exemples: [
      ('She wears a red hat.', 'Elle porte un chapeau rouge.'),
      ('You should wear a coat today.', 'Tu devrais porter un manteau aujourd’hui.'),
      ('He wore a tie yesterday.', 'Il portait une cravate hier.'),
    ],
  ),
  (
    mot: 'to catch',
    sens: 'attraper',
    autres: ['to throw', 'to drop', 'to push'],
    definition: 'to take hold of something that is moving',
    formes: 'caught, caught',
    exemples: [
      ('Try to catch the ball.', 'Essaie d’attraper le ballon.'),
      ('The cat caught a mouse last night.', 'Le chat a attrapé une souris la nuit dernière.'),
      ('I have never caught a fish.', 'Je n’ai jamais attrapé de poisson.'),
    ],
  ),
  (
    mot: 'to build',
    sens: 'construire',
    autres: ['to break', 'to paint', 'to sell'],
    definition: 'to make something by putting parts together',
    formes: 'built, built',
    exemples: [
      ('They want to build a house.', 'Ils veulent construire une maison.'),
      ('Birds build their nests in spring.', 'Les oiseaux construisent leur nid au printemps.'),
      ('My grandfather built this bridge in 1950.', 'Mon grand-père a construit ce pont en 1950.'),
    ],
  ),
  (
    mot: 'narrow',
    sens: 'étroit',
    autres: ['wide', 'deep', 'high'],
    definition: 'small from one side to the other',
    formes: null,
    exemples: [
      ('The street is too narrow for a bus.', 'La rue est trop étroite pour un bus.'),
      ('We walked along a narrow path.', 'Nous avons marché sur un sentier étroit.'),
    ],
  ),
  (
    mot: 'hill',
    sens: 'colline',
    autres: ['valley', 'river', 'field'],
    definition: 'a raised area of land, lower than a mountain',
    formes: null,
    exemples: [
      ('We climbed the hill before sunset.', 'Nous avons gravi la colline avant le coucher du soleil.'),
      ('The farmer has forty sheep on the hill.', 'Le fermier a quarante moutons sur la colline.'),
    ],
  ),
];

const _motsAlternes = <MotJeu>[
  (
    mot: 'to teach',
    sens: 'enseigner',
    autres: ['to learn', 'to study', 'to read'],
    definition: 'to help someone learn something',
    formes: 'taught, taught',
    exemples: [
      ('She teaches music to children.', 'Elle enseigne la musique aux enfants.'),
      ('My uncle teaches history in Paris.', 'Mon oncle enseigne l’histoire à Paris.'),
      ('Who taught you to swim?', 'Qui t’a appris à nager ?'),
    ],
  ),
  (
    mot: 'crowded',
    sens: 'bondé',
    autres: ['empty', 'quiet', 'clean'],
    definition: 'full of people',
    formes: null,
    exemples: [
      ('The train was crowded this morning.', 'Le train était bondé ce matin.'),
      ('I don’t like crowded shops.', 'Je n’aime pas les magasins bondés.'),
    ],
  ),
  (
    mot: 'neighbour',
    sens: 'voisin',
    autres: ['friend', 'cousin', 'guest'],
    definition: 'a person who lives next to you',
    formes: null,
    exemples: [
      ('Our neighbour has two dogs.', 'Notre voisin a deux chiens.'),
      ('The neighbours complained about the noise.', 'Les voisins se sont plaints du bruit.'),
    ],
  ),
  (
    mot: 'to forget',
    sens: 'oublier',
    autres: ['to remember', 'to miss', 'to leave'],
    definition: 'to fail to remember something',
    formes: 'forgot, forgotten',
    exemples: [
      ('Don’t forget your keys.', 'N’oublie pas tes clés.'),
      ('I always forget his name.', 'J’oublie toujours son nom.'),
      ('She has forgotten her umbrella again.', 'Elle a encore oublié son parapluie.'),
    ],
  ),
  (
    mot: 'cheap',
    sens: 'bon marché',
    autres: ['expensive', 'heavy', 'rare'],
    definition: 'that costs little money',
    formes: null,
    exemples: [
      ('This hotel is cheap and clean.', 'Cet hôtel est bon marché et propre.'),
      ('We found a cheap flight to Rome.', 'Nous avons trouvé un vol bon marché pour Rome.'),
    ],
  ),
  (
    mot: 'to hide',
    sens: 'cacher',
    autres: ['to show', 'to find', 'to lose'],
    definition: 'to put something where nobody can see it',
    formes: 'hid, hidden',
    exemples: [
      ('The dog hides under the bed.', 'Le chien se cache sous le lit.'),
      ('They hide the presents every year.', 'Ils cachent les cadeaux chaque année.'),
      ('He hid the letter in a drawer.', 'Il a caché la lettre dans un tiroir.'),
    ],
  ),
];

const MotJeu _motAVerifier = (
  mot: 'stubborn',
  sens: 'têtu',
  autres: ['gentle', 'lazy', 'brave'],
  definition: 'who refuses to change his or her mind',
  formes: null,
  exemples: [
    ('My brother is very stubborn.', 'Mon frère est très têtu.'),
    ('A stubborn child never gives up.', 'Un enfant têtu n’abandonne jamais.'),
  ],
);

const _sujet = 'present perfect ou past simple';

/// Phrase à compléter, réponse, autres réponses admises, explication.
const _phrasesSujet = <(String, String, List<String>, String)>[
  ('She ___ (live) here since 2019.', 'has lived', ['’s lived'], '« since » + une date : present perfect.'),
  ('We ___ (see) that film last week.', 'saw', [], '« last week », un moment passé et fini : past simple.'),
  ('I ___ (never / eat) sushi.', 'have never eaten', ['’ve never eaten'], 'Une expérience de vie : present perfect.'),
];

/// Ajoute les deux cours de langue à la [base]. [enTete] : les types de cartes à mettre au début de la séance d'essai
/// (T-20 CA-4), dans cet ordre.
Future<void> ajouterLangue(Database base, {required DateTime maintenant, List<String> enTete = const []}) async {
  for (final type in enTete) {
    if (!typesDeLaSeance.contains(type)) {
      throw ArgumentError('Type de carte inconnu : « $type ». Au choix : ${typesDeLaSeance.join(', ')}.');
    }
  }
  await _seanceEssai(base, maintenant, enTete);
  await _typesAlternes(base);
}

Future<void> _seanceEssai(Database base, DateTime maintenant, List<String> enTete) async {
  final cours = await _creerCours(base, nomSeanceEssai, alterner: false, types: [for (final t in typesDuMot) t.code]);
  final module = (await DepotModules(base).creer(coursId: cours.id, nom: 'Semaine 1')).id;
  final mots = [for (final m in _motsEssai) (await DepotMots(base).ajouter(module, m.mot)).id];
  final sujet = (await DepotMots(base).ajouter(module, _sujet, sujet: true)).id;
  await _generer(base, module, [for (final (i, m) in _motsEssai.indexed) ..._cartes(m, mots[i])]);
  await _generer(base, module, sujet: 'sujet', [
    for (final (phrase, reponse, autres, explication) in _phrasesSujet)
      CarteGeneree(
        motId: sujet,
        type: 'phrase_a_completer',
        question: phrase,
        phrase: phrase,
        reponse: reponse,
        autresReponses: autres,
        propositions: null,
        palier: 'intermediaire',
        eclaircissement: explication,
      ),
    // Une traduction (US-66 CA-8) : la question ouverte de la séance d'essai.
    CarteGeneree(
      motId: sujet,
      type: 'question_ouverte',
      question: '${debutTraduction}J’habite ici depuis trois ans.',
      reponse: 'I have lived here for three years.',
      propositions: null,
      palier: 'intermediaire',
      eclaircissement: '« for » + une durée : present perfect.',
    ),
  ]);
  await _accepterTout(base, module);
  final verification = DepotVerification(base);
  await verification.valider(module); // fabrique aussi les exercices des mots
  await verification.ajouterALaMain(
    module,
    qcm: true,
    question: 'Quelle est la capitale de l’Australie ?',
    reponse: 'Canberra',
    propositions: ['Sydney', 'Canberra', 'Melbourne', 'Perth'],
    eclaircissement: 'Sydney est la plus grande ville, pas la capitale.',
  );
  await verification.ajouterALaMain(
    module,
    qcm: false,
    question: 'Quand emploie-t-on « since » et « for » ?',
    reponse: '« since » avec un point de départ, « for » avec une durée.',
    eclaircissement: 'since 2019, for three years.',
  );

  // Une seule carte de chaque type à revoir aujourd'hui ; les échelons d'avant sont acquis, ceux d'après attendent.
  final cartes = await base.rawQuery(
    'SELECT c.carte_id, c.ressource_id, t.code FROM carte c JOIN type_carte t USING (type_carte_id) '
    'WHERE c.module_id = ? ORDER BY c.carte_id',
    [module],
  );
  final echelle = [for (final t in typesDuMot) t.code];
  final ordre = [
    ...enTete,
    for (final t in typesDeLaSeance)
      if (!enTete.contains(t)) t,
  ];
  final vus = <String>{};
  for (final c in cartes) {
    final code = c['code']! as String;
    final id = c['carte_id']! as int;
    final duMot = mots.indexOf(c['ressource_id'] as int? ?? -1);
    final bool aRevoir;
    if (duMot >= 0) {
      final echelon = echelle.indexOf(code);
      if (echelon > duMot) continue; // un échelon d'après : carte nouvelle
      aRevoir = echelon == duMot;
    } else {
      aRevoir = vus.add(code);
    }
    final echeance = aRevoir
        ? maintenant.subtract(Duration(days: 1, minutes: ordre.length - ordre.indexOf(code)))
        : maintenant.add(const Duration(days: 30));
    await base.update(
      'carte',
      {
        'etat_memorisation': 'revision',
        'stabilite': aRevoir ? 3.0 : 30.0,
        'difficulte': 5.0,
        'date_revision': _iso(maintenant.subtract(Duration(days: aRevoir ? 4 : 10))),
        'date_echeance': _iso(echeance),
      },
      where: 'carte_id = ?',
      whereArgs: [id],
    );
  }
}

Future<void> _typesAlternes(Database base) async {
  final cours = await _creerCours(base, nomTypesAlternes, alterner: true);
  final module = (await DepotModules(base).creer(coursId: cours.id, nom: 'Semaine 1')).id;
  final depot = DepotMots(base);
  Future<List<CarteGeneree>> ajouter(MotJeu m) async {
    final id = (await depot.ajouter(module, m.mot)).id;
    return _cartes(m, id, types: cours.typesPour(id));
  }

  await _generer(base, module, [for (final m in _motsAlternes) ...await ajouter(m)]);
  await _accepterTout(base, module);
  await DepotVerification(base).valider(module);
  await _generer(base, module, await ajouter(_motAVerifier));
  await depot.ajouter(module, 'to whisper'); // en attente de génération
}

Future<Cours> _creerCours(Database base, String nom, {required bool alterner, List<String>? types}) async {
  final depot = DepotCours(base);
  final c = await depot.creer(nom: nom, description: 'Jeu d’essai, fabriqué sans service d’IA.');
  return depot.enregistrerReglages(
    c.id,
    c.copie(langueApprise: () => 'en', niveau: 'B1', alternerTypes: alterner, typesChoisis: () => types),
  );
}

/// Les cartes d'un mot, telles que le service d'IA les écrirait (consigne « mot ») ; les exercices n'en sont pas.
List<CarteGeneree> _cartes(MotJeu m, int motId, {List<String>? types}) {
  String exemple(int i) => '${m.exemples[i].$1}\n« ${m.exemples[i].$2} »';
  return [
    for (final t in typesCarteMot)
      if ((types?.contains(t.code) ?? true) && (t.code != 'formes' || m.formes != null))
        CarteGeneree(
          motId: motId,
          type: t.code,
          question: switch (t.code) {
            'reconnaissance' => m.mot,
            'sens' => m.sens,
            'definition' => '${m.sens} (définition)',
            _ => '${m.mot} (formes)',
          },
          reponse: switch (t.code) {
            'reconnaissance' => '${m.sens}\n${exemple(0)}',
            'sens' => m.mot,
            'definition' => '${m.mot}\n${m.definition}\n${exemple(1)}',
            _ => '${m.formes}\n${exemple(2)}',
          },
          propositions: t.code == 'sens' ? [m.mot, ...m.autres] : null,
          palier: 'simple',
          eclaircissement: 'Éclaircissement du jeu d’essai pour « ${m.mot} ».',
        ),
  ];
}

Future<void> _generer(Database base, int module, List<CarteGeneree> cartes, {String sujet = 'mot'}) async {
  final depot = DepotGenerations(base);
  final g = await depot.commencer(moduleId: module, serviceIa: 'jeu d’essai', sujet: sujet);
  await depot.terminer(g, serviceIa: 'jeu d’essai', cartes: cartes);
}

Future<void> _accepterTout(Database base, int module) async {
  for (final c in await base.query('carte', where: "module_id = ? AND decision = 'a_verifier'", whereArgs: [module])) {
    await DepotVerification(base).accepter(c['carte_id']! as int);
  }
}

String _iso(DateTime d) => d.toUtc().toIso8601String();
