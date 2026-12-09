# Environnement de développement : relier le téléphone

Procédure de T-01 (critère 4) : rétablir la liaison entre le PC et le téléphone de test en moins de 5 minutes, après un redémarrage du téléphone ou du PC. Les versions des outils et leur installation sont dans le [README](../README.md#environnement-technique).

## Depuis le 9 décembre 2026 : installer par l'adb de Windows

usbipd lâchait sur les gros fichiers (installation de 64 Mo de plus de 5 minutes, puis échouée, téléphone détaché tout seul). Le téléphone est désormais **laissé à Windows** et la version s'installe avec l'`adb` de Windows, en une dizaine de secondes :

```bash
scripts/installer-telephone.sh
```

Mis en place une fois :

1. Outils Android pour Windows (« platform-tools » de Google) décompressés dans `C:\Users\ronan.guillou\Android\platform-tools`, sans droits d'administrateur.
2. PowerShell administrateur : `usbipd unbind --hardware-id 04e8:6860` (le téléphone n'est plus prêté à Ubuntu).
3. Pilote USB Samsung pour Android (developer.samsung.com/android-usb-driver) : l'interface s'appelle alors « SAMSUNG Android ADB Interface ». Sans lui, Windows met le pilote générique WinUSB et l'`adb` de Windows ne voit pas le téléphone.

Pour lire le journal du téléphone : `/mnt/c/Users/ronan.guillou/Android/platform-tools/adb.exe logcat`. La procédure usbipd ci-dessous reste pour mémoire ; elle n'est plus utilisée.

## Principe (usbipd, jusqu'au 9 décembre 2026)

Le téléphone est relié **par câble USB**. Le débogage sans fil n'a pas pu être utilisé : le réseau Wi-Fi n'était pas accessible pour relier le PC et le téléphone (23 novembre 2026).

Le câble est branché sur le PC Windows, mais les outils (Flutter, `adb`) tournent dans Ubuntu (WSL). **usbipd-win** fait le pont : il retire le téléphone à Windows et le prête à Ubuntu.

| Terme | Sens |
|---|---|
| `adb` (Android Debug Bridge) | outil qui pilote le téléphone depuis le PC : installer, lancer, déboguer |
| usbipd-win | logiciel Windows qui partage un appareil USB avec WSL |
| partager (`bind`) | autoriser Windows à prêter l'appareil ; à faire une seule fois, la décision survit aux redémarrages |
| partage forcé (`--force`) | Windows lâche complètement l'appareil ; indispensable ici, sinon le pilote Samsung ou Lien avec Windows reprend le téléphone une seconde après |
| rattacher (`attach`) | prêter effectivement l'appareil à WSL ; à refaire après chaque débranchement ou redémarrage |
| règle udev | règle Linux qui donne aux utilisateurs du groupe `plugdev` le droit d'accéder au téléphone |

Téléphone de test : Samsung Galaxy A55 (SM-A556B), Android 17, identifiant matériel `04e8:6860`.

## Installation (une seule fois)

Déjà faite le 23 novembre 2026. À refaire seulement sur un nouveau PC ou un nouveau téléphone.

1. **Windows** : installer usbipd-win avec le fichier `.msi` de [github.com/dorssel/usbipd-win/releases](https://github.com/dorssel/usbipd-win/releases) (version 5.3.0). `winget` n'est pas disponible dans le PowerShell administrateur de ce poste.
2. **Téléphone** :
   - Paramètres › Sécurité et confidentialité › **Bloqueur automatique** : désactivé (sinon le débogage est refusé) ;
   - Paramètres › À propos du téléphone › toucher 7 fois « Numéro de build » ;
   - Options pour les développeurs › **Débogage USB** : activé.
3. **Windows, PowerShell administrateur**, téléphone branché :
   ```
   usbipd bind --force --hardware-id 04e8:6860
   ```
4. **Ubuntu**, règle udev (mot de passe sudo) :
   ```bash
   echo 'SUBSYSTEM=="usb", ENV{ID_USB_INTERFACES}=="*:ff4201:*", MODE="0660", GROUP="plugdev"' | sudo tee /etc/udev/rules.d/51-android.rules && sudo udevadm control --reload-rules
   ```
5. **Ubuntu** : `scripts/brancher-telephone.sh`, puis accepter sur le téléphone déverrouillé « Autoriser le débogage USB », case « Toujours autoriser sur cet ordinateur » cochée.

## Au quotidien (après un redémarrage du PC ou du téléphone, ou un débranchement)

1. Brancher le câble, déverrouiller le téléphone.
2. Dans Ubuntu, depuis le dépôt :
   ```bash
   scripts/brancher-telephone.sh
   ```
   Le script rattache le téléphone à WSL, attend qu'`adb` le voie, et finit par « Téléphone prêt. ». Mesuré : 3 à 5 secondes.
3. Lancer l'application : F5 dans VS Code, ou `flutter run`.

Pendant que le téléphone est rattaché à WSL, Windows ne le voit plus (pas d'accès à ses fichiers dans l'Explorateur) ; il continue de se recharger.

## Voir un écran dans VS Code (aperçu de widgets)

L'aperçu de widgets (Widget Preview) affiche dans VS Code, sans téléphone, les écrans marqués `@Preview` dans le code.

- Ouvrir la vue « Flutter Widget Preview » de la barre latérale, ou `Ctrl+Maj+P` › « Flutter: Show Widget Preview » ; le premier affichage prend environ 30 secondes.
- Le panneau ne montre que les aperçus du **fichier ouvert** dans l'éditeur : « No previews detected » veut souvent dire qu'on regarde un autre fichier.
- Après un changement de configuration de Flutter (`flutter config`), recharger la fenêtre : `Ctrl+Maj+P` › « Developer: Reload Window ».
- Dans le nom d'un aperçu, écrire l'apostrophe typographique ’ : une apostrophe droite fait planter la génération (Flutter 3.50.1).

## En cas de problème

| Message ou symptôme | Cause | Remède |
|---|---|---|
| « Téléphone non branché, ou débogage USB désactivé » | câble, mode USB, ou débogage coupé | rebrancher ; vérifier Options pour les développeurs › Débogage USB |
| « Le téléphone n'est pas partagé » | partage perdu (nouveau port USB, réinstallation) | PowerShell administrateur : `usbipd bind --force --hardware-id 04e8:6860` |
| `unauthorized` | le téléphone n'a pas encore autorisé ce PC | déverrouiller le téléphone et accepter ; sinon couper puis remettre le débogage USB |
| usbipd indique « Attached » mais `adb devices` est vide | le débogage USB s'est coupé sur le téléphone (vu le 23 novembre 2026 après plusieurs reconnexions) | réactiver Options pour les développeurs › Débogage USB, puis relancer le script |
| le téléphone se détache une seconde après le rattachement | partage non forcé | refaire le `bind` avec `--force` |
| « Débogage bloqué par le Bloqueur automatique » | protection Samsung réactivée | Paramètres › Sécurité et confidentialité › Bloqueur automatique : désactiver |
| `adb install` reste bloqué plusieurs minutes | vu au premier essai, cause non établie (vérification du téléphone ?) | interrompre et relancer ; le second essai a réussi |

Revenir en arrière (rendre le téléphone à Windows) : `usbipd unbind --hardware-id 04e8:6860` dans PowerShell administrateur.
