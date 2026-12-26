#!/bin/bash
# Essaie la visée et compare les images enregistrées à celles de macOS, prises avant le lancement de l'app.
# Sur la machine de GitHub seulement : il prend la main sur la souris et le clavier.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "À lancer sur GitHub seulement." >&2; exit 1; fi
dossier="$(mktemp -d)/Captures"
sortie=build/rendu; mkdir -p "$sortie"
for outil in decor souris comparer; do
  [ -x "build/$outil" ] || swiftc "Tests/Rendu/$outil.swift" -o "build/$outil"
done
compter() { find "$dossier" -name '*.png' 2>/dev/null | wc -l | tr -d ' '; }
derniere() { ls -t "$dossier"/*.png | head -1; }
attendre() { for _ in $(seq 20); do [ "$(compter)" = "$1" ] && return; sleep 0.5; done; echo "Attendu : $1 image(s), trouvé : $(compter)" >&2; return 1; }

build/decor "$PWD/build/images/1.png" & decor=$!
sleep 2
screencapture -x "$sortie/reference-ecran.png"
screencapture -x -R400,340,320,240 "$sortie/reference-zone.png"
build/Captures.app/Contents/MacOS/Captures -dossier "$dossier" -coin basDroite -autorisationExpliquee YES & app=$!
trap 'screencapture -x "$sortie/capture-fin.png" || true; tail -5 "$HOME/Library/Logs/Captures.log" 2>/dev/null || true; kill $app $decor 2>/dev/null || true' EXIT
sleep 3

build/souris bouton vide; sleep 1
build/souris zone 400 340 320 240 photo & geste=$!
sleep 1.4; screencapture -x "$sortie/visee.png"; wait $geste
attendre 1
build/comparer "$(derniere)" "$sortie/reference-zone.png"
echo "Zone : exacte"

build/souris raccourci; sleep 1; build/souris echap; sleep 1
[ "$(compter)" = 1 ]
echo "Échap : rien d'enregistré"

build/souris raccourci; sleep 1; build/souris ecran
attendre 2
cp "$(derniere)" "$sortie/capture-ecran.png"
build/comparer "$(derniere)" "$sortie/reference-ecran.png"
echo "Écran entier par le raccourci : exact, sans la capsule"
echo "App active : $(lsappinfo info -only name "$(lsappinfo front)")"

# Quitter pendant un enregistrement, ralenti pour l'essai : l'app attend que l'image soit écrite, puis se ferme.
kill $app; wait $app 2>/dev/null || true
avant=$(compter)
build/Captures.app/Contents/MacOS/Captures -dossier "$dossier" -coin basDroite -autorisationExpliquee YES -essaiEnregistrementLent 5 & app=$!
sleep 3
build/souris raccourci; sleep 1; build/souris ecran; sleep 1.5
build/souris quitter $app; sleep 1
[ "$(compter)" = "$avant" ] || { echo "Quitter : image écrite trop tôt, l'essai ne prouve rien" >&2; exit 1; }
kill -0 $app 2>/dev/null || { echo "Quitter : l'app s'est fermée sans attendre l'image" >&2; exit 1; }
for _ in $(seq 40); do kill -0 $app 2>/dev/null || break; sleep 0.5; done
if kill -0 $app 2>/dev/null; then echo "Quitter : l'app ne se ferme pas" >&2; exit 1; fi
wait $app
[ "$(compter)" = $((avant + 1)) ] || { echo "Quitter : capture perdue" >&2; exit 1; }
if pgrep -f "Captures.app/Contents/MacOS/Captures"; then echo "Quitter : un processus de l'app tourne encore" >&2; exit 1; fi
echo "Quitter pendant un enregistrement : image gardée, plus aucun processus"
