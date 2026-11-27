# Épic C. Réviser

Cahier des charges, section 3.3. Exigences EF-14 à EF-20 et EF-28, règles RG-24 à RG-33, RG-47 et RG-48. Écrans 1 (Accueil), 5 (Séance) et 6 (Fin de séance). La story technique T-08 (FSRS) doit être terminée avant cet épic.

---

## US-11 Lancer une séance sur un cours
Épic C · Tranche 1 · Taille L
Exigences : EF-14, ENF-01 · Règles : RG-24 à RG-26, RG-40 · Écran : 1. Accueil · Dépend de : US-10, T-08

En tant qu'apprenant, je veux lancer une séance de révision sur un cours, afin de réviser les cartes du jour.

**Critères d'acceptation**
1. Étant donné un cours avec des cartes actives dans des modules débloqués, quand j'appuie sur « Réviser », alors une séance commence sur ce cours seulement (RG-24).
2. Étant donné 15 cartes à revoir et 20 cartes nouvelles, quand la série du jour est composée, alors elle contient d'abord les 15 cartes à revoir, puis 5 cartes nouvelles : 20 cartes au plus en tout (RG-25).
3. Étant donné 3 cartes à revoir et 30 cartes nouvelles, quand la série du jour est composée, alors elle contient les 3 cartes à revoir et 10 cartes nouvelles, pas plus (RG-25).
4. Étant donné une séance commencée, quand un module est débloqué pendant la séance, alors la série n'est pas recomposée : ses cartes entreront dans la série du lendemain (RG-26, RG-40).
5. Étant donné un cours sans module validé et débloqué, quand l'accueil s'affiche, alors la carte du jour l'explique d'avance, sans « Réviser », et propose d'ouvrir le module : « Vérifier » s'il attend la vérification, « Ouvrir » s'il est en préparation. (Réécrit le 27 novembre 2026, maquette de l'accueil.)
6. Étant donné un cours sans carte à revoir ni carte nouvelle aujourd'hui, quand l'accueil s'affiche, alors la carte du jour l'indique d'avance, sans « Réviser », avec la date de la prochaine révision prévue et son nombre de cartes. (Réécrit le 27 novembre 2026, maquette de l'accueil.)
7. Étant donné le téléphone sans connexion, quand je lance une séance, alors elle fonctionne (ENF-01).
8. Étant donné l'application ouverte, quand l'accueil s'affiche, alors un menu flottant en pilule, en bas, propose les onglets « Révisions » et « Cours » (« Progression » viendra avec US-19), libellé sous l'icône ; les paramètres sont derrière l'icône de la barre du haut ; l'onglet Révisions est ouvert. Le retour d'Android quitte l'application depuis Révisions et revient à Révisions depuis un autre onglet.
9. Étant donné l'onglet Cours, quand il s'affiche, alors il liste les cours, avec l'étiquette « N à réviser aujourd'hui » (ambre plein, texte marine) ; un appui ouvre les modules du cours ; « Ajouter », en fin de liste, remplace le « + » flottant.
10. Étant donné un cours avec des cartes du jour, quand l'onglet Révisions s'affiche, alors la carte du jour, en bas au-dessus du menu, porte la pastille « Aujourd'hui », a pour titre le nom du cours, et montre le nombre de cartes en grand, la part à revoir (ambre) et nouvelles (vert) dans une barre avec sa légende, et « Réviser ».
11. Étant donné deux cours avec des cartes du jour, quand l'onglet Révisions s'affiche, alors la carte du jour montre un bloc par cours, de la même forme, chacun avec son nom en titre et son « Réviser » (RG-24).
12. Étant donné aucun cours, quand l'onglet Révisions s'affiche, alors il explique comment commencer, et « Créer » ouvre la fenêtre « Nouveau cours ».
13. Étant donné la ligne d'un module avec des cartes à vérifier ou à réviser aujourd'hui, quand elle s'affiche, alors son étiquette est en ambre plein, texte marine, comme dans l'onglet Cours (règle de couleur du 27 novembre 2026 ; maquette de la ligne de module, version 19).

Remarque : d'après la maquette de l'accueil, validée le 27 novembre 2026 (`docs/maquettes/accueil.html`), variante A. Cas de la maquette faits par cette story : A1, A2, A3 et A4 sans bandeau ni fil, A7, C1 ; A5 et A6 viennent avec US-15. Renvoyés : le fil des séances (US-26, sprint 4) et le bandeau (US-18 CA-5 et CA-6, sprint 5) ; en attendant, la carte du jour est seule, en bas de l'onglet. La durée estimée de la séance (« environ 10 min ») attend US-26, où la durée des séances passées est connue. Sur la carte du jour, foncée (dégradé marine et couches), le bouton plein est blanc : exception à la charte des boutons ; le dégradé se juge sur le téléphone. Règle de couleur, valable pour toutes les interfaces : ambre plein et texte marine pour ce qui est à faire maintenant, vert pour le reste dans les barres, rouge seulement pour les erreurs. Taille passée de M à L avec le menu, l'onglet Cours et les états de la carte du jour.

---

## US-12 Répondre à un QCM
Épic C · Tranche 1 · Taille S
Exigences : EF-15 · Règles : RG-27, RG-29 à RG-31 · Écran : 5. Séance · Dépend de : US-11, T-08

En tant qu'apprenant, je veux choisir une réponse à un QCM puis voir la correction, afin de savoir tout de suite si je connais la réponse.

**Critères d'acceptation**
1. Étant donné une carte QCM affichée, tant que je n'ai rien choisi, alors la bonne réponse reste cachée.
2. Étant donné une carte QCM, quand je choisis la bonne proposition, alors l'application l'indique, et la révision est enregistrée avec la note « bien », jugée par l'application.
3. Étant donné une carte QCM, quand je choisis une mauvaise proposition, alors la correction montre la bonne réponse et la mienne, et la révision est enregistrée avec la note « à revoir » (point ouvert PO-01).
4. Étant donné une carte ratée, quand la séance continue, alors cette carte ne revient pas dans la même séance (RG-30).
5. Étant donné une révision enregistrée, quand on la consulte, alors elle porte sa date, son résultat, sa durée et l'indication « jugée par l'application » (RG-31).

---

## US-13 Répondre à une question ouverte et se noter
Épic C · Tranche 1 · Taille S
Exigences : EF-16, ENF-05 · Règles : RG-27 à RG-31 · Écran : 5. Séance · Dépend de : US-11, T-08

En tant qu'apprenant, je veux réfléchir à ma réponse, révéler la bonne réponse et juger moi-même si je la connaissais, afin de réviser les notions qui ne se corrigent pas automatiquement.

**Critères d'acceptation**
1. Étant donné une question ouverte affichée, tant que je n'ai pas appuyé sur « Révéler la réponse », alors la réponse reste cachée.
2. Étant donné la réponse révélée, quand l'écran s'affiche, alors quatre niveaux sont proposés, de ★ à ★★★★, chacun avec sa définition (RG-28).
3. Étant donné la réponse révélée, quand je choisis un niveau, alors la révision est enregistrée avec la note correspondante (★ → à revoir, ★★ → difficile, ★★★ → bien, ★★★★ → facile), et l'indication « jugée par l'apprenant ».
4. Étant donné une carte notée ★, quand la séance continue, alors cette carte ne revient pas dans la même séance (RG-30).
5. Étant donné le téléphone tenu d'une main, quand je choisis un niveau, alors les quatre boutons sont à portée de pouce (ENF-05).

---

## US-14 Voir la section d'origine d'une carte
Épic C · Tranche 2 · Taille S
Exigences : EF-17 · Règles : RG-07 · Écran : 5. Séance · Dépend de : US-12, US-13

En tant qu'apprenant, je veux voir la section de la ressource d'où vient une carte, une fois la réponse révélée, afin de relire le passage du cours quand je me suis trompé.

**Critères d'acceptation**
1. Étant donné la réponse révélée ou la correction affichée, quand j'appuie sur « Voir la section », alors le texte de la section d'origine s'affiche.
2. Étant donné une carte dont la réponse est encore cachée, quand je regarde l'écran, alors le bouton « Voir la section » n'apparaît pas.
3. Étant donné la section affichée, quand je la ferme, alors je reviens à la carte, là où j'en étais.

---

## US-15 Suivre l'avancement, interrompre et terminer une séance
Épic C · Tranche 1 · Taille M
Exigences : EF-18, EF-19, ENF-03, ENF-04 · Règles : RG-26, RG-32, RG-33 · Décisions : DT-10 · Écrans : 5. Séance, 1. Accueil · Dépend de : US-12, US-13

En tant qu'apprenant, je veux voir où j'en suis et pouvoir m'arrêter entre deux cartes, afin de réviser au rythme de ma journée.

**Critères d'acceptation**
1. Étant donné une séance en cours, quand une carte s'affiche, alors l'avancement s'affiche aussi (par exemple « carte 5 sur 20 »).
2. Étant donné une carte notée, quand je passe à la suivante, alors elle s'affiche en moins d'une seconde (ENF-04).
3. Étant donné une séance en cours, quand j'appuie sur « Arrêter » entre deux cartes, alors la séance s'arrête, et les cartes déjà révisées restent enregistrées.
4. Étant donné 20 cartes révisées, ou une série épuisée, quand la dernière carte est notée, alors la séance se termine, et sa durée est enregistrée (RG-32).
5. Étant donné une séance interrompue après au moins une carte révisée, quand on compte les séances, alors elle compte pour C1. Ses cartes non vues restent à revoir (RG-33).
6. Étant donné une deuxième séance le même jour sur le même cours, quand elle se termine, alors elle a repris les cartes restantes, mais une seule séance est comptée pour ce jour, en date locale (RG-33, DT-10).
7. Étant donné l'application fermée brutalement pendant une séance, quand je la rouvre, alors les cartes déjà révisées sont enregistrées (ENF-03).
8. Étant donné une séance arrêtée avant la fin, quand je reviens à l'accueil, alors la carte du jour a la forme de la carte à réviser : le nom du cours, les cartes restantes en grand, leur part à revoir et nouvelles, ce qui est déjà fait (« 8 sur 20 déjà révisées ») et « Reprendre », qui reprend les cartes restantes (CA-6).
9. Étant donné la dernière carte de la série notée, quand la séance se termine, alors je reviens à l'accueil, et la carte du jour, verte, donne le score de la séance (cartes justes sur cartes révisées, avec une barre verte et ambre), sa durée et la prochaine séance prévue, sans « Réviser ».

Remarque : CA-8 et CA-9 viennent de la maquette de l'accueil, validée le 27 novembre 2026 (`docs/maquettes/accueil.html`) (cas A5 et A6). CA-9 tient lieu de fin de séance tant que le bilan (US-16) n'existe pas. Une carte est « juste » quand sa note est autre que « à revoir » (★★ « difficile » compris, ou QCM juste), « fausse » sinon.

---

## US-16 Voir le bilan de la séance
Épic C · Tranche 2 · Taille S
Exigences : EF-20 · Écran : 6. Fin de séance · Dépend de : US-15, US-17

En tant qu'apprenant, je veux voir le bilan de ma séance, afin de mesurer ce que j'ai fait et ce que j'ai fait progresser.

**Critères d'acceptation**
1. Étant donné une séance terminée ou arrêtée, quand le bilan s'affiche, alors il indique les cartes révisées, justes et fausses, et la durée.
2. Étant donné un module débloqué, devenu maîtrisé ou passé « à consolider » pendant la séance, quand le bilan s'affiche, alors il mentionne ce changement (par exemple « Module 2 débloqué »).
3. Étant donné le bilan, quand je le ferme, alors je reviens à l'accueil.

Une carte « juste » est une carte notée autre chose que « à revoir » (★★ « difficile » compris) ; sinon elle est « fausse ». (Vocabulaire aligné le 27 novembre 2026 sur la maquette de l'accueil, qui remplace « réussie » et « ratée ».)

---

## US-23 Voir le palier et lire l'éclaircissement d'une carte
Épic C · Tranche 2 · Taille S
Exigences : EF-28 · Règles : RG-47, RG-48 · Écran : 5. Séance · Dépend de : US-12, US-13

En tant qu'apprenant, je veux voir l'effort qu'une carte demande et pouvoir lire un éclaircissement après la réponse, afin de comprendre ce que je révise, pas seulement de le retenir.

**Critères d'acceptation**
1. Étant donné une carte affichée en séance, quand je la regarde, alors son palier s'affiche : le palier corrigé s'il existe, sinon le palier proposé (RG-47).
2. Étant donné la réponse révélée ou la correction affichée, quand j'appuie sur « En savoir plus », alors l'éclaircissement s'affiche ; un extrait de code s'y lit en police à espacement fixe, sans défilement horizontal sur le téléphone (RG-48).
3. Étant donné une carte dont la réponse est encore cachée, quand je regarde l'écran, alors le bouton « En savoir plus » n'apparaît pas.
4. Étant donné l'éclaircissement affiché, quand je le ferme, alors je reviens à la carte, là où j'en étais.

Remarque : demandée par l'utilisateur pendant T-09 (24 novembre 2026), comme le palier. Proche de US-14 (même moment, même type de bouton), gardée à part pour rester petite.
