# Spike US-94 : réviser depuis une notification

19 décembre 2026, sur le Galaxy A55, dans « Strata dev » (version de débogage). Sonde jetable : branche `spike/us-94`, jamais fusionnée.

**Conclusion : faisable.** Aucun obstacle trouvé ; US-94 reste de taille L.

## Ce qui est prouvé

| Question | Résultat |
|---|---|
| Une réponse s'enregistre, Strata fermée | oui : fermée à 13 h 46 min 54 s, bouton touché à 13 h 47 min 02 s, réponse en base |
| La même notification montre « Juste » ou « Faux » | oui, en 1,8 s quand Android doit relancer Strata, 0,6 s sinon |
| La question suivante arrive, Strata fermée | oui : deux fois après 20 minutes, téléphone débranché, à la seconde près |
| Rien ne passe écran éteint ou verrouillé | oui : prévue à 13 h 51, écran rallumé à 13 h 55 min 16 s, arrivée à 13 h 58 min 26 s |

## Ce que la sonde apprend pour le code

- `flutter_local_notifications` suffit pour les boutons (`cancelNotification: false`, puis `show` avec le même numéro) et pour l'effacement au bout de 10 s (`timeoutAfter`).
- Le résultat se met dans le **titre** : dans le texte, l'utilisateur ne le voyait pas.
- La bibliothèque programme une notification sans pouvoir regarder l'écran. Il faut un petit module Android à nous (paquet local) : une alarme qui ne réveille pas le téléphone (`RTC`), la vérification de l'écran et du verrouillage, puis du code Dart lancé sans écran. Ce code choisit la carte au dernier moment : jamais une carte déjà faite dans Strata.
- La bibliothèque sait signaler une notification balayée (`dismissIsolate`), sans code Android.
- Toucher le texte de la notification ouvre l'application et efface la question.

## Ce qui n'est pas vérifié

- Une notification balayée qui revient (CA-8).
- Le redémarrage du téléphone : l'alarme de notre module est à reprogrammer.
- L'heure pile non autorisée : la question peut arriver plus tard.
- Plusieurs jours sans ouvrir Strata : Samsung peut la mettre en veille.
- La base de Strata ouverte en même temps par l'application et par la réponse (la sonde avait la sienne).
