#!/bin/bash
# Ouvre l'image disque comme le ferait l'utilisateur, contrôle sa fenêtre, puis installe l'app par-dessus une ancienne.
# Sur la machine de GitHub seulement : il écrit dans /Applications et change l'apparence du Mac.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "À lancer sur GitHub seulement." >&2; exit 1; fi
sortie=build/rendu; mkdir -p "$sortie"; images=$(mktemp -d)/Captures; mkdir -p "$images"
domaine=io.github.rnj-t.captures; installee=/Applications/Captures.app; volume="/Volumes/Installer Captures"
echouer() { echo "$1" >&2; exit 1; }
sombre() { osascript -e "tell application \"System Events\" to tell appearance preferences to set dark mode to $1"; sleep 2; }
app=
trap '[ -z "$app" ] || kill $app 2>/dev/null || true; sombre false || true; hdiutil detach -force "$volume" >/dev/null 2>&1 || true; rm -rf "$installee"; defaults delete $domaine 2>/dev/null || true' EXIT
swiftc Tests/Rendu/contraste.swift -o build/contraste & compilation=$!
scripts/image-disque.sh
wait $compilation
hdiutil verify -quiet build/Captures.dmg

open build/Captures.dmg
for _ in $(seq 20); do [ -d "$volume" ] && break; sleep 0.5; done; sleep 3
osascript -e 'tell application "Finder" to activate' -e 'tell application "Finder" to open disk "Installer Captures"'; sleep 2
lue=$(osascript <<'FINDER'
tell application "Finder"
  set f to front window
  set o to icon view options of f
  set b to bounds of f
  set r to (name of f) & "|" & (current view of f as text) & "|" & (icon size of o) & "|" & ((item 3 of b) - (item 1 of b)) & "x" & ((item 4 of b) - (item 2 of b))
  repeat with i in (get items of disk "Installer Captures")
    set p to position of i
    set r to r & linefeed & (name of i) & " " & (item 1 of p) & "," & (item 2 of p)
  end repeat
  return r
end tell
FINDER
)
echo "$lue"
grep -q "^Installer Captures|icon view|96|640x528$" <<< "$lue" || echouer "La fenêtre n'a pas la mise en page prévue"
grep -q "^Captures.* 170,110$" <<< "$lue" && grep -q "^Applications 470,110$" <<< "$lue" && grep -q "installer Captures.* 108,392$" <<< "$lue" || echouer "Une icône n'est pas à sa place"
[ "$(tail -n +2 <<< "$lue" | wc -l | tr -d ' ')" = 3 ] || echouer "La fenêtre montre autre chose que les trois icônes"
for mode in false true; do
  sombre $mode; screencapture -x "$sortie/installation-sombre-$mode.png"
  # Le titre vient du fond, « Applications » du Finder, qui choisit lui-même la couleur des noms.
  for texte in "Glissez Captures dans Applications" "Applications"; do
    build/contraste "$sortie/installation-sombre-$mode.png" "$texte" || echouer "« $texte » est illisible (sombre : $mode)"
  done
done
sombre false

# Une installation par-dessus une ancienne garde les captures et les réglages.
cp build/images/"$(ls build/images | grep png | head -1)" "$images/Capture 2026-12-21 à 10.00.00.png"
defaults write $domaine dossier "$images/"; defaults write $domaine teinte violet; defaults write $domaine autorisationExpliquee -bool YES
rm -rf "$installee"; ditto build/Captures.app "$installee"; touch "$installee/ancienne"
# À la souris, comme l'utilisateur. Commandé par un script, le Finder refuse parfois la même copie (erreur -8058).
osascript -e 'tell application "Finder" to activate' -e 'tell application "Finder" to open disk "Installer Captures"'; sleep 2
IFS=', ' read -r x y _ <<< "$(osascript -e 'tell application "Finder" to get bounds of front window')"
build/souris tirer $((x + 170)) $((y + 138)) $((x + 470)) $((y + 138)); sleep 4
build/souris texte "$sortie/installation-remplacer.png" Replace >/dev/null || build/souris texte "$sortie/installation-remplacer.png" Remplacer || echouer "Le Finder ne propose pas de remplacer l'ancienne app"
for _ in $(seq 20); do [ -e "$installee/ancienne" ] || break; sleep 0.5; done; sleep 2
screencapture -x "$sortie/installation-copiee.png"
[ ! -e "$installee/ancienne" ] || echouer "L'ancienne app n'a pas été remplacée"
codesign --verify --strict "$installee"
exigence() { codesign -d -r- "$1" 2>/dev/null; }
[ -n "$(exigence "$installee")" ] && [ "$(exigence "$installee")" = "$(exigence build/Captures.app)" ] || echouer "La signature a changé : macOS redemanderait l'accès à l'écran"
"$installee/Contents/MacOS/Captures" & app=$!; sleep 4
kill -0 $app || echouer "L'app installée ne démarre pas"
[ "$(defaults read $domaine teinte)" = violet ] && [ "$(ls "$images" | wc -l | tr -d ' ')" = 1 ] || echouer "L'installation a changé des réglages ou des captures"
kill $app; wait $app 2>/dev/null || true; app=
hdiutil detach -quiet "$volume" || echouer "L'image disque ne s'éjecte pas"
echo "Installée depuis l'image disque, réglages et captures gardés"
