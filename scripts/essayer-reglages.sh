#!/bin/bash
# Ouvre les réglages par le clic droit sur la capsule, puis les ferme avec ⌘W.
# Sur la machine de GitHub seulement : il prend la main sur la souris et le clavier.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "À lancer sur GitHub seulement." >&2; exit 1; fi
sortie=build/rendu; mkdir -p "$sortie"
swiftc Tests/Rendu/souris.swift -o build/souris
build/Captures.app/Contents/MacOS/Captures -dossier "$PWD/build/images" -coin basDroite -autorisationExpliquee YES & app=$!
trap 'screencapture -x "$sortie/reglages-fin.png" || true; kill $app 2>/dev/null || true' EXIT
sleep 3
# La fenêtre mesure 460 points ; l'outil en retire 48, la marge d'ombre des panneaux.
ouverte() { build/souris taille "$app" | grep -q '^412x'; }

build/souris menu "$app" "$sortie/menu.png"; sleep 1.5
screencapture -x "$sortie/reglages.png"
ouverte || { echo "Réglages absents : $(build/souris taille "$app" | tr '\n' ' ')" >&2; exit 1; }
echo "Réglages : ouverts par le clic droit"
build/souris fermer; sleep 1
if ouverte; then echo "Les réglages sont restés ouverts" >&2; exit 1; fi
kill -0 $app
echo "Réglages : fermés avec ⌘W, l'app tourne toujours"
