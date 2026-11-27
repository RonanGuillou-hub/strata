# Spike T-07 : lecture du texte d'un PDF et d'un notebook

23 novembre 2026, dans la journée prévue. Décision visée : DT-06. Règles : RG-04 (deux types de ressource : PDF contenant du texte, notebook), RG-07 (chaque carte rattachée à sa section).

Un **spike** est une investigation technique courte et limitée dans le temps ; son code est jetable et n'entre pas dans l'application.

## Question

Une bibliothèque Dart extrait-elle le texte d'un vrai PDF de cours, et peut-on le découper en sections d'après ses titres ? Un notebook se lit-il cellule par cellule, avec ses sections ?

## Réponse courte

**Oui.** La bibliothèque **`syncfusion_flutter_pdf`** (35.2.12, entièrement en Dart) extrait le texte dans le bon ordre et donne, pour chaque mot, sa taille et sa graisse : les titres se repèrent sans ambiguïté. Le notebook se lit en Dart pur (c'est du JSON). Le PDF scanné est détecté.

## Matériel

Fichiers déposés par l'utilisateur dans `strata/import/` (hors dépôt) : trois pages d'un cours écrit enregistrées en PDF avec Edge (8 à 9 pages chacune), un PDF scanné de 3 pages, deux notebooks (dont `03-Preprocessing_with_sklearn.ipynb`, même cours que le PDF « Preprocessing with sklearn »).

Prototype : `strata/spikes/t07_pdf/` (tests Flutter lancés sur le PC ; leurs sorties, qui contiennent du texte de cours, sont ignorées par git).

## Résultats par critère

| Critère | Résultat |
|---|---|
| CA-1 texte lisible, dans le bon ordre | ✅ 97,3 % à 99,8 % des mots identiques et dans le même ordre qu'une extraction de référence (PyMuPDF). Écarts : cellules de tableau, indices mathématiques (`X1` → `1X1`), symboles mathématiques dessinés par une police spéciale (illisibles, « �ౌ »), une espace en trop dans un titre (« sklear n »). Le grand titre est mieux placé que dans la référence. Temps : 0,3 à 1 s par PDF sur le PC |
| CA-2 sections conformes aux titres | ✅ Les trois PDF : toutes les sections repérées à la main sont retrouvées, avec leur niveau (titre du cours, section, sous-section), emojis compris, aucune fausse section |
| CA-3 PDF scanné détecté | ✅ 0 caractère extrait sur 3 pages : « pas de texte exploitable » |
| CA-4 notebook lu cellule par cellule, sections d'après les titres | ✅ 1 et 33 cellules lues (Markdown et code, sorties ignorées) ; sections d'après les lignes `#` ; le notebook `03` donne les mêmes sections que le PDF du même cours |

## Règles de découpage retenues (pour US-03 et US-05)

PDF :
1. Lire les lignes avec leurs mots ; **gras et taille se jugent mot par mot**, sur les mots qui contiennent des lettres (un emoji change la police d'un mot et masquait le gras de la ligne).
2. **Recoller le texte d'après l'écart réel entre les mots** (une espace seulement si l'écart dépasse 20 % de la taille de police) : sinon l'interlettrage crée de fausses espaces (« T rain »).
3. **Trier les lignes** par page, puis de haut en bas et de gauche à droite.
4. **Taille du corps** : parmi les tailles qui portent au moins 20 % des caractères, la plus grande (le code, écrit plus petit, peut être aussi abondant que le texte).
5. **Un titre est une ligne en gras plus grande que le corps** ; son niveau suit sa taille (la plus grande = niveau 1). Deux lignes de titre consécutives de même niveau forment un seul titre.
6. **Pas de texte exploitable** si moins de 50 caractères par page en moyenne : la ressource est refusée avec un message (PDF scanné).
7. **Les morceaux qui se chevauchent en hauteur forment une seule ligne** (au moins 30 % de la hauteur du plus petit) : l'indice d'une formule, écrit un peu plus bas, reste dans sa ligne au lieu de former une ligne à part ; les caractères que la police n'a pas su traduire (« � ») sont retirés. Ajout du 27 novembre 2026, après l'essai d'US-07 sur un PDF à formules (correction d'US-03).

Notebook : le fichier est du JSON ; chaque cellule Markdown ou code est lue dans l'ordre, une ligne Markdown commençant par `#` ouvre une section de niveau égal au nombre de `#` ; les sorties des cellules sont ignorées.

## Bibliothèques écartées ou non retenues

- **pdfrx** (3.1.0, moteur PDFium, licence BSD) : texte de bonne qualité attendu, mais il ne donne que la position des caractères, ni la taille de police ni le gras ; les titres seraient plus difficiles à repérer. Ses tests sur le PC demandent en plus un compilateur C (absent, et pas de sudo).
- Lire les **signets** du PDF : les PDF enregistrés par Edge n'en contiennent pas.

## Points d'attention

- **Licence de syncfusion_flutter_pdf** : ni libre ni gratuite pour tous. Elle est utilisable gratuitement sous la « Syncfusion Community License » (moins d'un million de dollars de chiffre d'affaires annuel et moins de cinq développeurs), ce qui couvre ce POC personnel ; acceptée par l'utilisateur le 23 novembre 2026. Si le projet changeait de nature, repli : pdfrx, avec un repérage des titres par la hauteur des caractères, à éprouver.
- **Formules mathématiques** : leurs symboles sont souvent illisibles dans le texte extrait. Les cartes sur des formules seront moins fiables depuis un PDF ; préférer le notebook, où les formules sont écrites en LaTeX.
- **Vitesse sur le téléphone** : mesurée sur le PC seulement (0,3 à 1 s par PDF) ; la bibliothèque étant en Dart pur, le comportement sera le même sur le téléphone, mais plus lent. À mesurer dans US-03.
- Les règles sont réglées sur des PDF **enregistrés depuis Edge** (voir `docs/pdf-depuis-edge.md`). Un PDF d'une autre origine (diaporama, traitement de texte) pourra demander d'ajuster les seuils.

## Effets sur le backlog et le cahier des charges

- **DT-06** passe de « À vérifier » à « Décidé » (cahier des charges 0.21, 23 novembre 2026) : lecture du PDF par `syncfusion_flutter_pdf`, découpage selon les règles ci-dessus ; notebook lu en JSON. R-05 (extraction imparfaite des PDF) reste à surveiller : préférer le notebook, surtout pour les formules.
- **US-03** (ajouter une ressource) : refuser un PDF sans texte exploitable, avec un message qui conseille le notebook ou un PDF enregistré depuis la page web.
- **US-05** (génération) : découper chaque ressource en sections avant l'envoi au service d'IA, pour rattacher chaque carte à sa section (RG-07).
- **T-09** (prototype de consigne) peut partir de ces sections.
