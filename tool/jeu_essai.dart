// Jeu d'essai complet pour le téléphone (demande de l'utilisateur du 1/12/2026, essai d'US-20) : quatre cours, des
// modules dans tous les états, et cinq semaines de séances simulées jour par jour avec la vraie logique de
// l'application (FSRS, séances, rétention, déblocages). Un module est laissé juste sous 50 % de rétention, avec des
// cartes à revoir aujourd'hui : la prochaine séance le fait passer, et débloque le suivant (US-20). Six jours de
// suite jusqu'à hier : la séance d'aujourd'hui est la 7e, et double les flammes (US-93).
//
// Usage (sur le PC, base écrite dans un fichier) :
//   STRATA_JEU_SORTIE=/chemin/strata.db flutter test tool/jeu_essai.dart
// STRATA_JEU_EN_TETE=dictee,sens met ces types de cartes au début de la séance d'essai (T-20 CA-4).
// Les deux cours de langue sont dans jeu_langue.dart.
// Le fichier n'est pas un test (son nom ne finit pas par _test.dart) : seule cette commande le lance.
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strata/donnees/base_strata.dart';
import 'package:strata/donnees/depot_cours.dart';
import 'package:strata/donnees/depot_generations.dart';
import 'package:strata/donnees/depot_modules.dart';
import 'package:strata/donnees/depot_ressources.dart';
import 'package:strata/donnees/depot_seances.dart';
import 'package:strata/donnees/depot_verification.dart';
import 'package:strata/donnees/lecture_ressources.dart';
import 'package:strata/regles/repetition_espacee.dart';

import 'jeu_langue.dart';

/// Une carte du jeu : section (indice), QCM ou question ouverte, palier.
typedef Carte = ({int s, String q, String r, List<String>? p, String palier, String e});

/// Un module : ses sections (titre, contenu) et ses cartes ; [etat] : 'valide', 'genere' ou 'preparation'.
typedef ModuleJeu = ({String nom, String fichier, List<(String, String)> sections, List<Carte> cartes, String etat});

Carte qcm(int s, String q, String r, List<String> autres, String e, {String palier = 'intermediaire'}) =>
    (s: s, q: q, r: r, p: [r, ...autres], palier: palier, e: e);
Carte ouverte(int s, String q, String r, String e, {String palier = 'simple'}) =>
    (s: s, q: q, r: r, p: null, palier: palier, e: e);

final cours = <(String, String, double, List<ModuleJeu>)>[
  (
    'Machine learning',
    'Bases de l’apprentissage automatique : préparation des données, régressions, arbres de décision.',
    .85,
    [
      (
        nom: 'Numpy',
        fichier: '01-Numpy.ipynb',
        etat: 'valide',
        sections: [
          ('Tableaux', 'Un ndarray contient des éléments d’un même type. np.array([1, 2, 3]) crée un tableau.'),
          ('Opérations vectorisées', 'Les opérations s’appliquent élément par élément, sans boucle Python.'),
          ('Forme et dimensions', 'shape donne la forme ; reshape la change sans copier les données.'),
        ],
        cartes: [
          qcm(0, 'Quelle fonction crée un tableau à partir d’une liste ?', 'np.array', [
            'np.list',
            'np.table',
            'np.vector',
          ], 'np.array copie la liste dans un ndarray de type homogène.'),
          ouverte(
            0,
            'Qu’est-ce qui distingue un ndarray d’une liste Python ?',
            'Ses éléments ont tous le même type.',
            'Ce type commun permet un stockage contigu et des calculs rapides.',
          ),
          qcm(
            1,
            'Que donne np.array([1, 2]) * 2 ?',
            '[2, 4]',
            ['[1, 2, 1, 2]', 'Une erreur', '[1, 4]'],
            'La multiplication s’applique à chaque élément : c’est une opération vectorisée.',
            palier: 'simple',
          ),
          ouverte(
            1,
            'Pourquoi éviter les boucles Python sur un tableau Numpy ?',
            'Les opérations vectorisées sont bien plus rapides.',
            'Elles tournent en C, sans interpréter chaque tour.',
          ),
          qcm(
            2,
            'Que renvoie a.shape pour un tableau de 3 lignes et 4 colonnes ?',
            '(3, 4)',
            ['(4, 3)', '12', '[3, 4]'],
            'shape est un tuple : lignes, puis colonnes.',
            palier: 'simple',
          ),
          ouverte(
            2,
            'Que fait reshape(-1, 1) ?',
            'Il met le tableau en une seule colonne.',
            'Le -1 laisse Numpy calculer la dimension manquante.\n```python\nx.reshape(-1, 1)\n```',
            palier: 'intermediaire',
          ),
          qcm(
            1,
            'Quelle fonction calcule la moyenne de chaque colonne ?',
            'a.mean(axis=0)',
            ['a.mean(axis=1)', 'a.mean()', 'np.average(a, 1)'],
            'axis=0 parcourt les lignes : on obtient une valeur par colonne.',
            palier: 'expert',
          ),
          ouverte(0, 'Que contient a.dtype ?', 'Le type des éléments du tableau.', 'Par exemple int64 ou float64.'),
        ],
      ),
      (
        nom: 'Preprocessing',
        fichier: '02-Preprocessing.pdf',
        etat: 'valide',
        sections: [
          ('Train-test split', 'On sépare les données avant toute transformation, pour éviter les fuites.'),
          ('Valeurs manquantes', 'SimpleImputer remplace les valeurs manquantes par la moyenne ou la médiane.'),
          ('Standardisation', 'StandardScaler centre et réduit chaque variable.'),
        ],
        cartes: [
          qcm(0, 'À quel moment faut-il faire le train/test split ?', 'Avant toute transformation', [
            'Après l’imputation',
            'Après la standardisation',
            'Jamais',
          ], 'Ajuster une transformation sur tout le jeu ferait fuir de l’information du test vers l’entraînement.'),
          ouverte(
            0,
            'Qu’est-ce qu’une fuite de données ?',
            'Une information du jeu de test utilisée pendant l’entraînement.',
            'Le score obtenu est alors trop optimiste.',
            palier: 'intermediaire',
          ),
          qcm(
            1,
            'Quelle classe remplace les valeurs manquantes ?',
            'SimpleImputer',
            ['StandardScaler', 'OneHotEncoder', 'LabelEncoder'],
            'SimpleImputer(strategy="median") remplace par la médiane de la colonne.',
            palier: 'simple',
          ),
          ouverte(
            1,
            'Pourquoi préférer la médiane à la moyenne pour imputer ?',
            'Elle résiste aux valeurs extrêmes.',
            'Une seule valeur aberrante déplace la moyenne, pas la médiane.',
          ),
          qcm(2, 'Que fait StandardScaler ?', 'Il centre et réduit chaque variable', [
            'Il ramène chaque variable entre 0 et 1',
            'Il supprime les valeurs aberrantes',
            'Il encode les catégories',
          ], 'Après transformation, chaque variable a une moyenne de 0 et un écart-type de 1.'),
          ouverte(
            2,
            'Sur quelles données ajuste-t-on le StandardScaler ?',
            'Sur le jeu d’entraînement seulement.',
            'On applique ensuite la même transformation au jeu de test.\n```python\nscaler.fit(X_train)\n```',
          ),
          qcm(
            2,
            'Quelle méthode applique un scaler déjà ajusté ?',
            'transform',
            ['fit', 'predict', 'score'],
            'fit_transform ajuste puis transforme : à réserver au jeu d’entraînement.',
            palier: 'simple',
          ),
          ouverte(
            1,
            'Que fait OneHotEncoder ?',
            'Il transforme une catégorie en colonnes de 0 et de 1.',
            'Une colonne par valeur possible.',
          ),
        ],
      ),
      (
        nom: 'Régression linéaire',
        fichier: '03-Linear regressions.pdf',
        etat: 'valide',
        sections: [
          (
            'Le modèle',
            'La régression linéaire prédit une valeur continue par une combinaison linéaire des variables.',
          ),
          ('Évaluer une régression', 'MAE, MSE et R² mesurent l’écart entre prédictions et valeurs réelles.'),
          ('Surapprentissage', 'Un modèle trop complexe apprend le bruit du jeu d’entraînement.'),
        ],
        cartes: [
          qcm(1, 'Quelle mesure fait la moyenne des carrés des écarts ?', 'L’erreur quadratique moyenne (MSE)', [
            'L’erreur absolue moyenne (MAE)',
            'Le coefficient R²',
            'La précision',
          ], 'La MSE élève chaque écart au carré : les grosses erreurs pèsent bien plus que les petites.'),
          ouverte(1, 'Que vaut R² pour un modèle parfait ?', '1.', 'R² compare le modèle à la simple moyenne.'),
          qcm(
            0,
            'Que prédit une régression linéaire ?',
            'Une valeur continue',
            ['Une classe', 'Un groupe', 'Une probabilité'],
            'Pour une classe, on utilise une régression logistique.',
            palier: 'simple',
          ),
          ouverte(
            0,
            'Que représente un coefficient du modèle ?',
            'L’effet d’une variable sur la prédiction, les autres fixées.',
            'Son signe dit le sens de l’effet.',
            palier: 'intermediaire',
          ),
          qcm(
            2,
            'Quel signe trahit un surapprentissage ?',
            'Un bon score d’entraînement, un mauvais score de test',
            ['Deux mauvais scores', 'Deux bons scores', 'Un score de test meilleur'],
            'Le modèle a appris le bruit du jeu d’entraînement.',
            palier: 'expert',
          ),
          ouverte(
            2,
            'Comment réduire le surapprentissage ?',
            'Simplifier le modèle ou le régulariser.',
            'Ridge et Lasso pénalisent les grands coefficients.',
            palier: 'intermediaire',
          ),
          qcm(
            1,
            'Quelle mesure s’exprime dans l’unité de la cible ?',
            'La MAE',
            ['La MSE', 'Le R²', 'La variance'],
            'La MAE est la moyenne des écarts absolus.',
            palier: 'simple',
          ),
          ouverte(
            0,
            'Quelle méthode entraîne un modèle scikit-learn ?',
            'fit.',
            '```python\nmodel.fit(X_train, y_train)\n```',
          ),
        ],
      ),
      (
        nom: 'Régression logistique',
        fichier: '04-Logistic regression.pdf',
        etat: 'valide',
        sections: [
          ('Classer', 'La régression logistique estime la probabilité d’appartenir à une classe.'),
          ('Matrice de confusion', 'Elle croise classes prédites et classes réelles.'),
        ],
        cartes: [
          qcm(
            0,
            'Que prédit une régression logistique ?',
            'Une probabilité de classe',
            ['Une valeur continue', 'Un groupe', 'Une moyenne'],
            'Un seuil, souvent 0,5, transforme la probabilité en classe.',
            palier: 'simple',
          ),
          ouverte(
            0,
            'Quelle fonction transforme le score en probabilité ?',
            'La sigmoïde.',
            'Elle ramène tout nombre entre 0 et 1.',
          ),
          qcm(1, 'Que compte un faux positif ?', 'Un négatif prédit positif', [
            'Un positif prédit négatif',
            'Un positif bien prédit',
            'Un négatif bien prédit',
          ], 'Faux : la prédiction est fausse ; positif : elle annonçait la classe positive.'),
          ouverte(
            1,
            'Que mesure le rappel ?',
            'La part des vrais positifs retrouvés.',
            'Rappel = VP / (VP + FN).',
            palier: 'intermediaire',
          ),
          qcm(
            1,
            'Quand préférer le rappel à la précision ?',
            'Quand rater un positif coûte cher',
            ['Quand les classes sont équilibrées', 'Quand le jeu est petit', 'Jamais'],
            'Par exemple, un dépistage médical.',
            palier: 'expert',
          ),
          ouverte(
            0,
            'Que règle le paramètre C ?',
            'L’inverse de la force de régularisation.',
            'Plus C est petit, plus le modèle est contraint.',
            palier: 'expert',
          ),
        ],
      ),
      (
        nom: 'Arbres de décision',
        fichier: '05-Decision trees.pdf',
        etat: 'genere',
        sections: [
          ('Construire un arbre', 'Chaque nœud coupe les données selon la variable la plus informative.'),
          ('Profondeur', 'Un arbre trop profond surapprend.'),
        ],
        cartes: [
          qcm(0, 'Que choisit un arbre à chaque nœud ?', 'La coupe la plus informative', [
            'Une variable au hasard',
            'La première variable',
            'La moyenne',
          ], 'Il mesure la pureté avec l’entropie ou l’indice de Gini.'),
          ouverte(1, 'Que limite max_depth ?', 'La profondeur de l’arbre.', 'Un arbre moins profond surapprend moins.'),
          qcm(
            1,
            'Quel risque a un arbre très profond ?',
            'Le surapprentissage',
            ['Le sous-apprentissage', 'La lenteur de prédiction', 'Aucun'],
            'Chaque feuille finit par ne contenir qu’un exemple.',
            palier: 'simple',
          ),
          ouverte(
            0,
            'Qu’est-ce que l’indice de Gini ?',
            'Une mesure de l’impureté d’un nœud.',
            'Il vaut 0 quand toutes les observations sont de la même classe.',
            palier: 'expert',
          ),
          qcm(
            0,
            'Un arbre doit-il standardiser ses variables ?',
            'Non',
            ['Oui', 'Seulement les catégories', 'Seulement la cible'],
            'Les coupes ne dépendent que de l’ordre des valeurs.',
            palier: 'intermediaire',
          ),
        ],
      ),
      (
        nom: 'Clustering',
        fichier: '06-Clustering.pdf',
        etat: 'preparation',
        sections: [('K-means', 'K-means répartit les observations en k groupes autour de centres.')],
        cartes: [],
      ),
    ],
  ),
  (
    'Python pour la data',
    'Le langage Python et ses bibliothèques pour manipuler des données.',
    .7,
    [
      (
        nom: 'Bases du langage',
        fichier: '01-Python.ipynb',
        etat: 'valide',
        sections: [
          ('Types', 'int, float, str, bool, list, dict, tuple.'),
          ('Fonctions', 'def définit une fonction ; return renvoie une valeur.'),
        ],
        cartes: [
          qcm(
            0,
            'Quel type est modifiable ?',
            'list',
            ['tuple', 'str', 'int'],
            'On peut ajouter, retirer ou changer '
                'les éléments d’une liste.',
            palier: 'simple',
          ),
          ouverte(
            0,
            'Comment lire la valeur de la clé "nom" d’un dictionnaire d ?',
            'd["nom"].',
            'd.get("nom") renvoie None si la clé manque.',
          ),
          qcm(1, 'Que renvoie une fonction sans return ?', 'None', [
            '0',
            'Une erreur',
            'Rien du tout',
          ], 'Python renvoie None par défaut.'),
          ouverte(
            1,
            'Qu’est-ce qu’une compréhension de liste ?',
            'Une liste construite en une expression.',
            '```python\ncarres = [x * x for x in range(5)]\n```',
            palier: 'intermediaire',
          ),
          qcm(0, 'Que vaut 7 // 2 ?', '3', ['3.5', '4', '1'], '// est la division entière.', palier: 'simple'),
          ouverte(
            1,
            'À quoi sert *args ?',
            'À recevoir un nombre variable d’arguments.',
            'Ils arrivent en tuple.',
            palier: 'expert',
          ),
        ],
      ),
      (
        nom: 'Pandas',
        fichier: '02-Pandas.ipynb',
        etat: 'valide',
        sections: [
          ('DataFrame', 'Un DataFrame est un tableau à colonnes nommées.'),
          ('Sélection', 'loc sélectionne par étiquette, iloc par position.'),
          ('Regroupement', 'groupby regroupe les lignes pour les agréger.'),
        ],
        cartes: [
          qcm(
            1,
            'Quelle méthode sélectionne par position ?',
            'iloc',
            ['loc', 'at', 'query'],
            'loc utilise les étiquettes, iloc les positions.',
            palier: 'simple',
          ),
          ouverte(
            0,
            'Comment lire un fichier CSV avec Pandas ?',
            'pd.read_csv.',
            '```python\ndf = pd.read_csv("x.csv")\n```',
          ),
          qcm(2, 'Que fait df.groupby("ville")["prix"].mean() ?', 'La moyenne des prix par ville', [
            'Le prix moyen global',
            'Le nombre de villes',
            'Le tri par ville',
          ], 'groupby forme un groupe par ville, puis mean agrège chaque groupe.'),
          ouverte(0, 'Que donne df.shape ?', 'Le nombre de lignes et de colonnes.', 'Un tuple (lignes, colonnes).'),
          qcm(
            0,
            'Comment compter les valeurs manquantes par colonne ?',
            'df.isna().sum()',
            ['df.count()', 'df.na()', 'df.missing()'],
            'isna marque les manquants, sum les compte colonne par colonne.',
            palier: 'intermediaire',
          ),
          ouverte(
            2,
            'Que fait merge ?',
            'Il joint deux DataFrames sur une ou plusieurs colonnes.',
            'Comme une jointure SQL.',
            palier: 'intermediaire',
          ),
        ],
      ),
      (
        nom: 'Visualisation',
        fichier: '03-Matplotlib.ipynb',
        etat: 'valide',
        sections: [('Matplotlib', 'plt.plot trace une courbe, plt.scatter un nuage de points.')],
        cartes: [
          qcm(
            0,
            'Quelle fonction trace un nuage de points ?',
            'plt.scatter',
            ['plt.plot', 'plt.bar', 'plt.hist'],
            'scatter place un point par observation.',
            palier: 'simple',
          ),
          ouverte(
            0,
            'Quel graphique montre la distribution d’une variable ?',
            'Un histogramme.',
            'plt.hist(x, bins=20)',
          ),
          qcm(
            0,
            'Que fait plt.show() ?',
            'Il affiche la figure',
            ['Il l’enregistre', 'Il l’efface', 'Rien'],
            'savefig l’enregistre.',
            palier: 'simple',
          ),
          ouverte(0, 'Pourquoi nommer les axes ?', 'Pour que le graphique se lise seul.', 'plt.xlabel, plt.ylabel.'),
        ],
      ),
    ],
  ),
  (
    'SQL',
    'Interroger une base de données relationnelle.',
    .92,
    [
      (
        nom: 'Requêtes simples',
        fichier: '01-SELECT.pdf',
        etat: 'valide',
        sections: [
          ('SELECT', 'SELECT choisit les colonnes, FROM la table, WHERE filtre les lignes.'),
          ('Tri et limite', 'ORDER BY trie, LIMIT limite le nombre de lignes.'),
        ],
        cartes: [
          qcm(
            0,
            'Quelle clause filtre les lignes ?',
            'WHERE',
            ['ORDER BY', 'GROUP BY', 'SELECT'],
            'WHERE s’applique avant le regroupement.',
            palier: 'simple',
          ),
          ouverte(
            1,
            'Comment trier du plus grand au plus petit ?',
            'ORDER BY colonne DESC.',
            'ASC est l’ordre par défaut.',
          ),
          qcm(
            0,
            'Que fait SELECT DISTINCT ville ?',
            'Il liste chaque ville une fois',
            ['Il compte les villes', 'Il trie les villes', 'Il supprime les villes'],
            'DISTINCT retire les doublons.',
            palier: 'simple',
          ),
          ouverte(1, 'Comment ne garder que 10 lignes ?', 'LIMIT 10.', 'À la fin de la requête.'),
          qcm(0, 'Comment tester une valeur manquante ?', 'IS NULL', [
            '= NULL',
            '== NULL',
            'IS EMPTY',
          ], 'NULL n’est égal à rien, pas même à NULL.'),
        ],
      ),
      (
        nom: 'Jointures',
        fichier: '02-JOIN.pdf',
        etat: 'valide',
        sections: [
          ('INNER JOIN', 'Garde les lignes qui ont une correspondance dans les deux tables.'),
          ('LEFT JOIN', 'Garde toutes les lignes de la table de gauche.'),
        ],
        cartes: [
          qcm(0, 'Quelle jointure ne garde que les correspondances ?', 'INNER JOIN', [
            'LEFT JOIN',
            'FULL JOIN',
            'CROSS JOIN',
          ], 'Les lignes sans correspondance disparaissent.'),
          ouverte(
            1,
            'Que contient une ligne de gauche sans correspondance dans un LEFT JOIN ?',
            'NULL dans les colonnes de droite.',
            'La ligne est gardée, complétée par des NULL.',
            palier: 'intermediaire',
          ),
          qcm(
            1,
            'Combien de lignes donne un LEFT JOIN au minimum ?',
            'Autant que la table de gauche',
            ['Autant que la table de droite', 'Zéro', 'Une'],
            'Chaque ligne de gauche apparaît au moins une fois.',
            palier: 'expert',
          ),
          ouverte(
            0,
            'Sur quoi porte la clause ON ?',
            'La condition qui relie les deux tables.',
            '```sql\nFROM a JOIN b ON a.id = b.a_id\n```',
          ),
        ],
      ),
    ],
  ),
  (
    'Statistiques',
    'Probabilités et statistique descriptive.',
    .8,
    [(nom: 'Probabilités', fichier: '', etat: 'preparation', sections: [], cartes: [])],
  ),
];

void main() {
  test('jeu d’essai', () async {
    final sortie = Platform.environment['STRATA_JEU_SORTIE'];
    if (sortie == null) fail('STRATA_JEU_SORTIE manque : le chemin de la base à écrire.');
    sqfliteFfiInit();
    final fichier = File(sortie);
    if (fichier.existsSync()) fichier.deleteSync();
    final base = await ouvrirBase(fabrique: databaseFactoryFfiNoIsolate, chemin: sortie);
    final hasard = Random(2026);
    final maintenant = DateTime.now();
    final aujourdhui = DateTime(maintenant.year, maintenant.month, maintenant.day, 8);
    const jours = 36;
    final debut = aujourdhui.subtract(const Duration(days: jours));
    var horloge = debut;
    final seances = DepotSeances(base, horloge: () => horloge, fsrs: RepetitionEspacee(flou: false));
    final verification = DepotVerification(base);
    final generations = DepotGenerations(base);
    final coursIds = <String, int>{};
    final justesse = <int, double>{};

    // 1. Cours, modules, ressources, cartes ; décisions et validation.
    for (final (nomCours, description, taux, modules) in cours) {
      final c = await DepotCours(base)
          .creer(nom: nomCours, description: description, origine: 'Un cours écrit, en ligne');
      coursIds[nomCours] = c.id;
      justesse[c.id] = taux;
      for (final m in modules) {
        final id = (await DepotModules(base).creer(coursId: c.id, nom: m.nom)).id;
        if (m.sections.isEmpty) continue;
        await DepotRessources(base).ajouter(
          id,
          RessourceLue(
            codeType: m.fichier.endsWith('.pdf') ? 'pdf' : 'notebook',
            nomFichier: m.fichier,
            contenu: m.sections.map((s) => s.$2).join('\n'),
            sections: [
              for (final (i, (titre, contenu)) in m.sections.indexed)
                SectionLue(rang: i + 1, niveau: 1, titre: titre, contenu: contenu),
            ],
          ),
        );
        if (m.etat == 'preparation') continue;
        final sections = await generations.sections(id);
        final g = await generations.commencer(moduleId: id, serviceIa: 'claude-opus-5-5');
        await generations.terminer(
          g,
          serviceIa: 'claude-opus-5-5',
          cartes: [
            for (final k in m.cartes)
              CarteGeneree(
                section: sections[k.s],
                type: k.p == null ? 'question_ouverte' : 'qcm',
                question: k.q,
                reponse: k.r,
                propositions: k.p == null ? null : ([...k.p!]..shuffle(hasard)),
                palier: k.palier,
                eclaircissement: k.e,
              ),
          ],
        );
        final cartes = await base.query(
          'carte',
          columns: ['carte_id'],
          where: 'module_id = ?',
          whereArgs: [id],
          orderBy: 'carte_id',
        );
        if (m.etat == 'genere') {
          // Vérification commencée : deux acceptées, une rejetée, le reste à vérifier.
          await verification.accepter(cartes[0]['carte_id']! as int);
          await verification.accepter(cartes[1]['carte_id']! as int);
          await verification.rejeter(cartes[2]['carte_id']! as int, 'mal_formulee');
          continue;
        }
        for (final (i, l) in cartes.indexed) {
          final carteId = l['carte_id']! as int;
          // Une carte sur sept environ est rejetée, comme à une vraie vérification.
          if (i == 5 && m.cartes.length > 6) {
            await verification.rejeter(carteId, 'en_double');
          } else {
            await verification.accepter(carteId);
          }
        }
        await verification.valider(id);
      }
    }

    // 2. Cinq semaines de séances, presque chaque jour, avec la vraie logique (FSRS, déblocages).
    // Flammes (US-93) : deux jours sans séance font repartir la suite de 0, puis six jours de suite jusqu'à hier :
    // la séance d'aujourd'hui est la 7e, le gain s'anime et la bulle du doublement suit.
    for (var j = 0; j < jours; j++) {
      if (j == jours - 8 || j == jours - 7) continue;
      final suiteForcee = j >= jours - 6;
      horloge = debut.add(Duration(days: j, minutes: hasard.nextInt(120)));
      for (final coursId in coursIds.values) {
        if (!suiteForcee && hasard.nextDouble() < .2) continue; // un jour sans séance de temps en temps
        final serie = await seances.serieDuJour(coursId);
        if (serie.estVide) continue;
        final seanceId = await seances.commencer(coursId, serie);
        for (final carte in await seances.cartes(serie.ids)) {
          horloge = horloge.add(Duration(seconds: 8 + hasard.nextInt(30)));
          final juste = hasard.nextDouble() < justesse[coursId]!;
          final duree = Duration(seconds: 8 + hasard.nextInt(30));
          if (carte.qcm) {
            final choix = juste ? carte.reponse : carte.propositions.firstWhere((p) => p != carte.reponse);
            await seances.repondreQcm(seanceId: seanceId, carte: carte, choix: choix, duree: duree);
          } else {
            await seances.repondreOuverte(
              seanceId: seanceId,
              carte: carte,
              etoiles: juste ? (hasard.nextBool() ? 3 : 4) : 1,
              duree: duree,
            );
          }
        }
        await seances.terminer(seanceId);
      }
    }

    // Les jours de la suite sans carte à revoir reçoivent une courte séance d'une carte, pour que la suite tienne.
    final uneCarte = (await base.rawQuery(
      'SELECT c.carte_id, m.cours_id FROM carte c JOIN module m ON m.module_id = c.module_id '
      "WHERE m.etat_preparation = 'valide' ORDER BY c.carte_id LIMIT 1",
    )).single;
    for (var j = jours - 6; j < jours; j++) {
      final jour = debut.add(Duration(days: j));
      final date = '${jour.year}-${jour.month.toString().padLeft(2, '0')}-${jour.day.toString().padLeft(2, '0')}';
      final deja = await base.query('seance', where: 'date_jour = ? AND date_fin IS NOT NULL', whereArgs: [date]);
      if (deja.isNotEmpty) continue;
      final id = await base.insert('seance', {
        'cours_id': uneCarte['cours_id'],
        'date_jour': date,
        'date_debut': '${date}T07:00:00.000Z',
        'date_fin': '${date}T07:02:00.000Z',
        'serie': '[${uneCarte['carte_id']}]',
        'nb_cartes_prevues': 1,
        'nb_cartes_revisees': 1,
        'comptee': 1,
      });
      await base.insert('revision', {
        'carte_id': uneCarte['carte_id'],
        'seance_id': id,
        'resultat': 'bien',
        'duree_secondes': 20,
      });
    }

    // 3. US-20 : en Machine learning, le dernier module débloqué dont le suivant est bloqué est réglé juste sous 50 %,
    // avec deux cartes à revoir aujourd'hui qui, justes, passeront au-dessus de 21 jours (retenues durablement).
    final ml = coursIds['Machine learning']!;
    final modules = await DepotModules(base).lister(ml);
    Module? cible;
    for (final (i, m) in modules.indexed) {
      if (i + 1 < modules.length &&
          m.etatPreparation == EtatPreparation.valide &&
          m.etatProgression != EtatProgression.bloque &&
          modules[i + 1].etatPreparation == EtatPreparation.valide &&
          modules[i + 1].etatProgression == EtatProgression.bloque) {
        cible = m;
      }
    }
    if (cible != null) {
      final lignes = await base.rawQuery(
        '''SELECT c.carte_id, t.poids FROM carte c JOIN type_carte t USING (type_carte_id)
           WHERE c.module_id = ? AND c.decision = 'acceptee' ORDER BY t.poids DESC, c.carte_id''',
        [cible.id],
      );
      final total = lignes.fold<int>(0, (n, l) => n + (l['poids']! as int));
      // Retenues : juste sous la moitié du poids total.
      var retenu = 0;
      final retenues = <int>[];
      final autres = <int>[];
      for (final l in lignes.reversed) {
        final poids = l['poids']! as int;
        if ((retenu + poids) * 2 < total) {
          retenu += poids;
          retenues.add(l['carte_id']! as int);
        } else {
          autres.add(l['carte_id']! as int);
        }
      }
      String iso(DateTime d) => d.toUtc().toIso8601String();
      for (final id in retenues) {
        await base.update(
          'carte',
          {
            'etat_memorisation': 'revision',
            'stabilite': 40.0,
            'difficulte': 5.0,
            'date_revision': iso(aujourdhui.subtract(const Duration(days: 5))),
            'date_echeance': iso(aujourdhui.add(const Duration(days: 30))),
          },
          where: 'carte_id = ?',
          whereArgs: [id],
        );
      }
      for (final id in autres) {
        await base.update(
          'carte',
          {
            'etat_memorisation': 'revision',
            'stabilite': 30.0,
            'difficulte': 4.0,
            'date_revision': iso(aujourdhui.subtract(const Duration(days: 14))),
            'date_echeance': iso(aujourdhui.subtract(const Duration(hours: 2))),
          },
          where: 'carte_id = ?',
          whereArgs: [id],
        );
      }
      await base.transaction((txn) => ajusterDeblocage(txn, ml));
      final r = (await retentionsDe(base, ml))[cible.id]!;
      // ignore: avoid_print
      print('US-20 : « ${cible.nom} » à ${r.pourcentage} % ; ${autres.length} cartes à revoir aujourd’hui.');
    }

    // 4. Dates de création réalistes : cours et modules créés au début de la période.
    final d = debut.subtract(const Duration(days: 2)).toUtc().toIso8601String();
    await base.rawUpdate('UPDATE cours SET date_creation = ?, date_modification = ?', [d, d]);
    await base.rawUpdate('UPDATE module SET date_creation = ? WHERE date_creation > ?', [d, d]);

    // 5. Les cours de langue (T-20).
    final enTete = Platform.environment['STRATA_JEU_EN_TETE'] ?? '';
    await ajouterLangue(base, maintenant: aujourdhui, enTete: [if (enTete.isNotEmpty) ...enTete.split(',')]);
    // Les plus anciens : en tête des cours (US-71 CA-4).
    final avant = debut.subtract(const Duration(days: 3)).toUtc().toIso8601String();
    await base.rawUpdate('UPDATE cours SET date_creation = ? WHERE langue_apprise IS NOT NULL', [avant]);

    // Bilan.
    for (final e in coursIds.entries) {
      final r = await retentionsDe(base, e.value);
      for (final m in await DepotModules(base).lister(e.value)) {
        // ignore: avoid_print
        print(
          '${e.key} · ${m.nom} : ${m.etatPreparation.name}, ${m.etatProgression.name}, '
          '${r[m.id]?.pourcentage ?? '-'} %',
        );
      }
    }
    final n = (await base.rawQuery('SELECT COUNT(*) AS n FROM seance')).single['n'];
    // ignore: avoid_print
    print('$n séances.');
    await base.close();
  }, timeout: const Timeout(Duration(minutes: 5)));
}
