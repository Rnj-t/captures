#!/bin/bash
# Photographie la capsule au-dessus d'une autre app active, et relève le focus et la mémoire.
# Usage : scripts/rendu.sh <nom> [coin]
set -euo pipefail
cd "$(dirname "$0")/.."
nom="$1"; coin="${2:-basDroite}"
sortie=build/rendu; mkdir -p "$sortie"

if [ ! -d "$sortie/images" ]; then
  mkdir -p "$sortie/images"
  fonds=(/System/Library/CoreServices/DefaultDesktop.heic /System/Library/Desktop\ Pictures/*.heic)
  rang=0
  for fond in "${fonds[@]}"; do
    [ -f "$fond" ] || continue
    rang=$((rang + 1)); sips -s format png -Z 800 "$fond" --out "$sortie/images/$rang.png" >/dev/null || true
    [ "$rang" -lt 4 ] || break
  done
fi
[ -x build/decor ] || swiftc Tests/Rendu/decor.swift -o build/decor

build/decor & decor=$!
sleep 3
build/Captures.app/Contents/MacOS/Captures -dossier "$PWD/$sortie/images" -coin "$coin" & app=$!
trap 'kill $app $decor 2>/dev/null || true' EXIT
sleep 4
screencapture -x "$sortie/$nom.png"
{
  echo "== $nom"
  echo "App active : $(lsappinfo info -only name "$(lsappinfo front)")"
  footprint "$app" 2>/dev/null | grep -m1 -i footprint || true
  ps -o rss=,%cpu=,time= -p "$app"
} | tee -a "$sortie/mesures.txt"
