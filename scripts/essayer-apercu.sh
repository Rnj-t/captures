#!/bin/bash
# Essaie l'aperçu : ouverture depuis une vignette, texte, flèches, épingle, voile, Échap et mémoire.
# Sur la machine de GitHub seulement : il prend la main sur la souris et le clavier.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "À lancer sur GitHub seulement." >&2; exit 1; fi
sortie=build/rendu; mkdir -p "$sortie"
swiftc Tests/Rendu/souris.swift -o build/souris
swiftc Tests/Rendu/texte.swift -o build/texte
[ -x build/decor ] || swiftc Tests/Rendu/decor.swift -o build/decor
echouer() { echo "$1" >&2; exit 1; }
ouvert() { build/souris apercu "$app"; }
memoire() { footprint "$app" 2>/dev/null | sed -nE 's/.*[Ff]ootprint: ([0-9]+) MB.*/\1/p' | head -1; }
marque=io.github.rnj-t.captures.epinglee
app=; decor=

dossier="$(mktemp -d)/Captures"; mkdir "$dossier"
# Une image sans texte, puis la plus récente, avec du texte.
sips -s format png -z 600 800 build/images/1.png --out "$dossier/sans.png" >/dev/null; sleep 1.1
build/texte "$dossier/avec.png" "Bonjour Captures"
build/decor "$PWD/build/images/1.png" & decor=$!
sleep 2
trap 'screencapture -x "$sortie/apercu-fin.png" || true; tail -5 "$HOME/Library/Logs/Captures.log" 2>/dev/null || true; kill $app $decor 2>/dev/null || true' EXIT
build/Captures.app/Contents/MacOS/Captures -dossier "$dossier" -coin basDroite -autorisationExpliquee YES & app=$!; sleep 3

avant=$(lsappinfo front)
build/souris clic; sleep 1.5
! ouvert || echouer "Aperçu ouvert trop tôt"
debut=$(memoire)
build/souris plateau "$app" double; sleep 1.5
ouvert || echouer "L'aperçu ne s'est pas ouvert, ou le double-clic l'a refermé"
[ "$(lsappinfo front)" = "$avant" ] || echouer "L'aperçu a activé l'app"
echo "Ouvert par un double-clic, l'autre app reste active"

for essai in $(seq 30); do build/souris nommer "$app" "Copier le texte" >/dev/null && break; [ "$essai" -lt 30 ] || echouer "« Copier le texte » absent"; sleep 1; done
sleep 0.8; screencapture -x "$sortie/apercu-texte.png"
pbpaste | grep -q "Bonjour Captures" || echouer "Texte copié : $(pbpaste | head -3)"
echo "Copier le texte : le bon texte est dans le presse-papiers"
pendant=$(memoire)

build/souris nommer "$app" "Copier la capture"; sleep 0.8
osascript -e 'clipboard info' | grep -q PNGf || echouer "Copie : pas d'image dans le presse-papiers"
echo "Copier : image dans le presse-papiers"

build/souris droite; sleep 1; build/souris nommer "$app" "Épingler"; sleep 0.6
xattr "$dossier/sans.png" | grep -q "$marque" || echouer "Flèche droite, puis épingler : marque absente"
sleep 5; screencapture -x "$sortie/apercu-sans-texte.png"
! build/souris nommer "$app" "Copier le texte" >/dev/null || echouer "« Copier le texte » proposé sans texte"
echo "Flèche droite : capture suivante épinglée, sans « Copier le texte »"
build/souris gauche; sleep 1; build/souris nommer "$app" "Épingler"; sleep 0.6
xattr "$dossier/avec.png" | grep -q "$marque" || echouer "Flèche gauche : retour à la première absent"
echo "Flèche gauche : retour à la première"

build/souris echap; sleep 0.8; ! ouvert || echouer "Échap n'a pas fermé l'aperçu"
build/souris taille "$app" | grep -q '^384x' || echouer "Échap a aussi fermé le plateau"
echo "Échap : aperçu fermé, plateau gardé"
sleep 2; build/souris plateau "$app" ouvrir; sleep 1.2; ouvert || echouer "Seconde ouverture"
build/souris voile; sleep 0.8; ! ouvert || echouer "Le voile n'a pas fermé l'aperçu"
echo "Clic sur le voile : aperçu fermé"
sleep 2; echo "Mémoire : ${debut:-?} Mo avant, ${pendant:-?} Mo pendant, $(memoire) Mo après"
