#!/bin/bash
# Vérifie que l'app porte son icône, telle que macOS l'affiche, puis en contrôle la version sombre.
set -euo pipefail
cd "$(dirname "$0")/.."
app=build/Captures.app; sortie=build/rendu; mkdir -p "$sortie"
test -f "$app/Contents/Resources/Assets.car"
ls -l "$app/Contents/Resources"
swiftc Tests/Rendu/icone.swift -o build/icone
echo "== Vue par macOS"
build/icone "$PWD/$app" "$sortie/icone-app.png" clair

outil="$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool"
rendre() { # Rendition, sortie. La syntaxe a changé selon les versions d'Icon Composer.
  "$outil" Ressources/Icone.icon --export-image --output-file "$2" --platform macOS --rendition "$1" --width 512 --height 512 --scale 1 \
    || "$outil" Ressources/Icone.icon --export-preview macOS "${1/Default/Light}" 512 512 1 "$2"
}
echo "== Claire";  rendre Default "$sortie/icone-claire.png"; build/icone "$sortie/icone-claire.png" build/relu.png clair
echo "== Sombre";  rendre Dark "$sortie/icone-sombre.png"; build/icone "$sortie/icone-sombre.png" build/relu.png sombre
