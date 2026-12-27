#!/bin/bash
# Essaie le plateau : focus, copie, sélection, épingle, corbeille, Échap, puis 400 captures.
# Sur la machine de GitHub seulement : il prend la main sur la souris et le clavier.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "À lancer sur GitHub seulement." >&2; exit 1; fi
sortie=build/rendu; mkdir -p "$sortie"
swiftc Tests/Rendu/souris.swift -o build/souris
[ -x build/decor ] || swiftc Tests/Rendu/decor.swift -o build/decor
echouer() { echo "$1" >&2; exit 1; }
compter() { find "$dossier" -name '*.png' | wc -l | tr -d ' '; }
images() { [ "$(compter)" = "$1" ] || echouer "$2 : attendu $1 image(s), trouvé $(compter)"; }
ouvert() { build/souris taille "$app" | grep -q '^384x'; }
marque=io.github.rnj-t.captures.epinglee
lancer() { build/Captures.app/Contents/MacOS/Captures -dossier "$dossier" -coin basDroite -autorisationExpliquee YES & app=$!; sleep 3; }

dossier="$(mktemp -d)/Captures"; mkdir "$dossier"
for rang in 1 2 3; do # Des images 4:3, la 3 étant la plus récente.
  sips -s format png -z 600 800 build/images/1.png --out "$dossier/$rang.png" >/dev/null; sleep 1.1
done
build/decor "$PWD/build/images/1.png" & decor=$!
sleep 2; lancer
trap 'screencapture -x "$sortie/plateau-fin.png" || true; tail -5 "$HOME/Library/Logs/Captures.log" 2>/dev/null || true; kill $app $decor 2>/dev/null || true' EXIT

avant=$(lsappinfo front)
build/souris clic; sleep 1.5; ouvert || echouer "Le plateau ne s'est pas ouvert ($(build/souris taille "$app" | tr '\n' ' '))"
build/souris plateau "$app" survoler; sleep 0.5; screencapture -x "$sortie/plateau-ouvert.png"
[ "$(lsappinfo front)" = "$avant" ] || echouer "Le plateau a pris le focus"
echo "Ouvert, focus gardé par l'autre app"
build/souris plateau "$app" survol-stable || echouer "Les boutons de la vignette clignotent ou restent affichés"

printf vide | pbcopy
build/souris plateau "$app" copier; sleep 0.8
osascript -e 'clipboard info' | grep -q PNGf || echouer "Copie : pas d'image dans le presse-papiers"
echo "Copier : image dans le presse-papiers"

build/souris plateau "$app" cocher; sleep 0.6; screencapture -x "$sortie/plateau-selection.png"
build/souris plateau "$app" epingler; sleep 0.6
xattr "$dossier/3.png" | grep -q "$marque" || echouer "Épingle absente"
echo "Épingler : marque posée"

build/souris plateau "$app" cocher; sleep 0.4; build/souris echap; sleep 0.6
build/souris plateau "$app" supprimer; sleep 0.6; images 3 "Échap annule la sélection"
echo "Échap : sélection annulée"
# Le clic précédent est tombé sous la barre disparue : le plateau doit être resté ouvert.
ouvert || echouer "Plateau fermé trop tôt"

build/souris plateau "$app" cocher; sleep 0.4; build/souris plateau "$app" voisine; sleep 0.4
build/souris plateau "$app" supprimer; sleep 0.8; screencapture -x "$sortie/plateau-supprimees.png"
images 1 "Supprimer deux captures"
build/souris annuler "$app"; sleep 1; images 3 "Annuler"
xattr "$dossier/3.png" | grep -q "$marque" || echouer "Annuler : l'épingle est perdue"
echo "Supprimer deux captures, puis annuler : remises en place, épingle comprise"

# Plusieurs captures vers une fenêtre du Finder, à gauche de l'écran.
recu="$(mktemp -d)/recu"; mkdir "$recu"; recues() { ls "$recu" | wc -l | tr -d ' '; }
osascript - "$recu" <<'FINDER'
on run arguments
  tell application "Finder"
    activate
    open (POSIX file (item 1 of arguments) as alias)
    set bounds of front window to {40, 120, 540, 520}
    set current view of front window to icon view
  end tell
end run
FINDER
sleep 1.5; ouvert || echouer "Le plateau s'est fermé à l'ouverture du Finder"
build/souris plateau "$app" cocher; sleep 0.4; build/souris plateau "$app" voisine; sleep 0.4
build/souris plateau "$app" glisser-echap 380 330; sleep 1.5
[ "$(recues)" = 0 ] || echouer "Échap n'annule pas le glisser"
echo "Échap pendant le glisser : rien n'est déposé"
build/souris plateau "$app" glisser 380 330; sleep 2; screencapture -x "$sortie/plateau-deposees.png"
[ "$(recues)" = 2 ] || echouer "Glisser deux captures : $(recues) reçue(s)"
images 3 "Glisser copie sans déplacer"
build/souris plateau "$app" supprimer; sleep 0.6; images 3 "Déposer termine la sélection"
echo "Glisser deux captures : reçues par le Finder, originaux en place"
# Une capture non cochée part seule.
rm -f "$recu"/*; sleep 1; build/souris plateau "$app" glisser 380 330; sleep 2
[ "$(recues)" = 1 ] || echouer "Glisser une capture : $(recues) reçue(s)"
rm -f "$recu"/*; sleep 1
build/souris plateau "$app" cocher; sleep 0.4; build/souris plateau "$app" voisine; sleep 0.4
build/souris plateau "$app" copier-selection; sleep 1
osascript -e 'tell application "Finder" to activate'; sleep 0.8; build/souris coller; sleep 2
[ "$(recues)" = 2 ] || echouer "Coller deux captures : $(recues) reçue(s)"
echo "Copier deux captures : collées dans le Finder"
osascript -e 'tell application "Finder" to close front window'; sleep 0.5

build/souris plateau "$app" cocher; sleep 0.4; build/souris plateau "$app" supprimer; sleep 0.3
kill $app; wait $app 2>/dev/null || true
images 2 "Supprimer, puis quitter"; echo "Supprimer, puis quitter : capture bien partie"

dossier="$(mktemp -d)/Captures"; mkdir "$dossier"
for rang in $(seq 400); do cp "build/images/$((rang % $(ls build/images/*.png | wc -l) + 1)).png" "$dossier/$rang.png"; done
lancer; build/souris clic; sleep 2; ouvert || echouer "400 captures : plateau absent"
build/souris plateau "$app" defiler 300; sleep 1; screencapture -x "$sortie/plateau-400.png"
memoire=$(footprint "$app" 2>/dev/null | sed -nE 's/.*[Ff]ootprint: ([0-9]+) MB.*/\1/p' | head -1)
echo "400 captures, après défilement : ${memoire:-?} Mo, $(ps -o time= -p "$app" | tr -d ' ') de calcul"
[ "${memoire:-0}" -lt 400 ] || echouer "Mémoire trop élevée"
build/souris clic; sleep 1.5; ! ouvert || echouer "Le plateau ne s'est pas fermé"
echo "Plateau fermé par la capsule"
