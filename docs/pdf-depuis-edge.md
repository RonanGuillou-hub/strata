# Transformer une page web en PDF avec Microsoft Edge

Sert à préparer une ressource pour Strata quand un cours écrit est publié en pages web : le PDF obtenu est ensuite importé dans un module, et l'application en lit le texte (spike T-07, DT-06).

## Procédure

1. Ouvrir la page dans Edge et attendre qu'elle soit **entièrement chargée** : faire défiler jusqu'en bas, ouvrir les blocs repliés (« Afficher plus », onglets, solutions cachées) qu'on veut garder.
2. Facultatif, pour une page encombrée (menus, publicités, bandeaux) : passer en **lecteur immersif** avec `F9` (ou l'icône de livre dans la barre d'adresse). Il ne garde que le titre, le texte et les images de l'article.
3. Ouvrir l'impression : `Ctrl+P` (ou menu `…` › Imprimer).
4. **Imprimante** : choisir « **Enregistrer au format PDF** ».
5. Régler la mise en page :
   - **Disposition** : Portrait ;
   - **Pages** : Toutes ;
   - **Plus de paramètres** :
     - Taille du papier : A4 ;
     - Échelle : « Ajuster à la zone imprimable » (ou 100 %) ;
     - Marges : Par défaut ;
     - **En-têtes et pieds de page : décocher** (sinon l'adresse, la date et le numéro de page s'ajoutent au texte de chaque page et brouillent la lecture des sections) ;
     - Graphiques d'arrière-plan : cocher seulement si des schémas ou du code sur fond coloré disparaissent dans l'aperçu.
6. Vérifier l'**aperçu** à gauche : titres présents, rien de coupé, pas de pages vides.
7. Cliquer sur **Enregistrer**, choisir le dossier (par exemple OneDrive, pour l'importer ensuite depuis le téléphone) et un nom parlant : `<cours> - <module> - <titre>.pdf`.

## À éviter

- **« Capture web »** (`Ctrl+Maj+S`) et les captures d'écran : elles produisent une image, sans texte lisible par l'application. Strata la traiterait comme un PDF scanné, sans texte exploitable.
- **« Microsoft Print to PDF »** : convient aussi, mais « Enregistrer au format PDF » garde mieux les liens et le texte sélectionnable.
- Une page de cours trop longue en un seul PDF : préférer un PDF par chapitre ou par module, qui correspondra à une ressource.

## Vérifier le résultat

Ouvrir le PDF dans Edge et sélectionner du texte avec la souris (ou `Ctrl+F` pour chercher un mot) : si le texte se sélectionne, l'application pourra le lire.
