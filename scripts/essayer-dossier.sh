#!/bin/bash
# Essaie le choix du dossier au premier lancement, puis un disque débranché et rebranché.
# Sur la machine de GitHub seulement : il écrit dans Images et prend la main sur la souris et le clavier.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "À lancer sur GitHub seulement." >&2; exit 1; fi
sortie=build/rendu; mkdir -p "$sortie"; temporaire=$(mktemp -d)
swiftc Tests/Rendu/souris.swift -o build/souris
domaine=io.github.rnj-t.captures; volume=/Volumes/CapturesEssai
images="$HOME/Pictures/Captures"; attente="$HOME/Pictures/Captures en attente"
defaults delete $domaine dossier 2>/dev/null || true; defaults delete $domaine airdropProposee 2>/dev/null || true
echouer() { echo "$1" >&2; exit 1; }
# Le dossier peut ne pas encore exister.
compter() { { find "$1" -name '*.png' 2>/dev/null || true; } | wc -l | tr -d ' '; }
contient() { for _ in $(seq 20); do [ "$(compter "$1")" = "$2" ] && return; sleep 0.5; done; echouer "$3 : attendu $2 image(s) dans $1, trouvé $(compter "$1")"; }
question() { build/souris taille "$app" | grep -q '^420x'; }
lancer() { build/Captures.app/Contents/MacOS/Captures -coin basDroite "$@" & app=$!; sleep 3; }
quitter() { kill $app; wait $app 2>/dev/null || true; }
capturer() { build/souris raccourci; sleep 0.8; build/souris zone 100 120 320 240; }
app=
trap 'screencapture -x "$sortie/dossier-fin.png" || true; tail -5 "$HOME/Library/Logs/Captures.log" 2>/dev/null || true; [ -z "$app" ] || kill $app 2>/dev/null || true; hdiutil detach -force "$volume" >/dev/null 2>&1 || true; defaults delete $domaine dossier 2>/dev/null || true' EXIT
avant=$(compter "$images")

lancer -autorisationExpliquee NO
screencapture -x "$sortie/dossier.png"
question || echouer "La question du dossier est absente ($(build/souris taille "$app" | tr '\n' ' '))"
build/souris nommer "$app" "Modifier le dossier"; sleep 1.5; screencapture -x "$sortie/dossier-selecteur.png"
if question; then echouer "Le panneau cache le sélecteur"; fi
build/souris echap; sleep 1; question || echouer "Annuler n'a pas ramené la question"
build/souris nommer "$app" "Continuer"; sleep 1.5
if question; then echouer "La question est restée ouverte"; fi
[ -d "$images" ] || echouer "Le dossier n'a pas été créé"
[ "$(defaults read $domaine dossier)" = "$images/" ] || echouer "Dossier enregistré : $(defaults read $domaine dossier)"
screencapture -x "$sortie/airdrop-activer.png"
build/souris taille "$app" | grep -q '^380x' || echouer "La réception AirDrop n'est pas proposée"
build/souris nommer "$app" "Plus tard"; sleep 1
if build/souris taille "$app" | grep -q '^380x'; then echouer "« Plus tard » n'a pas fermé la proposition"; fi
if defaults read $domaine airdropDepuis >/dev/null 2>&1; then echouer "« Plus tard » a activé la réception"; fi
quitter
echo "Premier lancement : sélecteur annulé, Images/Captures gardé et créé"

lancer -autorisationExpliquee NO
if question; then echouer "La question revient au second lancement"; fi
if build/souris taille "$app" | grep -q '^380x'; then echouer "AirDrop est proposé une seconde fois"; fi
capturer; contient "$images" $((avant + 1)) "Après un redémarrage"
quitter
echo "Second lancement : pas de question, la capture arrive dans le dossier"

hdiutil create -quiet -size 20m -fs HFS+ -volname CapturesEssai "$temporaire/disque.dmg"
hdiutil attach -quiet "$temporaire/disque.dmg"
lancer -dossier "$volume/Captures" -autorisationExpliquee YES
capturer; contient "$volume/Captures" 1 "Disque branché"
hdiutil detach -force -quiet "$volume"; sleep 1; screencapture -x "$sortie/dossier-debranche.png"
capturer; contient "$attente" 1 "Disque débranché"
hdiutil attach -quiet "$temporaire/disque.dmg"; contient "$volume/Captures" 2 "Disque rebranché"
[ ! -e "$attente" ] || echouer "Le dossier d'attente est resté"
contient "$images" $((avant + 1)) "Images/Captures"
echo "Disque : la capture a attendu dans Images, puis l'a rejoint"
