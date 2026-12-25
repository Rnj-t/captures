#!/bin/bash
# Photographie la capsule au-dessus d'une autre app, et relève le focus et la mémoire.
# Usage : scripts/rendu.sh <nom> [rayures|image] [rien|clic|glisser] [options de l'app…]
set -euo pipefail
cd "$(dirname "$0")/.."
nom="$1"; fond="${2:-rayures}"; geste="${3:-rien}"; shift $(($# < 3 ? $# : 3))
sortie=build/rendu; mkdir -p "$sortie"

if [ ! -d build/images ]; then
  mkdir -p build/images
  rang=0
  for image in /System/Library/CoreServices/DefaultDesktop.heic /System/Library/Desktop\ Pictures/*.heic; do
    [ -f "$image" ] || continue
    rang=$((rang + 1)); sips -s format png -Z 1600 "$image" --out "build/images/$rang.png" >/dev/null || true
    [ "$rang" -lt 4 ] || break
  done
fi
for outil in decor souris; do
  [ -x "build/$outil" ] || swiftc "Tests/Rendu/$outil.swift" -o "build/$outil"
done

decor_image=(); [ "$fond" = image ] && decor_image=("$PWD/build/images/1.png")
build/decor ${decor_image[@]+"${decor_image[@]}"} & decor=$!
sleep 2
build/Captures.app/Contents/MacOS/Captures -dossier "$PWD/build/images" -coin basDroite -autorisationExpliquee YES "$@" & app=$!
trap 'kill $app $decor 2>/dev/null || true' EXIT
sleep 3
[ "$geste" = rien ] || { build/souris "$geste"; sleep 2; }
screencapture -x "$sortie/$nom.png"
{
  echo "== $nom"
  echo "App active : $(lsappinfo info -only name "$(lsappinfo front)")"
  footprint "$app" 2>/dev/null | grep -m1 -i footprint || true
  ps -o rss=,%cpu=,time= -p "$app"
} | tee -a "$sortie/mesures.txt"
