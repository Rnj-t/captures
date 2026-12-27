#!/bin/bash
# Essaie la capture sur un second écran Retina, virtuel : une zone et l'écran entier, comparés au pixel près.
# Sur la machine de GitHub seulement : il prend la main sur la souris et ajoute un écran.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "À lancer sur GitHub seulement." >&2; exit 1; fi
sortie=build/rendu; mkdir -p "$sortie"
clang -fobjc-arc -framework AppKit Tests/Rendu/ecran.m -o build/ecran
swiftc Tests/Rendu/souris.swift -o build/souris
swiftc Tests/Rendu/comparer.swift -o build/comparer
echouer() { echo "$1" >&2; exit 1; }
dossier="$(mktemp -d)/Captures"; app=
build/ecran 1280 800 > build/ecran.txt & ecran=$!
trap 'screencapture -x "$sortie/retina-fin-1.png" "$sortie/retina-fin-2.png" || true; tail -5 "$HOME/Library/Logs/Captures.log" 2>/dev/null || true; [ -z "$app" ] || kill $app 2>/dev/null || true; kill $ecran 2>/dev/null || true' EXIT
for _ in $(seq 30); do [ -s build/ecran.txt ] && break; kill -0 $ecran 2>/dev/null || echouer "Pas d'écran virtuel"; sleep 0.5; done
read -r x y largeur hauteur echelle < build/ecran.txt || echouer "Pas d'écran virtuel"
echo "Second écran : ${largeur}x$hauteur points, échelle $echelle, placé en $x, $y"
[ "$echelle" = 2 ] || echouer "L'écran virtuel n'est pas Retina"
sleep 2
# macOS range les photos dans l'ordre des écrans : la seconde montre l'écran ajouté.
screencapture -x "$sortie/retina-1.png" "$sortie/retina-reference.png"
[ "$(sips -g pixelWidth "$sortie/retina-reference.png" | awk '/pixelWidth/ { print $2 }')" = $((largeur * 2)) ] \
  || echouer "La photo de référence n'est pas celle du second écran"

build/Captures.app/Contents/MacOS/Captures -dossier "$dossier" -coin basDroite -autorisationExpliquee YES & app=$!
sleep 4
compter() { find "$dossier" -name '*.png' 2>/dev/null | wc -l | tr -d ' '; }
capturer() { # <images attendues> <geste…>
  local vise=$1; shift
  for _ in 1 2; do
    build/souris raccourci; sleep 1; build/souris "$@"
    for _ in $(seq 20); do [ "$(compter)" = "$vise" ] && return; sleep 0.25; done
    build/souris echap; sleep 0.5; echo "::warning::Geste simulé perdu, refait"
  done
  echouer "Aucune image après : $*"
}
derniere() { ls -t "$dossier"/*.png | head -1; }
densite() { sips -g dpiWidth "$(derniere)" | awk '/dpiWidth/ { print int($2 + 0.5) }'; }

capturer 1 zone $((x + 200)) $((y + 300)) 321 203
cp "$(derniere)" "$sortie/retina-zone.png"
build/comparer "$(derniere)" "$sortie/retina-reference.png" 400 600 642 406
[ "$(densite)" = 144 ] || echouer "Densité de l'image : $(densite) au lieu de 144"
echo "Zone sur le second écran Retina : exacte"
# Le même contrôle, décalé d'un pixel, doit échouer : sinon, il ne prouve rien.
if build/comparer "$(derniere)" "$sortie/retina-reference.png" 401 600 642 406 >/dev/null; then echouer "La comparaison ne voit pas un décalage d'un pixel"; fi

sleep 1.2; capturer 2 cliquer $((x + 640)) $((y + 400))
cp "$(derniere)" "$sortie/retina-ecran.png"
build/comparer "$(derniere)" "$sortie/retina-reference.png"
echo "Second écran entier : exact"
