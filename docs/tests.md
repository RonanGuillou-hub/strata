# Tests de Strata

Mis en place par T-03. Règle du projet : **test d'abord**. Chaque critère d'acceptation du backlog devient au moins un test automatique, écrit avant le code.

## Trois sortes de tests

| Sorte | Ce qu'elle vérifie | Où | Où elle tourne |
|---|---|---|---|
| Test unitaire | une règle ou un fichier, sans écran (`test(…)`) | `test/regles/`, `test/donnees/`, `test/socle/` | sur le PC, en quelques millisecondes |
| Test d'écran | un écran dessiné en mémoire, sans téléphone (`testWidgets(…)`) | `test/ecrans/` | sur le PC |
| Test de bout en bout | la vraie application, lancée sur le téléphone (`testWidgets(…)` avec `integration_test`) | `integration_test/` | sur le téléphone relié |

`test/` reprend la découpe de `lib/` (theme, ecrans, regles, donnees) ; `test/socle/` vérifie les fichiers du projet (polices, icône, version d'Android, convention de nommage).

## Convention de nommage

Le nom de chaque test commence par la référence de ce qu'il couvre, puis « : » et une phrase :

```
US-12 CA-2 : la séance s'arrête après 20 cartes
T-02 DT-02 : l'application demande Android 13 ou plus récent (API 33)
```

- Story : `T-xx` (épic 0) ou `US-xx`.
- Puis le critère `CA-x`, ou l'exigence ou la décision visée : `DT-xx`, `ENF-xx`, `RG-xx`.
- Apostrophe typographique ’ dans les noms (l’accueil) : le nom est entre apostrophes droites dans le code.

Le test `T-03 CA-2` (`test/socle/convention_test.dart`) fait échouer la suite si un test ne respecte pas la convention.

Trouver les tests d'une référence :

```bash
scripts/chercher-tests.sh "US-12 CA-2"
```

## Ce qu'un test d'écran vérifie

Un test d'écran vérifie ce que l'utilisateur peut faire et lire, un ordre (« au-dessus de ») ou une taille d'appui (48 dp). Il ne vérifie ni un écart au pixel ni une hauteur exacte : il casserait à chaque retouche sans trouver de défaut (T-19).

## Commandes

| But | Commande |
|---|---|
| Tests unitaires et d'écran, avec la couverture du code | `scripts/tests.sh` |
| La même suite sans la couverture, plus rapide (avant un commit) | `scripts/tests.sh --rapide` |
| Un seul fichier | `flutter test test/ecrans/accueil_test.dart` |
| Tests de bout en bout sur le téléphone (déverrouillé) | `scripts/tests-telephone.sh` |
| Analyse du code | `flutter analyze` |

La **couverture du code** est la part des lignes de `lib/` exécutées au moins une fois par les tests. `scripts/tests.sh` l'affiche par fichier et au total ; le détail est dans `coverage/lcov.info` (ignoré par git). Elle sert à repérer du code oublié par les tests, pas d'objectif chiffré.

Les tests de bout en bout tournent dans l'application « Strata dev », sur leur propre base `strata_test.db`, effacée au début de chaque lancement : ils ne touchent ni la base de développement ni celle d'usage réel (T-04 CA-6). Les lancer par `scripts/tests-telephone.sh`, qui choisit cette base ; lancés autrement, ils s'arrêtent sans rien effacer. Le script passe aussi `--no-uninstall` : par défaut, `flutter test` désinstalle l'application après les tests, et il viserait `fr.strata.strata`, la version d'usage réel, avec toutes ses données. Les tests sur le PC utilisent des fichiers temporaires.

Les tests de bout en bout restent lancés à la main sur le téléphone (point ouvert PO-03). L'intégration continue (`.github/workflows/tests.yml`, T-05) lance à chaque envoi sur GitHub l'analyse puis `scripts/tests.sh` ; un test en échec y est nommé dans le résumé de l'exécution, et le badge du README passe au rouge.

Première mesure (23 novembre 2026) : 6 tests unitaires et d'écran, couverture 91,2 % ; 1 test de bout en bout, vert sur le Galaxy A55 (construction et installation : 1 min 15 environ).
