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

Remarque : « d'abord », dans CA-2, dit l'ordre dans lequel les cartes sont choisies, pas l'ordre de passage : la séance les mélange (US-73, 13 décembre 2026). D'après la maquette de l'accueil, validée le 27 novembre 2026 (`docs/maquettes/accueil.html`), variante A. Cas de la maquette faits par cette story : A1, A2, A3 et A4 sans bandeau ni fil, A7, C1 ; A5 et A6 viennent avec US-15. Renvoyés : le fil des séances (US-26, sprint 4) et le bandeau (US-18 CA-5 et CA-6, sprint 5) ; en attendant, la carte du jour est seule, en bas de l'onglet. La durée estimée de la séance (« environ 10 min ») attend US-26, où la durée des séances passées est connue. Sur la carte du jour, foncée (dégradé marine et couches), le bouton plein est blanc : exception à la charte des boutons ; le dégradé se juge sur le téléphone. Règle de couleur, valable pour toutes les interfaces : ambre plein et texte marine pour ce qui est à faire maintenant, vert pour le reste dans les barres, rouge seulement pour les erreurs. Taille passée de M à L avec le menu, l'onglet Cours et les états de la carte du jour. Codage (29 novembre 2026, accepté par l'utilisateur) : « à revoir aujourd'hui » se compte au jour près, en date locale ; sans cours, l'onglet Révisions garde le logo et la devise de l'écran de lancement (T-10 CA-6), avec l'invitation et « Créer », et le menu en pilule est masqué (il cachait « Créer » et n'avait rien à proposer) ; le fond de la carte du jour est fait de quatre strates en escalier, de quatre marches, du tiers de la carte au bord droit, à la place des vagues de la maquette  (remplacées le 29 novembre 2026, avec US-14 et US-23, par le logo de l'application en filigrane); « Réviser » ouvre le cadre de l'écran de séance (maquette de la séance), que US-12, US-13 et US-15 complètent ; aucune séance n'est encore enregistrée (US-15).

---

## US-12 Répondre à un QCM
Épic C · Tranche 1 · Taille M
Exigences : EF-15 · Règles : RG-27, RG-29 à RG-31 · Écran : 5. Séance · Dépend de : US-11, T-08

En tant qu'apprenant, je veux choisir une réponse à un QCM puis voir la correction, afin de savoir tout de suite si je connais la réponse.

**Critères d'acceptation**
1. Étant donné une carte QCM affichée, tant que je n'ai rien choisi, alors la bonne réponse reste cachée.
2. Étant donné une carte QCM, quand je choisis la bonne proposition, alors l'application l'indique, et la révision est enregistrée avec la note « bien », jugée par l'application.
3. Étant donné une carte QCM, quand je choisis une mauvaise proposition, alors la correction montre la bonne réponse et la mienne, et la révision est enregistrée avec la note « à revoir » (point ouvert PO-01).
4. Étant donné une carte ratée, quand la séance continue, alors cette carte ne revient pas dans la même séance (RG-30).
5. Étant donné une révision enregistrée, quand on la consulte, alors elle porte sa date, son résultat, sa durée et l'indication « jugée par l'application » (RG-31).
6. Étant donné une carte QCM affichée, quand je la regarde, alors elle a la forme de la carte de la vérification, avec les mêmes composants et les mêmes tailles : étiquettes de type et de palier, question, rubrique « Propositions », chaque proposition avec un rond à cocher et une zone d'appui d'au moins 48 dp. Un seul appui répond, sans bouton « Valider ».
7. Étant donné la correction affichée, quand je la regarde, alors ma proposition fausse est sur fond ambre pâle, marquée « Votre réponse » en ambre plein, et la bonne sur fond vert pâle, cochée, marquée « Bonne réponse » (pas par la couleur seule, et sans rouge). Le verdict s'affiche dans la notification habituelle de l'application, en bas, qui disparaît seule : verte « Juste : elle reviendra dans 4 jours. », ou ambre « Fausse : elle reviendra à la prochaine séance. ». La barre du bas garde la hauteur de celle de la vérification et porte « Pause » et « Suivante ».
8. Étant donné la correction affichée, avec l'éclaircissement et la section d'origine repliée, quand je la regarde sur le téléphone, alors tout tient sur un écran, sans défiler (question en 18, textes en 14).
9. Étant donné une carte affichée, dans la séance comme à la vérification, quand je la regarde, alors une ligne de contexte, entre les étiquettes et la question, donne le module et le titre de la section d'origine (le nom du fichier si la section n'a pas de titre), sur une seule ligne.
10. Étant donné une carte QCM affichée en séance, quand je la regarde, alors ses quatre propositions sont dans un ordre tiré au hasard à chaque affichage : la place de la bonne réponse ne dit rien.

Remarque : CA-6 à CA-8 viennent de la maquette de la séance, validée le 29 novembre 2026 (`docs/maquettes/seance.html`, version 5), cas S1 à S3. Les composants communs (étiquettes, propositions, section d'origine) sortent de l'écran de vérification dans cette story, et la vérification les reprend avec US-27. Taille M (29 novembre 2026) : la story construit l'écran de séance et sort ces composants partagés. CA-9 vient de l'essai sur le téléphone du 29 novembre 2026 : sans le sujet de la section, la question se lisait mal ; la ligne s'ajoute aussi à la vérification, puisque le composant est commun. CA-10 ajouté le 30 novembre 2026, à la remarque de l'utilisateur : l'IA met presque toujours la bonne réponse en premier (17 fois sur 17 aux essais de T-09) ; le mélange se fait à l'affichage, ce qui corrige aussi les cartes déjà générées, et la bonne réponse change de place d'une révision à l'autre ; la vérification garde l'ordre enregistré, la bonne proposition y étant marquée.
---

## US-13 Répondre à une question ouverte et se noter
Épic C · Tranche 1 · Taille S
Exigences : EF-16, ENF-05 · Règles : RG-27 à RG-31 · Écran : 5. Séance · Dépend de : US-11, T-08

En tant qu'apprenant, je veux réfléchir à ma réponse, révéler la bonne réponse et juger moi-même si je la connaissais, afin de réviser les notions qui ne se corrigent pas automatiquement.

**Critères d'acceptation**
1. Étant donné une question ouverte affichée, tant que je ne l'ai pas révélée, alors la réponse est floutée à sa place, illisible, avec « Touchez pour révéler » ; le lecteur d'écran annonce seulement « Réponse masquée, touchez pour révéler ». Si les effets sont coupés sur le téléphone, un cache uni remplace le flou.
2. Étant donné la réponse révélée, quand l'écran s'affiche, alors quatre niveaux sont proposés sous « Vous la connaissiez ? », de ★ à ★★★★, chacun avec son nom et sa définition courte (RG-28), fixés en bas de l'écran.
3. Étant donné la réponse révélée, quand je choisis un niveau, alors la révision est enregistrée avec la note correspondante (★ → à revoir, ★★ → difficile, ★★★ → bien, ★★★★ → facile), et l'indication « jugée par l'apprenant », et la carte suivante s'affiche.
4. Étant donné une carte notée ★, quand la séance continue, alors cette carte ne revient pas dans la même séance (RG-30).
5. Étant donné le téléphone tenu d'une main, quand je choisis un niveau, alors les quatre boutons sont à portée de pouce (ENF-05).
6. Étant donné la réponse floutée, quand je touche le flou ou « Révéler » dans la barre du bas, alors la réponse devient nette.
7. Étant donné un niveau choisi, quand la carte suivante s'affiche, alors le verdict passe dans la notification habituelle, comme pour un QCM : verte pour ★★ à ★★★★ (« Acquis : elle reviendra dans 4 jours. »), ambre pour ★ (« Non acquis : elle reviendra à la prochaine séance. »). Dans le bandeau, ★ compte comme une fausse, les autres niveaux comme des justes.

Remarque : CA-1, CA-2 et CA-6 viennent de la maquette de la séance, validée le 29 novembre 2026 (`docs/maquettes/seance.html`, version 5), cas S4 et S5. « Révéler », en un mot (charte des boutons), remplace « Révéler la réponse » ; le texte complet des définitions de RG-28 reste dans l'aide. CA-7 : décision de l'utilisateur du 29 novembre 2026, au codage (même notification que le QCM, absente de la maquette). « Jugée par l'apprenant » se lit sur le type de la carte (`type_carte.juge_par`), comme pour le QCM.
---

## US-14 Voir la section d'origine d'une carte
Épic C · Tranche 1 · Taille S
Exigences : EF-17 · Règles : RG-07 · Écran : 5. Séance · Dépend de : US-12, US-13

En tant qu'apprenant, je veux voir la section de la ressource d'où vient une carte, une fois la réponse révélée, afin de relire le passage du cours quand je me suis trompé.

**Critères d'acceptation**
1. Étant donné la correction d'un QCM ou la réponse révélée d'une question ouverte, quand je regarde sous la carte, alors la ligne « Section d'origine » nomme la section et sa ressource, comme à la vérification ; quand je la touche, alors le texte se déplie sur place, extraits de code compris, et l'écran défile pour l'amener en haut ; « Pause » et « Suivante » restent en bas.
2. Étant donné une carte dont la réponse est encore cachée, quand je regarde l'écran, alors la ligne « Section d'origine » n'apparaît pas.
3. Étant donné la section dépliée, quand je la touche de nouveau, alors elle se replie, et je retrouve la carte là où j'en étais.

Remarque : remontée de la tranche 2 au sprint 3 le 29 novembre 2026, à la demande de l'utilisateur (maquette de la séance, validée le 29 novembre 2026 (`docs/maquettes/seance.html`, version 5), cas S2, S3 et S3 bis) : la section reprend le composant de la vérification (US-07 CA-12) au lieu d'un bouton « Voir la section ». Codage (29 novembre 2026) : déjà en place depuis US-12 et US-13 (composants de la vérification) ; la story ajoute les tests de ses critères, sur la même branche qu'US-23.
---

## US-15 Suivre l'avancement, interrompre et terminer une séance
Épic C · Tranche 1 · Taille L
Exigences : EF-18, EF-19, ENF-03, ENF-04 · Règles : RG-26, RG-32, RG-33 · Décisions : DT-10 · Écrans : 5. Séance, 1. Accueil · Dépend de : US-12, US-13

En tant qu'apprenant, je veux voir où j'en suis et pouvoir faire une pause entre deux cartes, afin de réviser au rythme de ma journée.

**Critères d'acceptation**
1. Étant donné une séance en cours, quand une carte s'affiche, alors l'avancement s'affiche aussi, en haut, dans le bandeau marine : le nom du cours, « Carte 5 sur 20 » et la barre de la séance : la répartition des réponses, en vert les cartes justes, puis en ambre les fausses, puis en blanc translucide les cartes à venir, avec un trait à la moitié de la barre pour voir si la majorité des réponses est juste.
2. Étant donné une carte notée, quand je passe à la suivante, alors elle s'affiche en moins d'une seconde (ENF-04).
3. Étant donné une séance en cours, quand j'appuie sur « Pause » (toujours dans la barre du bas) ou sur le retour d'Android, alors une feuille « Faire une pause ? » rappelle que les cartes déjà révisées sont enregistrées ; « Continuer » la ferme, et « Pause » arrête la séance et ramène à l'accueil, les cartes déjà révisées restant enregistrées. Pendant le choix du niveau d'une question ouverte, « Pause » s'efface de la barre (il revient à la carte suivante) ; seul le retour d'Android ouvre alors la feuille.
4. Étant donné la dernière carte de la série notée (20 cartes au plus, RG-32), quand la séance se termine, alors sa fin est enregistrée, avec sa durée : la somme des durées de ses cartes, pauses exclues (RG-32).
5. Étant donné une séance où au moins une carte a été notée, quand on compte les séances, alors elle compte pour C1, même mise en pause. Ses cartes non vues restent à revoir (RG-33).
6. Étant donné une séance mise en pause, quand j'appuie sur « Reprendre » le même jour, alors la même séance continue à la première carte non notée (« Carte 8 sur 10 »), la barre déjà remplie des cartes notées. La série est celle enregistrée au lancement, même si un module a été débloqué entre-temps (RG-26) ; une seule séance compte pour ce jour, en date locale (RG-33, DT-10).
7. Étant donné l'application fermée brutalement pendant une séance, quand je la rouvre, alors les cartes déjà révisées sont enregistrées (ENF-03), et la carte du jour propose « Reprendre ».
8. Étant donné une séance mise en pause avant la fin, quand je reviens à l'accueil, alors la carte du jour a la forme de la carte à réviser : le nom du cours, les cartes restantes en grand, leur part à revoir et nouvelles, ce qui est déjà fait (« 8 sur 20 déjà révisées ») et « Reprendre » (CA-6).
9. Étant donné la dernière carte de la série notée, quand la séance se termine, alors je reviens à l'accueil, et la carte du jour, verte, donne le score de la séance (cartes justes sur cartes révisées), la barre de la séance (le même composant que dans le bandeau : la répartition des réponses et le trait de la moitié), sa durée et la prochaine séance prévue, sans « Réviser ».
10. Étant donné une séance mise en pause un jour précédent, quand j'ouvre l'accueil, alors la carte du jour propose « Réviser » sur une nouvelle série ; l'ancienne séance reste inachevée, et compte pour son jour si une carte y a été notée (CA-5).
11. Étant donné la dernière carte de la série, un QCM corrigé, quand je regarde la barre du bas, alors le bouton dit « Terminer », avec une coche, au lieu de « Suivante » : il termine la séance (CA-4) et ramène à l'accueil (CA-9).

Remarque : CA-8 et CA-9 viennent de la maquette de l'accueil, validée le 27 novembre 2026 (`docs/maquettes/accueil.html`) (cas A5 et A6). CA-9 tient lieu de fin de séance tant que le bilan (US-16) n'existe pas. Une carte est « juste » quand sa note est autre que « à revoir » (★★ « difficile » compris, ou QCM juste), « fausse » sinon. CA-1 : un segment par carte, dans l'ordre, à la demande de l'utilisateur (essai d'US-13, 29 novembre 2026), puis retour à la répartition de la maquette, avec un trait à la moitié (essai d'US-26, 30 novembre 2026) : le segment par carte ne disait pas d'un coup d'œil si la majorité des réponses était juste. « Pause » remplace « Arrêter » (maquette de la séance, validée le 29 novembre 2026 (`docs/maquettes/seance.html`, version 5), cas S1 et S6) : le mot répond à « Reprendre » et dit que rien n'est perdu. Taille L (29 novembre 2026, à la préparation) : la série est enregistrée au lancement (évolution du schéma de la base), « Reprendre » continue la même séance au lieu d'en ouvrir une deuxième (CA-6 réécrit, CA-10), la barre devient un composant commun au bandeau, à la carte du jour et plus tard au fil des séances (US-26) ; durée sans les pauses (CA-4). Enchaîner une nouvelle séance le même jour, une fois la première terminée : idée renvoyée à la version 2 (29 novembre 2026). CA-11 ajouté à l'essai du 1er décembre 2026 (remarque de l'utilisateur).

---

## US-16 Voir le bilan de la séance
Épic C · Tranche 2 · Taille S
Exigences : EF-20 · Écran : 1. Accueil (carte du jour) · Dépend de : US-15, US-17

En tant qu'apprenant, je veux voir le bilan de ma séance, afin de mesurer ce que j'ai fait et ce que j'ai fait progresser.

**Critères d'acceptation**
1. Étant donné une séance terminée, quand la carte du jour s'affiche, alors elle indique les cartes révisées, justes et fausses, et la durée (déjà fait par US-15 CA-9).
2. Étant donné un module débloqué, devenu maîtrisé ou passé « à consolider » pendant la séance, quand la carte du jour terminée s'affiche, alors, sous la légende et un filet, elle mentionne chaque changement sur une ligne, dans l'ordre d'arrivée : un rond avec l'icône de l'état (cadenas ouvert, coupe), le nom du module en gras et l'état en mots (« Logistic regression débloqué »), la même phrase que le message de la séance (US-20) ; pour « à consolider », le rond est ambre plein, icône marine. Les changements sont lus dans le journal des changements d'état de la séance.
3. Étant donné une séance sans changement d'état, quand la carte du jour terminée s'affiche, alors elle n'a ni filet ni ligne de changement.
4. Étant donné un module qui change plusieurs fois d'état pendant la séance, quand la carte du jour terminée s'affiche, alors seul son état de fin de séance compte, comparé à celui du début : un module qui perd puis retrouve « maîtrisé » n'a pas de ligne.

Une carte « juste » est une carte notée autre chose que « à revoir » (★★ « difficile » compris) ; sinon elle est « fausse ». (Vocabulaire aligné le 27 novembre 2026 sur la maquette de l'accueil, qui remplace « réussie » et « ratée ».)

Remarque : décision de l'utilisateur au lancement du sprint 4 (29 novembre 2026) : pas d'écran de fin de séance à part ; le bilan est la carte du jour terminée (US-15 CA-9), complétée des changements d'état. Hérite d'US-15 le score, la barre et la durée, et d'US-17 le journal des changements d'état. L'écran 6 est retiré du cahier des charges 0.35 (revue du sprint 4) ; EF-20 dit le bilan sur la carte du jour. Maquette des changements d'état validée le 30 novembre 2026 (version 3, variante A, https://claude.ai/artifact/PEtWTSeVpZLLLBs7orWnwc, cas J0, JA1 et JA2) : CA-2 précisé, CA-3 et CA-4 (état final seul) ; prête. Sur le bandeau, l'anneau du prochain cap prend la coupe ou le cadenas (US-20 CA-6). Codage (30 novembre 2026) : le bilan lit le journal de la séance (`DepotSeances.changementsDe`) ; la ligne est `LigneChangement` (`ecrans/changements.dart`) ; essai sur le téléphone à faire à la prochaine séance.

---

## US-23 Voir le palier et lire l'éclaircissement d'une carte
Épic C · Tranche 1 · Taille S
Exigences : EF-28 · Règles : RG-47, RG-48 · Écran : 5. Séance · Dépend de : US-12, US-13

En tant qu'apprenant, je veux voir l'effort qu'une carte demande et pouvoir lire un éclaircissement après la réponse, afin de comprendre ce que je révise, pas seulement de le retenir.

**Critères d'acceptation**
1. Étant donné une carte affichée en séance, quand je la regarde, alors son palier s'affiche dans la même étiquette qu'à la vérification : le palier corrigé s'il existe, sinon le palier proposé (RG-47).
2. Étant donné la correction affichée ou la réponse révélée, quand je regarde la carte, alors la rubrique « En savoir plus » montre l'éclaircissement sous la réponse, comme à la vérification ; un extrait de code s'y lit en police à espacement fixe, sans défilement horizontal sur le téléphone (RG-48).
3. Étant donné une carte dont la réponse est encore cachée, quand je regarde l'écran, alors la rubrique « En savoir plus » n'apparaît pas.
4. Étant donné un éclaircissement long, quand la carte ne tient plus sur un écran, alors elle défile, et les boutons restent fixés en bas.

Remarque : demandée par l'utilisateur pendant T-09 (24 novembre 2026), comme le palier. Remontée de la tranche 2 au sprint 3 le 29 novembre 2026, à sa demande (maquette de la séance, validée le 29 novembre 2026 (`docs/maquettes/seance.html`, version 5)) : l'éclaircissement s'affiche dans la carte, comme à la vérification, au lieu d'un bouton « En savoir plus ». Codage (29 novembre 2026) : déjà en place depuis US-12 et US-13 (composants de la vérification) ; la story ajoute les tests de ses critères, sur la même branche qu'US-14.
---

## US-33 Revenir à l'accueil d'un appui
Épic C · Tranche 2 · Taille S
Exigences : ENF-05 · Écrans : 2. Modules du cours, 3. Module, 4. Vérification, 9. Cartes du module, 10. Fiche du cours · Dépend de : US-11

En tant qu'apprenant, je veux revenir à l'accueil d'un seul appui depuis les écrans d'un cours, afin de ne pas remonter les écrans un par un.

**Critères d'acceptation**
1. Étant donné un écran d'un cours (liste des modules, fiche du cours, fiche d'un module, cartes du module, une carte, vérification), quand il s'affiche, alors la barre porte, juste après la flèche de retour, une maison seule de 48 dp, « Accueil » pour le lecteur d'écran. L'accueil, la séance (qui a « Pause »), l'assistant de création (qui a sa croix), « Nouveau cours » et les Paramètres n'en ont pas.
2. Étant donné un de ces écrans, quand j'appuie sur la maison, alors tous les écrans ouverts depuis l'accueil se ferment d'un coup, et l'accueil revient sur l'onglet que j'avais quitté, avec des chiffres à jour.
3. Étant donné une fiche avec un changement non enregistré (fiche du cours, fiche d'un module), quand j'appuie sur la maison, alors la fenêtre « Abandonner les modifications ? » s'ouvre d'abord, comme avec la flèche : « Continuer » reste sur la fiche, « Abandonner » revient à l'accueil.

Remarque : demandée par l'utilisateur le 1er décembre 2026, après l'essai d'US-25 : depuis la carte du jour ou l'onglet Cours, on empile jusqu'à cinq écrans. Variante choisie sans maquette : la maison à gauche, après la flèche. Ajoutée au sprint 4 à sa demande ; prête.

---

## US-35 Recevoir un rappel le matin
Épic C · Tranche 2 · Taille L
Exigences : EF-36 · Décisions : DT-17 · Écrans : 8. Paramètres · Dépend de : US-11

En tant qu'apprenant, je veux qu'Android me rappelle chaque matin, à l'heure que j'ai choisie, les cartes à revoir aujourd'hui, afin de ne pas oublier ma séance.

**Critères d'acceptation**
1. Étant donné l'écran Paramètres, quand il s'affiche, alors la section « Apprentissage », en tête, montre la ligne « Rappel du matin » et, à droite, un interrupteur, désactivé au départ ; activé, l'heure apparaît dessous et se touche (8 h 00 par défaut), et la notification habituelle confirme (« Rappel chaque matin à 8 h 00. ») ; désactivé : « Rappel désactivé. ».
2. Étant donné le rappel activé, quand je touche l'heure, alors l'horloge d'Android s'ouvre ; « OK » enregistre la nouvelle heure aussitôt, « Annuler » ne change rien. Le choix est retrouvé après un redémarrage.
3. Étant donné Android 13 ou plus récent, quand j'active le rappel pour la première fois, alors Android demande l'autorisation d'afficher des notifications ; refusée (ou retirée plus tard), l'interrupteur reste désactivé et un encadré ambre dit pourquoi, avec « Réglages », qui ouvre la page de Strata dans les réglages d'Android.
4. Étant donné le rappel activé, quand l'heure arrive, alors une notification d'Android dit, en titre, le nombre de cartes du jour, tous cours (« 12 cartes à revoir aujourd'hui »), et dessous la part de chaque cours et la durée estimée (« Machine learning 9 · Python 3. Environ 6 min. »), à quelques minutes près ; un appui ouvre l'accueil sur la carte du jour.
5. Étant donné la notification, quand je la déplie, alors elle montre l'image de la carte du jour, dessinée par Strata (badge « Aujourd'hui », nombre, barre « à revoir » et « nouvelles », cours et durée), puis les boutons « Réviser », qui ouvre l'accueil sur la carte du jour, et « Plus tard », qui la ferme.
6. Étant donné qu'il ne reste aucune carte à revoir ce jour-là, ou que la séance du jour est déjà terminée avant l'heure du rappel, alors aucune notification n'est envoyée.
7. Étant donné le téléphone redémarré, quand l'heure arrive, alors le rappel est toujours programmé.
8. Étant donné un rappel actif (matin ou soir) qu'Android ne programme pas à l'heure pile, alors, sous les rappels, une ligne le dit (« Le téléphone peut retarder les rappels jusqu'à une heure. ») avec « Heure pile », qui ouvre la page « Alarmes et rappels » d'Android ; autorisé, la ligne disparaît et les rappels sont reprogrammés à l'heure pile (« Rappels à l'heure pile. ») ; refusé, rien ne change.

Remarque : demandée par l'utilisateur au lancement du sprint 5 (1er décembre 2026) ; idée V2-06 du cahier des charges, sortie de la réserve. Le texte d'une notification programmée est fixé à la programmation : il est recalculé à chaque ouverture de l'application et à chaque fin de séance. CA-8 ajouté le 18 décembre 2026 (retours d'usage) : le rappel du 18/12, programmé « vers 9 h », n'était pas arrivé à 9 h 10 ; ouvrir Strata l'a reprogrammé, donc effacé. L'autorisation « Alarmes et rappels » (SCHEDULE_EXACT_ALARM) se demande ; l'autre permission, accordée d'office (USE_EXACT_ALARM), est réservée par Google Play aux réveils et aux agendas. Nouveau champ des paramètres (heure du rappel, vide s'il est désactivé), donc une version du schéma de plus. Exigence EF-36 et décision DT-17 au cahier des charges 0.36. Maquette validée le 2 décembre 2026 (version 2, variante B, https://claude.ai/artifact/KW1N3DRnbW7huFFsab1r2m) : un interrupteur et l'heure réglés directement ; la variante A (un cadre de réglage, comme le plafond) est écartée. Demande de l'utilisateur : la notification ressemble à la carte du jour, dans la mesure où Android le permet (style « grande image » : l'image de la carte du jour, dessinée par Strata, dans la notification dépliée) ; une mise en page entièrement personnalisée demanderait du code Android natif. Le texte et l'image sont préparés à la programmation (ouverture de l'application, fin de séance). Taille passée de M à L pour l'image dessinée hors écran. L'interrupteur est une exception à la forme des cadres de réglages (convention d'Android). Prête.

---

## US-43 Enchaîner une séance de plus
Épic C · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 1. Accueil, 5. Séance · Dépend de : US-11, US-15, US-16

En tant qu'apprenant, je veux enchaîner une autre séance le jour même, une fois celle du jour terminée, afin d'avancer dans un cours à mon rythme sans attendre des semaines que toutes ses cartes nouvelles me soient proposées.

**Critères d'acceptation**
1. Étant donné la séance du jour terminée et des cartes encore disponibles, quand l'accueil s'affiche, alors un bloc compact au fond translucide apparaît sous la carte du jour verte, relié à elle par le trait du fil des séances. Chaque cours qui a des cartes disponibles y a une ligne : « Nouvelle révision de 14 cartes ? », puis « Biologie · 4 à revoir, 10 nouvelles », et un bouton « Réviser » (icône et libellé, contour). Le texte et le bouton gardent leur contraste.
2. Étant donné « Réviser » sur une ligne, quand j'appuie dessus, alors une séance de plus démarre sur ce cours, composée comme la série du jour (RG-25) : d'abord les cartes à revoir pas encore révisées aujourd'hui, puis des cartes nouvelles, 20 cartes au plus en tout, sans le plafond de 10 cartes nouvelles de la première séance du jour ; les modules bloqués restent exclus (RG-26).
3. Étant donné une carte déjà révisée aujourd'hui, alors elle n'entre jamais dans une séance de plus, même notée « à revoir » ; aucune carte n'est révisée en avance de sa date (une carte prévue demain attend demain).
4. Étant donné une séance de plus, alors elle se déroule comme une autre (US-12 à US-16) : bandeau, « Pause », fin enregistrée avec sa durée, bilan sur la carte du jour. Mise en pause, sa ligne dit ce qui reste (« Reprendre la révision de 6 cartes ? ») et le bouton devient « Reprendre », qui la continue le même jour ; la carte du jour reste verte.
5. Étant donné deux séances terminées le même jour, quand l'accueil s'affiche, alors la carte du jour donne le cumul de la journée (score, barre, durée), comme le fil des séances qui n'en montre qu'une par jour et par cours (US-26 CA-4) ; C1 compte toujours un jour de séance (RG-33).
6. Étant donné un cours sans carte disponible (aucune à revoir hors celles d'aujourd'hui, aucune nouvelle débloquée), alors il n'a pas de ligne ; sans aucune ligne, le bloc n'apparaît pas.
7. Étant donné le lecteur d'écran, alors une ligne se lit « Nouvelle révision de 14 cartes ?, Biologie, 4 à revoir, 10 nouvelles, Réviser ».

Remarque : demande de l'utilisateur (4 décembre 2026) : avec 10 cartes nouvelles par jour, un cours de 250 cartes demande 25 jours. Idée V2-34, retenue après le sprint 6 puis avancée dans le sprint 6 à la place d'US-39 (décision de l'utilisateur) ; 10 cartes nouvelles par séance de plus, et autant de séances qu'on veut (au lieu des 5 prévues pour V2-34) ; puis, le même jour, la règle devient « 20 cartes par séance » : une séance de plus peut compter 20 cartes nouvelles, la première séance du jour garde 10 nouvelles au plus, puisque le rappel du matin la propose sans qu'on l'ait demandée (décision de l'utilisateur). Rappel de la charge : chaque carte nouvelle revient dans 2 à 3 jours (T-08 CA-6), donc les jours suivants comptent plus de cartes à revoir. Lève la règle « rien d'autre à réviser une fois la série faite » (`revueAujourdhui`, décision du 29 novembre 2026) seulement sur demande ; la série du jour elle-même ne change pas. Bloc compact sous la carte du jour, plutôt qu'un bouton sur la carte verte (proposition de l'utilisateur, 4 décembre 2026) : la carte verte garde son message, ce qui vient ensuite se lit en dessous dans le fil, et le fond translucide dit que c'est facultatif (l'ambre reste à ce qui est à faire) ; forme simplifiée à sa demande (ni pastille, ni nombre en grand, ni barre). Pas de maquette, jugé à l'essai ; à l'essai du 4 décembre 2026, trait du fil entre la carte terminée et le bloc, et une question au lieu de « Encore 14 cartes » (remarques de l'utilisateur). Essai : sur le Galaxy, terminer la séance du jour d'un cours qui a encore des cartes nouvelles débloquées, puis « Réviser » dans le bloc de la séance de plus. Prête.

## US-48 Approfondir une carte avec le service d'IA pendant la révision
Épic C · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écran : 5. Séance · Dépend de : US-23, US-39

En tant qu'apprenant, je veux demander une explication plus poussée d'une carte que je ne comprends pas, tirée de mon cours, afin de comprendre au lieu d'apprendre par cœur.

**Critères d'acceptation**
1. Étant donné une carte en séance dont la réponse est visible, alors la rubrique « En savoir plus » se termine par un bouton « Approfondir » (icône ampoule, contour).
2. Étant donné « Approfondir », quand j'appuie, alors Strata envoie au service d'IA de la clé la carte, son éclaircissement et le texte de sa section d'origine, sans recherche sur internet ; pendant l'attente, le bouton montre une roue et la séance reste utilisable (noter la carte est permis).
3. Étant donné la réponse du service, alors l'approfondissement s'affiche sous l'éclaircissement, précédé de la mention « Rédigé par l'IA, non vérifié », et il est enregistré avec la carte : la fois suivante, il s'affiche sans nouvelle demande et le bouton disparaît.
4. Étant donné une carte sans section d'origine (ajoutée à la main, US-46), alors l'approfondissement s'appuie sur la carte seule, et la mention le dit (« sans le texte du cours »).
5. Étant donné pas de connexion, pas de clé ou un refus du service, alors une notification rouge le dit (« Pas de connexion : l'approfondissement n'a pas été demandé. ») et rien n'est enregistré ; la séance continue.
6. Étant donné un approfondissement, alors il est aussi visible à la vérification et dans la liste des cartes du module, avec la même mention.
7. Étant donné le lecteur d'écran, alors le bouton se lit « Approfondir la carte avec l'IA », puis l'approfondissement est annoncé à son arrivée.

Remarque : version 2, hors cahier des charges (idée V2-28, retenue après le sprint 6, 4 décembre 2026 : à partir des sections du cours, sans recherche web). Coût : une demande par carte au plus, avec le modèle choisi (US-39) ; la consigne d'approfondissement est courte et fixée dans le code. Données : un champ de la carte, mise à jour du schéma. US-42 : la phrase de ce qui est envoyé couvre déjà les sections. Petite adaptation de la carte : pas de maquette, jugée à l'essai. Lexique : approfondissement.

## US-68 Expliquer mon erreur
Épic C · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 6. Séance, 7. Séance revue · Dépend de : US-31, US-48, US-53

En tant qu'apprenant, je veux que l'IA m'explique pourquoi ma réponse est fausse, afin de ne pas refaire la même erreur.

**Critères d'acceptation**
1. Étant donné une réponse fausse à un QCM, tapée ou remise dans l'ordre, quand la correction s'affiche, alors « En savoir plus » se termine par « Expliquer » (icône ampoule, contour) à la place d'« Approfondir » ; une réponse juste, ou une question ouverte, garde « Approfondir ».
2. Étant donné « Expliquer », quand j'appuie, alors Strata envoie au service d'IA la carte et ma réponse, sans le texte du cours ; pendant l'attente, le bouton montre une roue et la séance reste utilisable.
3. Étant donné l'explication reçue, alors elle remplace le bouton, précédée de « Votre erreur, expliquée par l'IA, non vérifié », et elle est enregistrée avec cette révision, pas avec la carte : la prochaine fois que la carte revient, elle ne s'affiche pas.
4. Étant donné la séance revue, alors la carte montre l'explication reçue ce jour-là.
5. Étant donné « Compter juste » (US-53 CA-4), alors « Expliquer » et l'explication s'effacent, et « Approfondir » revient.
6. Étant donné pas de connexion, pas de clé ou un refus du service, alors une notification rouge le dit et rien n'est enregistré ; le bouton reste.
7. Étant donné le lecteur d'écran, alors le bouton se lit « Expliquer mon erreur avec l'IA », puis l'explication est annoncée à son arrivée.
8. Étant donné « Approfondir » ou « Expliquer » sur une phrase à trous ou à compléter, alors la phrase entière part avec la carte ; une carte sans section d'origine n'annonce pas de texte de cours.

Remarque : version 2, hors cahier des charges (demande de l'utilisateur le 11 décembre 2026, à l'essai d'US-54). Le CA-8 corrige un défaut d'US-48 : la phrase n'était pas envoyée. Coût : une demande par erreur au plus, seulement à l'appui ; sans le texte du cours, 80 mots au plus, effort faible. Données : `revision.explication`, schéma 31. Pas de maquette : petite adaptation, jugée à l'essai. Lexique : explication d'une erreur. Faite, essai bon le 11 décembre 2026.

## US-52 Écouter un mot pendant la révision
Épic C · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Écran : 6. Séance · Dépend de : US-51

En tant qu'apprenant d'une langue, je veux entendre le mot ou la phrase d'une carte, afin d'apprendre sa prononciation.

**Critères d'acceptation**
1. Étant donné une carte d'un cours de langue, en séance, alors un haut-parleur, à droite du texte et sans libellé, lit ce qui est écrit dans la langue apprise, par la synthèse vocale d'Android, sans connexion.
2. Étant donné une carte dont la réponse est dans la langue apprise, alors « Écouter » ne lit la réponse qu'après « Révéler », pour ne pas la donner.
3. Étant donné un téléphone sans voix pour cette langue, alors le bouton n'apparaît pas, et la fiche du cours dit comment en installer une.
4. Étant donné le lecteur d'écran, alors le haut-parleur se lit « Écouter ».

Remarque : version 2, hors cahier des charges (lot « langue », T-16, 7 décembre 2026). La dictée (US-53) s'en sert. Prononciation et répétition à voix haute viendront plus tard. Faite le 10 décembre 2026 : voix d'Android installée sur le téléphone (accent britannique pour l'anglais, s'il y est), sans paquet ajouté ; rien à lire sur une carte écrite à la main ou tirée d'un document, dont la langue n'est pas connue. Essai : un haut-parleur à droite du texte au lieu d'un bouton avec libellé, trop gros.

## US-69 Régler la voix des cours de langue
Épic C · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 6. Séance, 8. Paramètres · Dépend de : US-49, US-52, US-53

En tant qu'apprenant d'une langue, je veux choisir la voix et sa vitesse, afin de comprendre ce qu'elle dit.

**Critères d'acceptation**
1. Étant donné au moins un cours de langue, alors Paramètres porte, dans « Apprentissage », « Voix » (une ligne par langue apprise, s'il y en a plusieurs) et « Vitesse de la voix » (normale au départ, ou lente), réglées selon la règle des champs ; le choix vaut pour « Écouter » et la dictée de tous les cours de cette langue.
2. Étant donné le volet « Voix », alors il propose « Celle du téléphone » (le départ), puis toutes les voix de la langue installées, des moteurs de Samsung et de Google, rangées par accent et nommées simplement (« Britannique 1 », « Américaine 2 »), chacune avec un haut-parleur qui lit la même phrase courte ; s'il n'y en a qu'une, la ligne « Voix » n'apparaît pas.
3. Étant donné le volet « Vitesse de la voix », alors chaque vitesse s'écoute de même ; la vitesse normale est celle réglée dans Android.
4. Étant donné une voix choisie, puis retirée du téléphone, alors Strata lit avec une autre voix de la langue, sans erreur.
5. Étant donné le lecteur d'écran, alors les haut-parleurs se lisent « Écouter la voix Américaine 2 », « Écouter la vitesse lente ».

Remarque : version 2, hors cahier des charges (demande de l'utilisateur le 11 décembre 2026 : la voix n'est pas toujours comprise). Strata impose aujourd'hui l'accent britannique (`Voix.kt`), que le réglage d'Android ne change pas. Plusieurs voix à comparer au lieu du seul accent : demande de l'utilisateur, le même jour. Vérifier d'abord quelles voix chaque moteur donne sur le Galaxy ; une voix qui demande une connexion n'est pas proposée. Le choix est propre au téléphone : après une restauration sur un autre, CA-4. Aucun coût d'IA. Données : deux réglages de plus sur `parametres`, mise à jour du schéma. D'abord codés sur la fiche du cours, déplacés dans Paramètres à l'essai (utilisateur, 11 décembre 2026 : un réglage est global, sauf raison d'être décliné par cours). Pas de maquette : lignes et volets déjà existants. Lexique : voix, moteur de voix, vitesse de lecture.

## US-53 Répondre en tapant : phrase à trous et dictée
Épic C · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écran : 6. Séance · Dépend de : US-51, US-52, US-57, US-59

En tant qu'apprenant d'une langue, je veux taper la réponse, afin de produire le mot à la bonne forme et d'apprendre à l'écrire.

**Critères d'acceptation**
1. Étant donné une phrase à trous, alors la carte montre la traduction de la phrase et la phrase de la langue apprise dont il manque le mot ; je tape le mot à la bonne forme et « Vérifier » juge.
2. Étant donné une dictée, alors Strata prononce la phrase (« Réécouter » à volonté) ; je tape ce que j'entends et « Vérifier » juge. Sans voix pour cette langue sur le téléphone (US-52 CA-3), la dictée n'est pas proposée.
3. Étant donné une réponse tapée, alors elle est juste si elle égale la réponse, sans tenir compte des majuscules, des espaces en trop, de la ponctuation, de la forme des apostrophes ni, en anglais, des contractions courantes (*don't*, *do not*).
4. Étant donné une réponse refusée, alors la carte montre la bonne réponse, ce qui diffère (sans la couleur seule), et « Compter juste » ; l'appui la compte juste, une fois.
5. Étant donné le verdict, alors il est noté comme un QCM (poids 2, RG-35) et annoncé dans la notification habituelle (US-13 CA-7).
6. Étant donné le clavier ouvert, alors la carte et « Vérifier » restent visibles au-dessus.
7. Étant donné le lecteur d'écran, alors le champ se lit avec la phrase à compléter.
8. Étant donné un mot dont les cartes sont acceptées, alors l'application fabrique elle-même sa phrase à trous et sa dictée à partir de la phrase exemple et de la traduction déjà vérifiées, si leur type est coché (US-57) : sans appel au service d'IA, sans vérification, hors du nombre de cartes par module ; elles prennent leur échelon (US-59), après les types d'US-51.
9. Étant donné une phrase où l'application ne retrouve pas le mot, ou une de ses formes régulières, alors elle ne fabrique pas la phrase à trous, sans rien signaler.
10. Étant donné les mots déjà acceptés avant cette version, alors leurs exercices sont fabriqués à la mise à jour, une seule fois, et la mémorisation des autres cartes ne change pas.

Remarque : version 2, hors cahier des charges (T-16, 7 décembre 2026). Réécrite le 10 décembre 2026 à la préparation du sprint 9, d'accord avec l'utilisateur : exercices fabriqués par l'application au lieu du service d'IA ; la saisie des formes des verbes irréguliers est retirée. Nouveau type de carte « réponse à saisir », jugé par l'application : lignes de `type_carte`, mise à jour du schéma, essayée sur une copie de sauvegarde. Maquette commune avec US-54 avant de coder. La saisie allonge la révision : recaler la charge prévue (US-58) à l'essai. Aucun coût d'IA. Comment essayer : mot à l'échelon de la phrase à trous, en ne laissant cochés que les types voulus dans un module d'essai. Lexique : réponse à saisir, phrase à trous, dictée. Faite : schéma 24 ; la dictée se lit seule une fois à l'arrivée ; dictée échelon 7, phrase à trous échelon 5 (6 gardé à US-54) ; un type coché plus tard vaut aussi pour les mots acceptés ; un mot sans phrase exemple traduite n'a pas d'exercice. À l'essai : un simple trait sous la réponse au lieu d'un cadre ; « Pause » ferme le clavier avant d'afficher sa feuille. Pour essayer sans attendre : construction avec `--dart-define=STRATA_ESSAI_EXERCICES=true` (les exercices d'abord). Essai bon le 10 décembre 2026.

## US-54 Remettre une phrase dans l'ordre
Épic C · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écran : 6. Séance · Dépend de : US-51, US-53, US-57, US-59

En tant qu'apprenant d'une langue, je veux reconstruire une phrase à partir de ses mots mélangés, afin d'apprendre l'ordre des mots.

**Critères d'acceptation**
1. Étant donné une phrase à reconstruire, alors la carte montre sa traduction et, dessous, ses mots en étiquettes mélangées.
2. Étant donné une étiquette touchée, alors elle monte dans la ligne de réponse, à la suite ; touchée dans la ligne, elle redescend.
3. Étant donné toutes les étiquettes placées, alors « Vérifier » juge : juste si l'ordre est celui de la phrase (deux étiquettes identiques se valent).
4. Étant donné une réponse fausse, alors la bonne phrase s'affiche sous la mienne, les mots mal placés marqués sans la couleur seule, et « Compter juste » comme pour une réponse tapée (US-53 CA-4), car un autre ordre peut être correct.
5. Étant donné le verdict, alors il est noté comme un QCM (poids 2) et annoncé dans la notification habituelle.
6. Étant donné le lecteur d'écran, alors chaque étiquette se lit avec sa place (« went, à placer »), et la ligne de réponse se relit en entier.
7. Étant donné un mot dont les cartes sont acceptées, alors l'application fabrique la phrase à reconstruire comme en US-53 CA-8 et CA-10, si le type est coché et si la phrase compte de quatre à douze mots.

Remarque : version 2, hors cahier des charges (T-16, 7 décembre 2026). Réécrite le 10 décembre 2026 à la préparation du sprint 9 : exercice fabriqué par l'application, sans service d'IA ; « étiquettes pièges » retirées (un réglage de plus, à reprendre si l'exercice est trop facile). Nouveau type de carte, jugé par l'application. Maquette commune avec US-53. Aucun coût d'IA. Lexique : phrase à reconstruire, étiquette. Faite, essai bon le 11 décembre 2026 : schéma 30 ; échelon 6, avant la dictée ; les mots à déplacer, au plus petit nombre, sont marqués (un mot déplacé ne marque pas toute la phrase) ; un nom propre garde sa majuscule, sauf en début de phrase ; les types alternés (US-64) comptent trois exercices. Pour essayer sans attendre : construction avec `--dart-define=STRATA_ESSAI_EXERCICES=true`.

## US-65 Lire une phrase à voix haute
Épic C · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 6. Séance, 10. Fiche du cours · Dépend de : US-52, US-53, US-57, US-59

En tant qu'apprenant d'une langue, je veux lire une phrase à voix haute, voir ce que le téléphone a compris et recommencer, afin d'améliorer ma prononciation.

**Critères d'acceptation**
1. Avant la maquette et l'écran, en une demi-journée au plus : étant donné dix phrases lues, la moitié avec une faute voulue, alors la reconnaissance d'Android et celle d'un service d'IA sont comparées ; l'utilisateur choisit. *Fait le 11 décembre 2026, voir la remarque.*
2. Étant donné un cours de langue, alors « À voix haute » est un type de cartes de plus, non coché au départ ; coché, l'application fabrique l'exercice des mots acceptés, sans appel au service d'IA (comme US-53 CA-8) ; il prend le dernier échelon, après la dictée.
3. Étant donné une phrase lue après « Lire », alors elle reçoit d'une à cinq étoiles selon la part de ses mots compris par le téléphone (cinq : tous ; quatre : 80 % ; trois : 60 % ; deux : 40 %) ; dès quatre, la carte est juste. J'ai trois essais, le meilleur compte ; sans en réussir un, la carte est fausse, et « Compter juste » la rattrape (US-53 CA-4).
4. Étant donné une lecture, alors les mots de la phrase qui n'ont pas été compris sont marqués, sans la couleur seule, au-dessus de ce que le téléphone a compris.
5. Étant donné une case d'essai, alors son haut-parleur fait réentendre ma lecture ; l'enregistrement s'efface à la carte suivante.
6. Étant donné « Passer », avant la première lecture, alors ni cette carte ni les autres à voix haute de la séance ne sont notées.
7. Étant donné un silence ou une coupure, alors l'essai ne compte pas ; sans micro autorisé ou sans reconnaissance pour la langue, l'exercice n'est pas proposé et la séance continue.
8. Étant donné le lecteur d'écran, alors chaque essai se lit avec ses étoiles, « Essai 1, 3 étoiles sur 5, s'écouter ».

Remarque : version 2, hors cahier des charges (demande de l'utilisateur, 10 décembre 2026, pour le sprint 10). Essai de CA-1 : sur cinq fautes voulues, Android en a repéré deux et Mistral (Voxtral Transcribe 3) une ; une note d'étoiles demandée à Mistral a été écartée, car il donne quatre étoiles à un silence. Décision de l'utilisateur : une note imparfaite suffit pour s'entraîner ; Strata compte les mots compris par Android, réussie dès quatre étoiles. L'exercice dit si l'on est compris, pas si chaque son est juste. Maquette : variante B, plus un haut-parleur par essai et des étoiles sans contour bleu ; après essai, « Lire » en grand bouton rond sous les essais, « Passer » à côté de « Pause », sans étoiles dans le cadre vert. Aucun coût d'IA. Nouvelle autorisation, le micro ; la voix peut passer par le service vocal d'Android, hors du téléphone : à dire dans la notice des testeurs et « À propos ». Schéma 33 (un type de carte). Lexique : reconnaissance vocale.

## US-70 Proposer une séance de plus même s'il reste un autre cours à réviser
Épic C · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Écran : 1. Accueil · Dépend de : US-43

En tant qu'apprenant de plusieurs cours, je veux enchaîner une séance de plus sur un cours terminé pour aujourd'hui, même si un autre cours reste à réviser, afin de choisir ce que je travaille.

**Critères d'acceptation**
1. Étant donné deux cours à réviser, quand la séance de l'un est terminée, alors la séance de plus est proposée pour ce cours s'il a encore des cartes disponibles (US-43 CA-1), sans attendre l'autre.
2. Étant donné un cours dont la séance du jour n'est pas terminée, alors aucune séance de plus n'est proposée pour lui ; la carte du jour propose toujours sa séance en premier.
3. Étant donné une séance de plus commencée avant la séance du jour de l'autre cours, alors cette dernière reste proposée, inchangée.

Remarque : version 2, hors cahier des charges (défaut relevé le 11 décembre 2026). Bloc existant, pas de maquette. Aucun coût d'IA. Essai : dans Strata, un jour où deux cours sont à réviser, en terminer un.

## US-59 Réviser un mot échelon par échelon
Épic C · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 6. Séance, 9. Cartes du module · Dépend de : US-51, T-08

En tant qu'apprenant d'une langue, je veux ne voir qu'une carte d'un mot à la fois, de la plus facile à la plus difficile, afin de ne pas réviser le même mot sous quatre formes le même jour.

**Critères d'acceptation**
1. Étant donné les cartes acceptées d'un mot, alors une seule est active à la fois (échelle du mot), dans l'ordre : reconnaissance, sens, définition, formes, phrase à trous, phrase à reconstruire, dictée, parmi les types cochés (US-57 ; le premier échelon est le premier type coché) ; les autres attendent leur échelon, hors de la série du jour.
2. Étant donné la carte active d'un mot que FSRS ne reprogramme pas avant l'écart du « Rythme des mots » (Rapide 2 jours, Normal 7 jours, Approfondi 21 jours), alors la carte de l'échelon suivant devient active au plus tôt le lendemain, en carte nouvelle hors du quota (US-58), et la précédente est acquise : elle n'est plus proposée et compte comme retenue dans la rétention du module. La dernière carte de l'échelle continue de revenir. Le rythme se règle dans Paramètres, section « Apprentissage » (Normal au départ), et sur la fiche d'un cours de langue, bloc « Apprentissage » (« Comme dans Paramètres » au départ) ; un choix vaut aussitôt, aussi pour les mots déjà appris.
3. Étant donné la liste des cartes du module (écran 9), alors chaque carte d'un mot montre son échelon (« 2 sur 5 ») ; une carte acquise y est marquée comme retenue (US-09 CA-1).
4. Étant donné un mot dont une carte est rejetée à la vérification, alors l'échelle saute cet échelon.
5. Étant donné un cours qui n'est pas de langue, alors rien ne change.

6. Étant donné une carte en séance, alors une consigne au-dessus de la question, de la même forme que le titre « Réponse », dit quoi faire, dans la langue apprise du cours s'il y en a une : « Que veut dire ce mot ? », « Comment le dit-on en anglais ? », « Donnez le mot et sa définition. », « Donnez les formes de ce verbe. », « Remettez les mots dans l'ordre. », « Retrouvez le mot qui manque. » (phrase à trous), « Appliquez la règle. » (phrase à compléter, la règle en dessous), « Traduisez cette phrase en anglais. », « Lisez cette phrase à voix haute. », « Répondez de tête. » ; un QCM de cours et une dictée n'en ont pas ; la zone où l'on répond s'intitule « Réponse » ; chaque consigne tient sur une ligne ; l'étiquette d'une carte de mot dit son exercice (« Sens du mot », « Trouver le mot », « Définition », « Formes »), celle d'une phrase à compléter dit « Grammaire », et la question perd « (définition) », « (formes) » ou « Traduisez : » (retours des utilisateurs clés du 19/12).
Remarque : version 2, hors cahier des charges ; découpée d'US-51 (ses anciens CA-5, CA-6 et CA-9) le 9 décembre 2026, à la préparation du sprint 8 : la règle touche la série du jour et la rétention. Échelle du mot : les cartes d'une même ressource « mot ». Données : `parametres.rythme_mots` et `cours.rythme_mots`, schéma 21 ; l'échelon et « acquise » se déduisent des cartes, sans colonne. Essai bon le 10 décembre 2026 : le seuil fixe de 21 jours, trop long, est devenu un réglage (général et par cours, décision de l'utilisateur). Sans effet sur le coût de l'IA. Pas de maquette : une étiquette de plus dans la liste. Pour essayer CA-2 : dans « Strata dev », avancer l'échéance de la reconnaissance d'un mot à plus de 7 jours. Lexique : échelle du mot, échelon, carte acquise. Ordre de CA-1 remplacé après la reconnaissance par US-74 (13 décembre 2026) : les autres cartes du mot deviennent actives ensemble.

## US-73 Mélanger les cartes d'une séance
Épic C · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Écran : 5. Séance · Dépend de : US-11

En tant qu'apprenant, je veux que les cartes d'une séance passent dans un ordre différent à chaque séance, afin de retenir les réponses et non la suite des cartes.

**Critères d'acceptation**
1. Étant donné une série du jour composée, quand la séance commence, alors ses cartes passent dans un ordre tiré au hasard : cartes à revoir et cartes nouvelles mêlées, modules mêlés.
2. Étant donné la composition de la série, alors elle ne change pas : les cartes à revoir sont choisies en premier, puis les nouvelles, dans les mêmes plafonds (RG-25, US-58) ; seul l'ordre de passage change.
3. Étant donné une séance en pause, quand je la reprends, alors les cartes restantes sont de nouveau mélangées.
4. Étant donné une séance de plus (US-43) ou un cours de langue, alors la règle est la même.

Remarque : version 2, hors cahier des charges ; demandée par l'utilisateur le 13 décembre 2026, à l'essai d'US-70. Le mélange se fait à l'affichage, comme celui des propositions d'un QCM (US-12 CA-10) : la série enregistrée garde son ordre. Pas de maquette. Aucun coût d'IA.


## US-74 Réviser les cartes d'un mot sans ordre imposé après la reconnaissance
Épic C · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 6. Séance, 9. Cartes du module · Dépend de : US-59, US-64

En tant qu'apprenant d'une langue, je veux, une fois un mot reconnu, travailler ses autres cartes sans attendre leur tour, afin de reconstruire une phrase ou de l'écrire sous la dictée sans attendre plusieurs semaines.

**Critères d'acceptation**
1. Étant donné les cartes acceptées d'un mot, tant que sa reconnaissance n'est pas passée (écart du rythme des mots, US-59 CA-2), alors elle est sa seule carte active ; sans carte de reconnaissance, c'est la première dans l'ordre des types.
2. Étant donné la reconnaissance passée, alors elle est acquise, et toutes les autres cartes du mot deviennent actives ensemble, sans ordre entre elles (sens ou définition, formes, exercice de phrase : un seul par groupe, US-64).
3. Étant donné plusieurs cartes actives d'un mot, quand la série du jour est composée, alors une seule y entre, et le mot n'en donne pas d'autre ce jour-là (règle déjà en place) : la carte à revoir la plus en retard, sinon une carte nouvelle tirée au hasard, hors du quota de mots nouveaux (US-58).
4. Étant donné une carte active passée, alors elle est acquise : elle n'est plus proposée et compte comme retenue ; la dernière carte non acquise du mot continue de revenir.
5. Étant donné la liste des cartes du module (écran 9), alors l'étiquette « 2 sur 5 » disparaît ; une carte acquise reste marquée comme retenue (US-59 CA-3), une carte en attente de la reconnaissance est marquée « Après la reconnaissance ».
6. Étant donné un mot déjà commencé, alors la règle s'applique tout de suite, sans mise à jour du schéma : ses cartes acquises le restent, et ses autres cartes deviennent actives si sa reconnaissance est passée.

Remarque : version 2, hors cahier des charges ; décision de l'utilisateur du 13 décembre 2026, à l'essai d'US-70 : la phrase à reconstruire n'est pas plus difficile que le sens ; l'ordre de l'échelle ne garde un sens que pour la première carte, qui fait découvrir le mot. Remplace l'ordre d'US-59 CA-1 après la reconnaissance ; garde la règle d'un mot par jour et la carte acquise, qui bornent la charge : plus de cartes pendant l'apprentissage d'un mot, autant ensuite. Avec le rythme « Normal », un exercice de phrase arrive au plus tôt environ 7 jours après la première bonne réponse à la reconnaissance, au lieu de trois semaines. La colonne `type_carte.echelon` ne sert plus qu'à repérer la première carte. Le mode d'essai des exercices (`STRATA_ESSAI_EXERCICES`) les fait toujours passer en premier. Pas de maquette : une étiquette changée dans la liste. Aucun coût d'IA. Lexique : échelle du mot, échelon et carte acquise redéfinis.

## US-94 Réviser par notification
Épic C · Version 2 · Taille L
Exigences : aucune (version 2, hors cahier des charges) · Écrans : notification d'Android ; 3. Module (option) ; 5. Séance (reprise) · Dépend de : US-11, US-15, US-35, US-92

En tant qu'apprenant, je veux qu'Android me propose mes cartes du jour une à une en notification pendant que je fais autre chose sur le téléphone, afin de réviser par petites touches et de terminer ma séance sans ouvrir Strata.

**Critères d'acceptation**
1. Étant donné la fiche d'un module, alors une option « Réviser aussi par notification » (interrupteur), désactivée au départ, permet d'en recevoir les cartes en notification ; à la première activation, Android demande l'autorisation des notifications si elle manque.
2. Étant donné un module où l'option est activée, alors seules ses cartes du jour en QCM et ses cartes de mots à question ouverte (sens, définition) peuvent passer en notification ; celles où il faut écrire ou ordonner (dictée, phrase à trous, phrase à reconstruire) restent dans l'application.
3. Étant donné un QCM en notification, alors elle montre la question et trois boutons A, B, C : la bonne proposition et deux fausses tirées parmi les autres, dans un ordre mélangé ; une réponse donne aussitôt, dans la même notification, « Juste » ou « Faux » avec la bonne réponse dans le titre, les flammes gagnées et l'avancement de la séance en dessous (« +3 🔥 · 12 cartes sur 24 »), puis s'efface seule au bout de 10 secondes.
4. Étant donné une question ouverte en notification, alors elle montre la question et « Réponse » ; « Réponse » affiche, dans la même notification, la réponse et les boutons « Je savais » et « À revoir ».
5. Étant donné une réponse donnée par notification, alors elle compte comme en séance : elle fait partie de la séance du jour du cours (son avancement, ses flammes, US-92), la répétition espacée la note comme une réponse juste ou fausse, et la carte ne revient pas le même jour.
6. Étant donné les cartes du jour d'un module où l'option est activée, alors une partie passe en notification au fil de la journée, sans chercher à les faire toutes passer, une seule à la fois : la suivante arrive après la réponse, au bout d'un délai tiré au hasard entre 10 et 20 minutes, entre 9 h et 21 h, jamais pendant que Strata est ouverte, jamais une carte nouvelle avant celles à revoir ; seulement si l'écran est allumé et le téléphone déverrouillé : sinon la carte attend, sans réveiller le téléphone, et arrive peu après le déverrouillage (1 à 3 minutes, au hasard) ; les cartes manquées ne s'accumulent pas, et celles qui restent le soir se font dans Strata (US-95).
7. Étant donné une notification touchée (hors boutons), alors Strata s'ouvre sur cette carte, dans la séance du jour ; « En savoir plus » s'y trouve comme en séance.
8. Étant donné une notification ignorée ou balayée, alors rien n'est compté et la carte reste à faire ; une notification balayée attend une heure avant de revenir.
9. Étant donné une séance commencée par notification, quand j'ouvre Strata, alors la carte du jour dit « Reprendre » et la séance repart là où elle en est (US-15).
10. Étant donné le lecteur d'écran, alors il lit la question, les propositions et les boutons de la notification.

Remarque : version 2, hors cahier des charges (demande de l'utilisateur du 17 décembre 2026 ; règles décidées avec lui le même jour). Trois propositions au lieu de quatre : une notification d'Android a trois boutons au plus ; le QCM est un peu plus facile qu'en séance, à juger à l'essai. **Spike d'abord, borné à une demi-journée, sur le Galaxy** : une notification qui se met à jour avec ses boutons et enregistre une réponse sans ouvrir l'application ; délai réel des notifications programmées sur Samsung (économie de batterie). Maquette des états de la notification (question, réponse, carte ouverte) avant le code. Réglage par module, décidé par l'utilisateur : on choisit les modules qu'on veut revoir au fil de la journée (des mots, plutôt qu'un cours technique) ; il se range dans la fiche du module. Données : une colonne `module.notification` (option du module), à la version suivante du schéma. Décidé le 19 décembre 2026, pendant le spike : délai au hasard de 10 à 20 minutes au lieu de 20, rien quand l'écran est éteint ou verrouillé (toujours actif, sans réglage), flammes dans le résultat. Aucun coût d'IA : rien n'est généré, « En savoir plus » n'appelle l'IA que sur la carte, à la demande. Lexique : « révision par notification », une carte du jour faite depuis une notification d'Android, comptée dans la séance du jour.

## US-95 Être prévenu le soir d'une séance pas terminée
Épic C · Version 2 · Taille S
Exigences : aucune (version 2, hors cahier des charges) · Écrans : notification d'Android ; 8. Paramètres · Dépend de : US-35, US-92

En tant qu'apprenant, je veux qu'Android me prévienne le soir quand ma séance du jour n'est pas terminée, afin de ne pas perdre ma suite de jours par oubli.

**Critères d'acceptation**
1. Étant donné les Paramètres, alors le bloc « Apprentissage » montre, sous le rappel du matin, « Rappel du soir » avec un interrupteur, activé au départ si les notifications sont autorisées, et son heure (20 h au départ, l'horloge d'Android pour la changer).
2. Étant donné l'heure du rappel du soir et une série du jour pas terminée (commencée ou non, en séance ou par notification, US-94), alors une notification le dit : titre « 🔥 Il reste 8 cartes à réviser » (« 1 carte » au singulier), texte « Terminez vos révisions pour gagner vos 24 flammes du jour ! », 24 étant les flammes que rapporteraient les cartes qui restent ; la toucher ouvre Strata sur la carte du jour, qui dit « Reprendre » ou « Réviser ».
3. Étant donné une série du jour terminée, ou aucune carte à revoir ce jour-là, alors aucune notification n'est envoyée.
4. Étant donné un jour, alors il n'y a qu'un rappel du soir au plus.
5. Étant donné le téléphone redémarré, alors le rappel du soir est toujours programmé.

Remarque : version 2, hors cahier des charges (demande de l'utilisateur du 17 décembre 2026, avec US-94). Story à part d'US-94 : elle sert aussi sans la révision par notification. Reprend la programmation et l'autorisation du rappel du matin (US-35). Réglage : l'heure du soir dépend des habitudes de chacun, une valeur fixe ne suffit pas ; il se range dans le bloc « Apprentissage », près du rappel du matin. Données : colonne `parametres.heure_rappel_soir` (20:00 au départ ; vide : désactivé), schéma 42. Décisions du 18 décembre 2026 : texte simplifié par l'utilisateur, sans le jour de suite (« gagner vos flammes du jour » reste vrai même quand le jour de grâce est disponible, « conserver vos flammes » ne l'aurait pas été) ; « cartes à réviser », le mot de la carte du jour ; les flammes à gagner, comme la pastille de la carte du jour ; une image de la flamme avec « +24 », essayée sur le Galaxy le même jour, rendait mal : remplacée par l'emoji 🔥 en tête du titre, visible notification repliée. Comme le rappel du matin, les 7 prochains soirs sont programmés d'avance et reprogrammés à l'ouverture et en fin de séance : un rappel encore en place à l'heure dite veut dire qu'aucune séance n'a été terminée depuis ; la révision par notification (US-94) devra reprogrammer aussi. Rappel inexact : le Galaxy le livre jusqu'à une heure après (rappel à l'heure pile : story à part). Rien ne pousse à réviser plus que la série du jour (RG-25). Pas d'écran nouveau, donc pas de maquette. Aucun coût d'IA.

---

## US-96 S'entraîner à lire à voix haute
Épic C · Version 2 · Taille M
Exigences : aucune (version 2, hors cahier des charges) · Écrans : 6. Séance · Dépend de : US-52, US-65

En tant qu'apprenant d'une langue, je veux lire à voix haute toute phrase que je peux écouter en séance, et savoir ce que le téléphone en a compris, afin de travailler ma prononciation sans que cela compte dans ma révision.

**Critères d'acceptation**
1. Étant donné, en séance d'un cours de langue, un haut-parleur à côté d'une phrase visible dans la langue apprise (question, propositions, réponse, correction d'une dictée ou d'une phrase à compléter, phrase reconstruite), alors un micro discret est à sa droite ; pas de micro tant qu'une dictée cache sa phrase, ni sur la carte « À voix haute » (US-65), ni dans Paramètres.
2. Étant donné le micro touché, alors le téléphone écoute (le micro devient « Arrêter ») puis s'arrête seul après un silence ; juste sous la ligne lue (pas en bas de la carte : avec deux micros, on ne savait pas laquelle, essai du 18/12) s'affichent les étoiles de la lecture (comme US-65 CA-3 ; pour moins de cinq mots, une étoile par mot, « 1 sur 2 » ; « to », « too » et « two » comptent pour le même mot) et, s'il manque des mots, la phrase avec les mots non compris marqués (comme US-65 CA-4), en petit ; une nouvelle lecture remplace la précédente ; tout s'efface à la carte suivante.
3. Étant donné une lecture, alors elle ne change ni la note de la carte, ni la séance, ni les flammes ; l'enregistrement s'efface aussitôt (pas de réécoute).
4. Étant donné le micro refusé ou la langue non reconnue par le téléphone, alors le micro n'apparaît plus (comme US-65 CA-7) ; un silence ne donne rien.
5. Étant donné le lecteur d'écran, alors le micro se lit « Lire à voix haute », et le résultat « 3 étoiles sur 5 ».

Remarque : version 2, hors cahier des charges ; retours de l'utilisateur du 18 décembre 2026 (« lire à voix haute partout où l'on peut écouter, les étoiles dessous comme la dictée, sans points »), ajoutée au sprint 15. Reprend les briques d'US-65 (écoute, comparaison, étoiles, mots marqués) ; consigne : rester discret pour ne pas alourdir la carte. Aucun appel au service d'IA : la reconnaissance se fait sur le téléphone, coût nul.
