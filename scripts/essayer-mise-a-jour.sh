#!/bin/bash
# Essaie le remplacement de l'app par elle-même, sur la machine de GitHub seulement : il écrit dans /Applications.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "À lancer sur GitHub seulement." >&2; exit 1; fi
app="/Applications/Captures.app"
essai=$(mktemp -d)
dossier="$essai/mises-a-jour"
mkdir "$dossier"
journal="$HOME/Library/Logs/Captures.log"
exigence() { codesign -d -r- "$app" 2>/dev/null; }
numero() { plutil -extract CFBundleVersion raw "$app/Contents/Info.plist"; }
processus() { pgrep -f "^$app/Contents/MacOS/Captures"; }
# Copie l'app construite sous un autre numéro. Avec « casse », elle s'arrête dès le lancement.
preparer() {
  local copie="$essai/$1/Captures.app"
  mkdir "$essai/$1"
  ditto build/Captures.app "$copie"
  plutil -replace CFBundleVersion -string "$1" "$copie/Contents/Info.plist"
  if [ "${2:-}" = casse ]; then cp /usr/bin/false "$copie/Contents/MacOS/Captures"; fi
  codesign --force --options runtime --sign "$SIGNATURE" "$copie"
}
remplacer() {
  local pid
  pid=$(processus)
  kill -TERM "$pid"
  Ressources/remplacer.sh "$pid" "$app" "$essai/$1/Captures.app" "$dossier" "$1"
}
trap 'echo "Journal :"; tail -30 "$journal"; pkill -f "^$app/Contents/MacOS/Captures" || true' EXIT

preparer 1001; preparer 1002; preparer 1003 casse
ditto "$essai/1001/Captures.app" "$app"
avant=$(exigence)
grep -q 'certificate' <<< "$avant"
open "$app"; sleep 4

remplacer 1002
[ "$(numero)" = 1002 ]
# Même identité : macOS garde les autorisations, et la prochaine mise à jour sera acceptée.
[ "$(exigence)" = "$avant" ]
codesign --verify --strict -R="${avant#*=> }" "$app"
processus
[ ! -e "$dossier/refusee" ]
[ ! -e "$dossier/precedente" ]
echo "Mise à jour réussie, même signature"

if remplacer 1003; then echo "La version cassée aurait dû être refusée." >&2; exit 1; fi
sleep 3
[ "$(numero)" = 1002 ]
[ "$(cat "$dossier/refusee")" = 1003 ]
processus
echo "Retour arrière réussi"
