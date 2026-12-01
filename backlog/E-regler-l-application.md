# Épic E. Régler l'application

Cahier des charges, section 3.5. Exigences EF-25 à EF-27, règles RG-42 à RG-46. Écran 8 (Paramètres).

---

## US-21 Saisir et vérifier la clé d'accès au service d'IA
Épic E · Tranche 1 · Taille M
Exigences : EF-25, EF-27, ENF-02 · Règles : RG-42, RG-43, RG-51 · Décisions : DT-07, DT-12, DT-16 · Écran : 8. Paramètres · Dépend de : T-04

En tant qu'auteur, je veux saisir ma clé d'accès au service d'intelligence artificielle et savoir tout de suite si elle fonctionne, afin de pouvoir générer des cartes.

**Critères d'acceptation**
1. Étant donné l'écran Paramètres, ouvert par la roue dentée de l'accueil, quand je colle une clé et que je l'enregistre, alors l'application reconnaît son fournisseur au début de la clé (« sk-ant- » pour Claude, « mstrl_ » pour Mistral, RG-51), la vérifie auprès de lui par un appel gratuit (la liste de ses modèles), puis la conserve avec son fournisseur dans le coffre sécurisé d'Android, pas dans la base de données (DT-12).
2. Étant donné une clé enregistrée, quand j'ouvre les paramètres, alors son cadre montre le fournisseur, seuls les 4 derniers caractères de la clé (RG-42) et l'état de la vérification : vérifiée avec sa date, non vérifiée, ou refusée.
3. Étant donné une clé refusée par son service, ou qui ne commence ni par « sk-ant- » ni par « mstrl_ », quand je l'enregistre, alors l'application le signale (« Mistral refuse cette clé. », ou « Clé non reconnue » avec les deux préfixes attendus, sans appeler de service), et l'ancienne clé, s'il y en avait une, reste en place.
4. Étant donné le téléphone sans connexion ou le service injoignable, quand j'enregistre une clé, alors elle est enregistrée « non vérifiée », et l'application le signale ; elle est vérifiée de nouveau à chaque ouverture des paramètres. Le champ `cle_verifiee` des paramètres suit l'état de la vérification.
5. Étant donné une clé enregistrée, quand je la remplace par une nouvelle clé valide, alors seule la nouvelle est conservée.
6. Étant donné aucune clé enregistrée, quand j'utilise l'application, alors rien ne me la demande, et vérifier des cartes ou réviser fonctionne (RG-43).
7. Étant donné l'écran Paramètres, quand il s'affiche, alors chaque réglage est un cadre sans bouton ; un crayon signale ceux qu'on peut modifier. Un appui ouvre le cadre sur place, un seul à la fois : le curseur va dans son champ, et ses boutons apparaissent, sans texte dans ces cadres (décision du 25/11) : coche pleine marine pour enregistrer, croix à contour pour annuler, chacun avec son info-bulle. Pour la clé, le cadre ouvert montre le lien « Où trouver ma clé ? » au-dessus du champ, qui dit où créer une clé chez chaque service. Le plafond de cartes par module (30 au départ) est affiché dans son cadre, en lecture seule jusqu'à US-22.

Maquette validée par l'utilisateur le 25 novembre 2026 (version 7, après l'essai de la version 4 sur le téléphone : un cadre clair par réglage, actions seulement sur le réglage ouvert, ouverture par un simple appui plutôt qu'un double appui, peu repérable et gênant pour l'accessibilité, revérification automatique au lieu d'un bouton « Vérifier »). Version 4 : champ neutre « Collez votre clé d'API IA » ; fournisseur reconnu d'après la clé, affiché dans son cadre (correction de la revue du sprint 1, le 25/11 : une clé Mistral commence par « mstrl_ », toute autre clé est refusée) ; deux services reconnus, Claude et Mistral (DT-07), sans choix du service à l'écran ; pas de bouton pour retirer la clé (on la remplace). La charte des boutons vaut pour toute l'application : la fenêtre « Nouveau module » (US-02) y est mise en conformité.

---

## US-22 Régler le plafond de cartes par module
Épic E · Tranche 2 · Taille S
Exigences : EF-26, ENF-07 · Règles : RG-12, RG-44 à RG-46 · Écran : 8. Paramètres · Dépend de : US-21

En tant qu'auteur, je veux régler le nombre maximal de cartes par module, afin d'adapter le volume de cartes, et donc le coût de génération, à mes cours.

**Critères d'acceptation**
1. Étant donné une installation neuve, quand j'ouvre les paramètres, alors le plafond vaut 30, dans son cadre, avec un crayon qui signale qu'on peut le modifier.
2. Étant donné le cadre du plafond, quand je le touche, alors il s'ouvre sur place, le curseur dans son champ (clavier numérique) ; « − » et « + » changent la valeur de 1 sans sortir de 5 à 100 ; seules les valeurs de 5 à 100 sont enregistrées, sinon le message « Choisissez un nombre de 5 à 100. » s'affiche (RG-44).
3. Étant donné une nouvelle valeur, quand je l'enregistre, alors elle est écrite dans les paramètres, le cadre se referme, un bandeau vert le confirme, et la valeur est retrouvée après un redémarrage ; « Annuler » rend la valeur d'avant.
4. Étant donné l'écran Paramètres, quand je le parcours, alors les autres valeurs (20 cartes par séance, 10 nouvelles au plus, seuils de progression) ne sont pas réglables (RG-46).
5. Étant donné l'écran Paramètres, quand un cadre est ouvert, alors l'autre est estompé et ne s'ouvre pas ; dans les cadres de réglages, les boutons n'ont pas de texte : coche pleine marine pour enregistrer, croix à contour pour annuler, chacun avec son info-bulle.

Ajoutée au sprint 1 le 25 novembre 2026 (sprint fini en avance), avec l'accord de l'utilisateur ; elle était prévue au sprint 4. Son ancien critère 3 (un nouveau module respecte le plafond, les modules déjà générés gardent leurs cartes, RG-45) passe dans US-05, qui fait la génération : US-22 ne dépend donc plus d'US-05. Maquette validée le 25 novembre 2026 : cadre et crayon comme la clé, « − », champ et « + », boutons sans texte dans les cadres de réglages (décision de l'utilisateur ; fiches, fenêtres et écrans gardent icône et libellé).

---

## US-34 Sauvegarder et restaurer ses données
Épic E · Tranche 2 · Taille M
Exigences : à créer à la revue (remplace DT-14) · Écran : 8. Paramètres · Dépend de : T-04

En tant qu'apprenant, je veux enregistrer une copie de mes données dans un fichier et pouvoir la recharger, afin de ne pas perdre mes cours, mes cartes et leur mémoire si le téléphone est perdu, changé ou réinitialisé.

**Critères d'acceptation**
1. Étant donné l'écran Paramètres, quand j'appuie sur « Sauvegarder », alors le sélecteur de fichiers d'Android propose d'enregistrer un fichier daté (par exemple « strata-2026-12-01.db ») à l'endroit choisi, OneDrive compris ; un bandeau confirme, et l'écran garde la date de la dernière sauvegarde.
2. Étant donné un fichier de sauvegarde, quand j'appuie sur « Restaurer » et que je le choisis, alors une fenêtre prévient que les données actuelles seront remplacées et propose « Restaurer » ou « Annuler » ; restaurées, l'application rouvre sur l'accueil avec les données du fichier.
3. Étant donné un fichier qui n'est pas une sauvegarde de Strata, ou d'une version du schéma plus récente que l'application, quand je le choisis, alors la restauration est refusée, avec l'explication, et rien ne change.
4. Étant donné une sauvegarde d'une version plus ancienne du schéma, quand je la restaure, alors elle est mise à jour comme au démarrage.
5. Étant donné la clé d'accès au service d'IA, alors elle n'est jamais dans le fichier de sauvegarde (ENF-02) ; elle reste sur le téléphone.

Remarque : proposée au lancement du sprint 5 (1er décembre 2026), retenue par l'utilisateur : la version 1 n'avait aucune sauvegarde (DT-14), et la base de l'usage réel n'a survécu au chargement du jeu d'essai que par la copie du script. Sauvegarde à la main, sans nuage ni automatisme. Exigence à créer au cahier des charges à la revue, DT-14 à réécrire. Pas encore prête : maquette d'abord (place dans les Paramètres, fenêtres).
