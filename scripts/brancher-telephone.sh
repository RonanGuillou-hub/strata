#!/usr/bin/env bash
# Relie le téléphone de test (branché en USB sur le PC Windows) à Ubuntu (WSL), puis vérifie qu'adb le voit.
# Procédure complète : docs/environnement.md.
# Usage : scripts/brancher-telephone.sh [VID:PID]   (par défaut 04e8:6860, Galaxy A55 en mode débogage)
set -u

ID="${1:-04e8:6860}"
USBIPD="/mnt/c/Program Files/usbipd-win/usbipd.exe"
export PATH="$HOME/Android/Sdk/platform-tools:$PATH"

if [ ! -x "$USBIPD" ]; then
  echo "usbipd-win est introuvable côté Windows : voir docs/environnement.md, étape 1." >&2
  exit 1
fi

# Juste après un branchement ou un détachement, Windows met quelques secondes à relister le téléphone.
for _ in $(seq 1 10); do
  ligne=$("$USBIPD" list | grep -i "$ID" | head -1 | tr -d '\r')
  [ -n "$ligne" ] && break
  sleep 1
done
if [ -z "$ligne" ]; then
  echo "Téléphone $ID non branché, ou débogage USB désactivé sur le téléphone." >&2
  exit 1
fi
echo "Windows : $ligne"

case "$ligne" in
  *Attached*) echo "Déjà relié à WSL." ;;
  *"Not shared"*)
    echo "Le téléphone n'est pas partagé. Dans PowerShell administrateur : usbipd bind --force --hardware-id $ID" >&2
    exit 1 ;;
  *)
    relie=non
    for _ in $(seq 1 10); do
      if "$USBIPD" attach --wsl --hardware-id "$ID" 2>/dev/null; then relie=oui; break; fi
      sleep 1
    done
    [ "$relie" = oui ] || { echo "Échec du rattachement : débrancher, rebrancher le câble et relancer." >&2; exit 1; } ;;
esac

for _ in $(seq 1 20); do
  etat=$(adb devices | awk 'NR>1 && $1 != "" {print $2; exit}')
  [ "$etat" = "device" ] && break
  sleep 1
done

adb devices -l
case "$etat" in
  device) echo "Téléphone prêt." ;;
  unauthorized) echo "Accepter « Autoriser le débogage USB » sur le téléphone (déverrouillé), puis relancer." >&2; exit 1 ;;
  *) echo "adb ne voit pas le téléphone : vérifier sur le téléphone que le débogage USB est toujours activé (il se coupe parfois après plusieurs reconnexions) ; sinon débrancher, rebrancher le câble et relancer." >&2; exit 1 ;;
esac
