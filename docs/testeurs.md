# Strata : notice des testeurs

Merci d'essayer **Strata**, une application de révision qui transforme vos cours en cartes de questions, puis vous les fait réviser chaque jour au bon moment. Cette version est un essai : vos remarques comptent.

## 1. Installer

- Il faut un téléphone **Android 13 ou plus récent**. Strata n'existe pas sur iPhone.
- Ouvrez l'**e-mail d'invitation** de Firebase sur votre téléphone, puis « Accepter l'invitation ». Connectez-vous avec un **compte Google lié à l'adresse invitée** ; si elle n'en a pas (une adresse Hotmail, par exemple), la page propose d'en créer un avec cette adresse, sans Gmail.
- Suivez les instructions pour installer l'application **App Tester** de Firebase : c'est elle qui installe Strata et ses mises à jour.
- Dans App Tester, appuyez sur Strata, puis « Télécharger ». Android demande d'**autoriser l'installation d'applications depuis App Tester** : acceptez (Paramètres d'Android, « Installer des applis inconnues », App Tester).
- Les versions suivantes vous sont annoncées **par un e-mail de Firebase**, et par Strata à l'ouverture (« Une nouvelle version de Strata est disponible. », bouton « Installer », qui ouvre App Tester). Installez-la depuis App Tester, par-dessus la précédente. Vos données restent.

## 2. Saisir votre clé d'accès

Strata utilise un service d'intelligence artificielle pour écrire les cartes. La **clé d'accès** est le code qui l'autorise à le faire ; vous la recevez de la personne qui vous a invité, avec une limite de dépense.

Vous la recevez en général sous forme de **QR code**. Dans Strata : roue dentée en haut à droite (**Paramètres**), cadre « Clé d'accès au service d'IA », bouton **Scanner**, puis visez le QR code (Strata demande l'appareil photo la première fois). Vous pouvez aussi coller la clé dans le champ, puis valider ; pour la copier depuis un QR code sans Strata, ouvrez l'appareil photo d'Android ou Google Lens et appuyez sur « Copier le texte ». Strata la vérifie avant de l'enregistrer. Ne la partagez pas. Si vous ne l'avez pas encore saisie, Strata vous la demande au moment de générer vos premières cartes (étape 3 de l'ajout d'un module, « Saisir »).

## 3. Le parcours, en cinq étapes

1. **Créer un cours** : onglet Cours, « + », son nom.
2. **Ajouter un module et ses documents** : un module est une partie du cours (un chapitre) ; ses documents sont vos fichiers (PDF, notebook, Markdown) ou des photos de pages.
3. **Générer les cartes** : Strata découpe les documents en sections et écrit des cartes de questions (quelques minutes).
4. **Vérifier les cartes** : gardez les bonnes, rejetez les mauvaises (balayez à droite ou à gauche), puis validez le module.
5. **Réviser** : chaque jour, la carte du jour propose votre série. Une fois la séance du jour terminée, « Nouvelle révision » en propose une de plus si vous voulez avancer plus vite. Pendant la séance, « Approfondir », à la fin de « En savoir plus », demande au service d'IA une explication plus poussée de la carte (non vérifiée).

Vous pouvez aussi écrire vos propres cartes (« + » dans la liste des cartes d'un module), choisir le modèle du service d'IA (Paramètres), et débloquer ou rebloquer un module à la main (menu « ⋮ » du module).

## 4. Signaler un problème

Le **drapeau** en haut à droite de l'écran (ou « Signaler » sur un message d'erreur rouge) : appuyez-le sur l'écran où le problème se voit, puis décrivez ce qui s'est passé ; une capture de cet écran est jointe si vous le voulez, et le message part par votre messagerie. Un plantage est signalé automatiquement, sans le contenu de vos cours.

## 5. Ce qui quitte votre téléphone

Pour générer les cartes, **les sections de vos documents sont envoyées au service d'IA** de votre clé (Claude ou Mistral) ; quand vous appuyez sur « Approfondir », la carte, son éclaircissement et le texte de sa section le sont aussi. Si vous lisez une phrase à voix haute (exercice « À voix haute » des cours de langue, à cocher), Strata demande le micro ; **le service vocal de votre téléphone, souvent celui de Google, peut envoyer votre voix sur internet** pour la reconnaître. Strata n'en garde l'enregistrement que le temps de la carte, sur le téléphone. Le reste (cours, autres cartes, séances) reste sur le téléphone, sauf vos sauvegardes, les rapports de plantage et la vérification des mises à jour, sans contenu. Détails dans Paramètres, « À propos ».

Pensez à faire une **sauvegarde** de temps en temps : Paramètres, « Sauvegarder ».
