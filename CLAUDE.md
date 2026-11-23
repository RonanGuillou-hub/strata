# Strata : consignes de développement

Application Android de révision **Strata** (« apprendre par étapes ») : Flutter, Android 13 ou plus récent, SQLite, répétition espacée FSRS.

**Lire en premier `../iFastLearn/REPRISE.md`** : état d'avancement, versions, décisions. L'analyse (cahier des charges, BPMN, matrice de traçabilité) est dans `../iFastLearn/docs/`, ses règles dans `../iFastLearn/CLAUDE.md`.

## Où sont les choses
- `backlog/` : les stories en Markdown (épic 0 technique, épics A à E). **Fait foi pour le contenu** : story, critères d'acceptation, taille, dépendances, exigences (EF, RG, ENF, DT) du cahier des charges.
- `sprints/Strata - sprints.xlsx` : **fait foi pour le sprint et l'état** de chaque story (à faire, en cours, en revue, terminée). Feuilles : Kanban global par épic, Backlog, une feuille par sprint avec revue et rétrospective. Régénéré par `../iFastLearn/outils/build_sprints.py <backlog> <classeur>`, qui conserve le suivi saisi ; fermer Excel avant.
- Après une modification du backlog : régénérer `docs/Backlog - Strata.docx` (`build_backlog.py`) et la matrice (`build_matrice.py`) côté iFastLearn.

## Règles
- Répondre en français. Donner un avis argumenté avant tout plan ou toute action.
- Développer story par story, **test d'abord** : chaque critère d'acceptation devient au moins un test automatique, dont le nom porte la référence (`US-12 CA-2`).
- Une story est **terminée** quand ses critères sont couverts par des tests qui passent dans l'intégration continue, que les exigences non fonctionnelles concernées sont respectées, et que l'utilisateur l'a acceptée sur son téléphone. Mettre alors à jour son état dans le classeur et `../iFastLearn/REPRISE.md`.
- Agents seulement pour une recherche large, une relecture, un spike ou des stories vraiment indépendantes ; pas d'agents « par métier ».
- Commiter seulement quand l'utilisateur le demande ; messages en français.
- Vocabulaire du cahier des charges (séance, série du jour, cartes à revoir, cartes nouvelles, ressource, section, question ouverte, clé d'accès, vérifier les cartes, généré, validé, bloqué / débloqué / maîtrisé / à consolider), aussi dans le code et l'interface. « Spike », pas « étude ».
- Ne pas citer le nom de l'organisme du cours : dire « un cours écrit ».

## Environnement
VS Code connecté à WSL (Ubuntu 24.04) ; Flutter, Android SDK et `adb` installés côté WSL. Tests sur un vrai téléphone Android relié par le débogage sans fil (à valider dans T-01 ; repli : câble USB avec `usbipd-win`).
