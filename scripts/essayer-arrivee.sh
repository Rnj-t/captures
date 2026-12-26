#!/bin/bash
# Essaie la carte d'arrivée : focus, fermetures, délais, copie, épingle, corbeille et glisser.
# Sur la machine de GitHub seulement : il prend la main sur la souris et le clavier.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "À lancer sur GitHub seulement." >&2; exit 1; fi
dossier="$(mktemp -d)/Captures"
sortie=build/rendu; mkdir -p "$sortie"
swiftc Tests/Rendu/decor.swift -o build/decor
swiftc Tests/Rendu/souris.swift -o build/souris
compter() { find "$dossier" -name '*.png' 2>/dev/null | wc -l | tr -d ' '; }
derniere() { ls -t "$dossier"/*.png | head -1; }
echouer() { echo "$1" >&2; exit 1; }
ouverte() { build/souris taille "$app" | grep -qx 276x261; }
images() { [ "$(compter)" = "$1" ] || echouer "$2 : attendu $1 image(s), trouvé $(compter)"; }
visible() { ouverte || echouer "$1 : la carte devrait être visible ($(build/souris taille "$app" | tr '\n' ' '))"; }
fermee() { if build/souris taille "$app" | grep -q '^276x'; then echouer "$1 : la carte devrait être fermée"; fi; }
capturer() { # Zone de 320 × 240, loin de la carte : celle-ci mesure alors 276 × 261.
  build/souris raccourci; sleep 0.7
  build/souris zone 100 120 320 240
  for _ in $(seq 12); do ouverte && return; sleep 0.25; done
  # La machine perd parfois une partie du glisser simulé : la visée reste alors ouverte, et la zone est retracée une fois.
  if build/souris etat "$app" | grep -c "Tracez une zone" >/dev/null; then
    echo "::warning::Glisser simulé incomplet, zone retracée"; build/souris zone 100 120 320 240
  fi
  for _ in $(seq 20); do ouverte && return; sleep 0.25; done
  echouer "La carte n'est pas apparue ($(build/souris taille "$app" | tr '\n' ' '))"
}

build/decor "$PWD/build/images/1.png" >"$sortie/depots.txt" & decor=$!
sleep 2
build/Captures.app/Contents/MacOS/Captures -dossier "$dossier" -coin basDroite -autorisationExpliquee YES & app=$!
trap 'screencapture -x "$sortie/arrivee-fin.png" || true; tail -5 "$HOME/Library/Logs/Captures.log" 2>/dev/null || true; kill $app $decor 2>/dev/null || true' EXIT
sleep 3

avant=$(lsappinfo front)
capturer; screencapture -x "$sortie/arrivee.png"
[ "$(lsappinfo front)" = "$avant" ] || echouer "La carte a pris le focus"
echo "Focus : gardé par l'autre app"

build/souris carte "$app" croix; sleep 0.8
fermee "Croix"; images 1 "Croix"; echo "Croix : fermée, image gardée"

capturer; build/souris echap; sleep 0.8
fermee "Échap"; images 2 "Échap"; echo "Échap : fermée, image gardée"

capturer; sleep 3.5; visible "Avant 6 s"; sleep 4; fermee "Après 6 s"
echo "Sans pointeur : partie seule"

capturer; build/souris carte "$app" survoler; sleep 8; visible "Sous le pointeur"
build/souris eloigner; sleep 1.5; visible "1,5 s après le pointeur"; sleep 2.7; fermee "3 s après le pointeur"
echo "Pointeur : retenue, puis partie 3 s après"

capturer; printf vide | pbcopy
build/souris carte "$app" copier; sleep 0.8; screencapture -x "$sortie/arrivee-copiee.png"
osascript -e 'clipboard info' | grep -q PNGf || echouer "Copie : pas d'image dans le presse-papiers"
echo "Copier : image dans le presse-papiers"

marque=io.github.rnj-t.captures.epinglee; image=$(derniere)
build/souris carte "$app" epingler; sleep 0.5; xattr "$image" | grep -q "$marque" || echouer "Épingle absente"
build/souris carte "$app" epingler; sleep 0.5; ! xattr "$image" | grep -q "$marque" || echouer "Épingle toujours là"
echo "Épingler : posée, puis retirée"

build/souris carte "$app" glisser; sleep 1
grep -q "$(basename "$image")" "$sortie/depots.txt" || echouer "Glisser : rien n'a été déposé"
images 5 "Glisser"; visible "Après le glisser"; echo "Glisser : fichier reçu par l'autre app, image gardée"

build/souris carte "$app" supprimer; sleep 0.8; screencapture -x "$sortie/arrivee-supprimee.png"
fermee "Supprimer"; images 4 "Supprimer"
build/souris annuler "$app"; sleep 0.8
images 5 "Annuler"; [ -f "$image" ] || echouer "Annuler : l'image n'a pas retrouvé sa place"
echo "Supprimer, puis annuler : image remise en place"

capturer; build/souris carte "$app" ouvrir; sleep 2; screencapture -x "$sortie/arrivee-apercu.png"
fermee "Ouvrir l'aperçu"; build/souris apercu "$app" || echouer "Un clic sur la carte n'ouvre pas l'aperçu"
build/souris echap; sleep 0.8; ! build/souris apercu "$app" || echouer "Échap n'a pas fermé l'aperçu"
echo "Cliquer sur l'image : aperçu ouvert, puis fermé avec Échap"
