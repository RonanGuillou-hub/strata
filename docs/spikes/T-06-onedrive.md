# Spike T-06 : import d'un fichier OneDrive

23 novembre 2026, dans la journée prévue. Décision visée : DT-05 (les ressources arrivent par OneDrive et le sélecteur de fichiers d'Android).

Un **spike** est une investigation technique courte et limitée dans le temps ; son code est jetable et n'entre pas dans l'application.

## Question

Depuis l'application, le sélecteur de fichiers d'Android permet-il de choisir un PDF ou un notebook rangé dans OneDrive, et de lire son contenu ?

## Réponse courte

**Oui, sans aucun code propre à OneDrive.** L'application OneDrive, installée sur le téléphone, se déclare comme un emplacement du sélecteur de fichiers d'Android. Strata ouvre ce sélecteur avec le paquet **`file_picker`** (13.4.1) ; au moment du choix, OneDrive télécharge le fichier et le paquet en remet une copie à l'application, qui le lit comme un fichier local. Pas de compte Microsoft, de clé d'accès ni d'appel internet dans Strata.

Un piège : **Android ne connaît pas l'extension `.ipynb`**. Avec un filtre « PDF et notebook », seul le filtre PDF s'applique et les notebooks ne sont pas choisissables. Strata ouvrira donc le sélecteur **sans filtre** et contrôlera l'extension après le choix.

## Matériel

- Galaxy A55 (Android 17), application OneDrive connectée au compte de l'utilisateur.
- Fichiers déposés dans OneDrive depuis le PC, sans les rendre disponibles hors connexion sur le téléphone : les PDF et le notebook du spike T-07 (`strata/import/`, hors dépôt), dont le PDF scanné.
- Prototype : `strata/spikes/t06_onedrive/` (application Flutter jetable, deux boutons « Choisir (filtre PDF et notebook) » et « Choisir (sans filtre) », qui lit le fichier choisi et affiche pages et caractères d'un PDF, cellules et titres d'un notebook).

## Résultats par critère

| Critère | Résultat |
|---|---|
| CA-1 OneDrive parmi les emplacements du sélecteur | ✅ Le sélecteur d'Android a démarré le fournisseur de fichiers de OneDrive (`com.microsoft.skydrive.content.StorageAccessProvider`, journal du téléphone) ; les trois fichiers ont été choisis dans OneDrive |
| CA-2 un PDF présent seulement dans OneDrive est lu | ✅ `02-What_is_preprocessing.pdf` (728 Ko) : 9 pages, 15 315 caractères, début du texte lisible ; OneDrive télécharge le fichier pendant le choix, puis la lecture par l'application prend 34 ms. Le notebook (21 Ko) donne 33 cellules et 13 titres, comme sur le PC (T-07). Le PDF scanné (601 Ko) : 3 pages, 0 caractère, « pas de texte exploitable » |
| CA-3 conclusion écrite | ✅ ce document |
| CA-4 DT-05 « Décidé » | ✅ conclusion acceptée le 23 novembre 2026 ; DT-05 décidée dans le cahier des charges 0.22 |

Mesures sur le téléphone (application en mode débogage, plus lent que la version installée) : extraction du texte du PDF de 9 pages en 0,7 s, du PDF scanné en 1,2 s.

Avec le filtre « PDF et notebook », **le notebook était grisé à l'écran** (constaté par l'utilisateur). Le journal du paquet en donne la raison : « Custom file type 'ipynb' has no known mime type and will not be filtered by the system picker. The mime types were detected as [application/pdf] ».

## Solution retenue (pour US-03)

1. **On choisit d'abord le type de ressource**, puis le fichier. La page d'ajout montre une rangée de boutons ronds, un par type de ressource (idée de l'utilisateur, sur le modèle des filtres de documents de OneDrive) : dans la première version, « PDF » et « Notebook » (RG-04). La liste vient de la table `type_ressource` : un type ajouté plus tard (partie 9 du cahier) aura son bouton sans changer l'écran. Icônes génériques de la charte, pas les logos des éditeurs (Word, Excel…).
2. Le bouton ouvre le sélecteur d'Android par `file_picker` :
   - **PDF** : filtre « application/pdf » (`FileType.custom`, `['pdf']`) ; les autres fichiers sont grisés, l'erreur de format devient impossible ;
   - **Notebook** : **sans filtre** (`FileType.any`), puisque Android ne connaît pas `.ipynb` ; après le choix, une extension autre que `.ipynb` est refusée avec la liste des formats acceptés (US-03 CA-4).
3. Le contenu est lu une seule fois, au moment de l'ajout, puis découpé en sections (règles du spike T-07). Strata garde le texte et les sections dans sa base : il n'a pas besoin de rouvrir le fichier OneDrive plus tard, donc pas de droit d'accès permanent à demander.
4. La copie remise par le paquet (dossier cache de l'application) est supprimée après la lecture.

## Points d'attention

- **Il faut internet au moment de l'ajout** d'un fichier qui n'est pas sur le téléphone : OneDrive le télécharge pendant le choix. Sans réseau, OneDrive affiche son propre message d'erreur. La révision, elle, reste possible hors ligne (le texte est déjà dans la base).
- Le sélecteur montre aussi Google Drive, les téléchargements, etc. : rien n'oblige à passer par OneDrive. DT-05 parle de OneDrive parce que c'est l'emplacement de l'utilisateur, pas parce que Strata en dépend.
- Le choix d'un fichier d'un autre format (critère 4 de US-03) n'a pas été essayé dans ce spike ; le contrôle de l'extension est du code ordinaire, testé dans US-03.
- Licence de `file_picker` : MIT (libre).

## Effets sur le backlog et le cahier des charges

- **DT-05** passe de « À vérifier » à « Décidé » : sélecteur de fichiers d'Android par le paquet `file_picker`, ouvert après le choix du type de ressource (filtre PDF ; sans filtre pour le notebook, extension contrôlée après le choix) ; OneDrive fournit ses fichiers par ce sélecteur, sans code propre.
- **US-03** : CA-1 à reformuler (« j'appuie sur « Ajouter une ressource », je choisis le type, puis le sélecteur s'ouvre ») ; CA-4 ne concerne plus que le notebook ; lire et découper le fichier au moment de l'ajout.
- **Cahier des charges, écran 3 (Module)** : la rangée de boutons par type de ressource est à décrire avec US-03.
