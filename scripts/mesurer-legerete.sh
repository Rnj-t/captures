#!/bin/bash
# Mesure la légèreté : mémoire, processeur au repos, et délai entre la fin du tracé et la carte.
# Sur un Mac : ouvrir Captures, puis lancer ce script. Il observe l'app installée et ne touche ni à la souris ni aux images.
# Sur la machine de GitHub : il lance l'app construite et fait 100 captures.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
swiftc -O Tests/Rendu/mesure.swift -o build/mesure
echouer() { echo "$1" >&2; exit 1; }
memoire() { echo "Mémoire, $1 : $(build/mesure memoire "$app") Mo"; }
repos() { echo "Processeur, $1 : $(build/mesure repos "$app" "$2")"; }

if [ "${GITHUB_ACTIONS:-}" != true ]; then
  # Le lecteur de texte porte le même nom : il se reconnaît à son option.
  app=$(pgrep -fl 'Captures.app/Contents/MacOS/Captures' | { grep -v -e --lecteur || true; } | awk 'NR == 1 { print $1 }')
  [ -n "$app" ] || echouer "Ouvrez d'abord Captures."
  echo "$(sysctl -n machdep.cpu.brand_string), macOS $(sw_vers -productVersion)"
  echo "Éloignez le pointeur de la capsule et ne touchez à rien pendant 40 secondes."
  sleep 10; memoire "au repos"; repos "au repos" 30
  echo "Faites maintenant 5 captures d'une zone, en attendant la carte à chaque fois (2 minutes au plus)."
  echo "Délai jusqu'à la carte, $(build/mesure delais "$app" 5 120)"
  sleep 10; memoire "10 secondes après ces captures"
  exit 0
fi

sortie=build/rendu; mkdir -p "$sortie"
swiftc Tests/Rendu/souris.swift -o build/souris
dossier="$(mktemp -d)/Captures"
# Avant la première capture, le dossier n'existe pas.
compter() { { find "$dossier" -name '*.png' 2>/dev/null || true; } | wc -l | tr -d ' '; }
build/souris eloigner
build/Captures.app/Contents/MacOS/Captures -dossier "$dossier" -coin basDroite -autorisationExpliquee YES & app=$!
trap 'screencapture -x "$sortie/legerete-fin.png" || true; tail -5 "$HOME/Library/Logs/Captures.log" 2>/dev/null || true; kill $app 2>/dev/null || true' EXIT

# Le lancement, la recherche de mise à jour et la mise au repos sont finis.
sleep 20
memoire "au repos"; repos "au repos" 30

# Un geste simulé se perd parfois : on compte les images, pas les gestes.
capturer() { # <images attendues> <geste…>
  local vise=$1 essais=0; shift
  local voulues=$((vise - $(compter))); rm -f build/delais.fin
  build/mesure delais "$app" "$voulues" 280 build/delais.fin > build/delais.txt & chrono=$!
  sleep 0.5
  while [ "$(compter)" -lt "$vise" ]; do
    essais=$((essais + 1)); [ $essais -le $((vise * 2)) ] || echouer "Trop de gestes perdus : $(compter) image(s) sur $vise"
    local avant; avant=$(compter)
    build/souris raccourci; sleep 0.6; build/souris "$@"
    for _ in $(seq 20); do [ "$(compter)" -gt "$avant" ] && break; sleep 0.1; done
    if [ "$(compter)" = "$avant" ]; then build/souris echap; fi
    sleep 0.6 # Le temps que la carte arrive et que le chronomètre la voie.
  done
  # Une carte non vue laisserait le chronomètre attendre. Le nombre affiché dit combien de cartes ont été vues.
  sleep 1; touch build/delais.fin
  wait $chrono || echouer "Aucun délai mesuré"
  echo "$(cat build/delais.txt), sur $voulues captures"
}
echo "Délai jusqu'à la carte, zone de 320 × 240 :"; capturer 20 zone 100 120 320 240
echo "Délai jusqu'à la carte, écran entier :"; capturer 100 ecran
build/souris eloigner
memoire "juste après 100 captures"
sleep 15; memoire "15 secondes après 100 captures"; repos "après 100 captures" 30
screencapture -x "$sortie/legerete-repos.png"

# Le pointeur posé sur la capsule fait tourner la boucle qui suit le bouton +.
build/souris approcher; sleep 3; repos "pointeur posé sur la capsule" 10
build/souris eloigner; sleep 3
build/souris clic; sleep 12; memoire "plateau ouvert sur 100 captures"
screencapture -x "$sortie/legerete-plateau.png"
build/souris clic; sleep 8; memoire "plateau fermé"
