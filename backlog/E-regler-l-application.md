# Épic E. Régler l'application

Cahier des charges, section 3.5. Exigences EF-25 à EF-27, règles RG-42 à RG-46. Écran 8 (Paramètres).

---

## US-21 Saisir et vérifier la clé d'accès au service d'IA
Épic E · Tranche 1 · Taille M
Exigences : EF-25, EF-27, ENF-02 · Règles : RG-42, RG-43 · Décisions : DT-07, DT-12 · Écran : 8. Paramètres · Dépend de : T-04

En tant qu'auteur, je veux saisir ma clé d'accès au service d'intelligence artificielle et savoir tout de suite si elle fonctionne, afin de pouvoir générer des cartes.

**Critères d'acceptation**
1. Étant donné l'écran Paramètres, ouvert par la roue dentée de l'accueil, quand je colle une clé et que je l'enregistre, alors l'application reconnaît son fournisseur (Claude si la clé commence par « sk-ant- », sinon Mistral), la vérifie auprès de lui par un appel gratuit (la liste de ses modèles), puis la conserve avec son fournisseur dans le coffre sécurisé d'Android, pas dans la base de données (DT-12).
2. Étant donné une clé enregistrée, quand j'ouvre les paramètres, alors son cadre montre le fournisseur, seuls les 4 derniers caractères de la clé (RG-42) et l'état de la vérification : vérifiée avec sa date, non vérifiée, ou refusée.
3. Étant donné une clé refusée par le service, quand je l'enregistre, alors l'application le signale (« Ni Claude ni Mistral n'accepte cette clé »), et l'ancienne clé, s'il y en avait une, reste en place.
4. Étant donné le téléphone sans connexion ou le service injoignable, quand j'enregistre une clé, alors elle est enregistrée « non vérifiée », et l'application le signale ; elle est vérifiée de nouveau à chaque ouverture des paramètres. Le champ `cle_verifiee` des paramètres suit l'état de la vérification.
5. Étant donné une clé enregistrée, quand je la remplace par une nouvelle clé valide, alors seule la nouvelle est conservée.
6. Étant donné aucune clé enregistrée, quand j'utilise l'application, alors rien ne me la demande, et vérifier des cartes ou réviser fonctionne (RG-43).
7. Étant donné l'écran Paramètres, quand il s'affiche, alors chaque réglage est un cadre sans bouton ; un crayon signale ceux qu'on peut modifier. Un appui ouvre le cadre sur place, un seul à la fois : le curseur va dans son champ, et ses boutons apparaissent, selon la charte (une icône et un libellé d'un mot ; « Enregistrer » plein marine, « Annuler » à contour marine). Pour la clé, le cadre ouvert montre le lien « Où trouver ma clé ? » au-dessus du champ, qui dit où créer une clé chez chaque service. Le plafond de cartes par module (30 au départ) est affiché dans son cadre, en lecture seule jusqu'à US-22.

Maquette validée par l'utilisateur le 25 novembre 2026 (version 7, après l'essai de la version 4 sur le téléphone : un cadre clair par réglage, actions seulement sur le réglage ouvert, ouverture par un simple appui plutôt qu'un double appui, peu repérable et gênant pour l'accessibilité, revérification automatique au lieu d'un bouton « Vérifier »). Version 4 : champ neutre « Collez votre clé d'API IA » ; fournisseur reconnu d'après la clé, affiché sur la carte ; deux services reconnus, Claude et Mistral (DT-07), sans choix du service à l'écran ; pas de bouton pour retirer la clé (on la remplace). La charte des boutons vaut pour toute l'application : la fenêtre « Nouveau module » (US-02) y est mise en conformité.

---

## US-22 Régler le plafond de cartes par module
Épic E · Tranche 2 · Taille S
Exigences : EF-26, ENF-07 · Règles : RG-12, RG-44 à RG-46 · Écran : 8. Paramètres · Dépend de : US-05

En tant qu'auteur, je veux régler le nombre maximal de cartes par module, afin d'adapter le volume de cartes, et donc le coût de génération, à mes cours.

**Critères d'acceptation**
1. Étant donné une installation neuve, quand j'ouvre les paramètres, alors le plafond vaut 30.
2. Étant donné l'écran Paramètres, quand je règle le plafond, alors seules les valeurs de 5 à 100 sont acceptées (RG-44).
3. Étant donné un plafond passé de 30 à 20, quand je génère un nouveau module, alors il a au plus 20 cartes. Les modules déjà générés gardent leurs cartes (RG-45).
4. Étant donné l'écran Paramètres, quand je le parcours, alors les autres valeurs (20 cartes par séance, 10 nouvelles au plus, seuils de progression) ne sont pas réglables (RG-46).
