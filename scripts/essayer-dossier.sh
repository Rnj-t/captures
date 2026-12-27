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
capturer() {
  build/souris raccourci; sleep 0.8; build/souris zone 100 120 320 240; sleep 1
  # La machine perd parfois une partie du glisser simulé : la visée reste alors ouverte, et la zone est retracée une fois.
  if build/souris etat "$app" | grep -c "Tracez une zone" >/dev/null; then
    echo "::warning::Glisser simulé incomplet, zone retracée"; build/souris zone 100 120 320 240
  fi
}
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
quitter

# Une copie coupée au milieu, d'abord par le départ du disque, puis par l'arrêt brutal de l'app.
hdiutil create -quiet -size 900m -type SPARSE -fs HFS+ -volname CapturesLent "$temporaire/lent"
lent=/Volumes/CapturesLent; total=120
arrivees() { { ls "$1" 2>/dev/null || true; } | { grep -c '^essai .*png$' || true; }; }
preparer() {
  mkdir -p "$attente"
  for i in $(seq -w $total); do head -c 5000000 /dev/urandom > "$attente/essai $i.png"; done
  (cd "$attente" && shasum essai*.png) > "$temporaire/sommes"
}
# Attend le début de la copie, puis la coupe.
couper() {
  for _ in $(seq 2000); do [ "$(arrivees "$lent/Captures")" -ge 3 ] && break; sleep 0.01; done
  "$@"; sleep 1
  echo "  Coupée : $(arrivees "$attente") image(s) encore en attente"
  [ "$(arrivees "$attente")" -gt 0 ] || echouer "La copie s'est terminée avant la coupure"
}
completes() {
  for _ in $(seq 120); do [ -e "$attente" ] || break; sleep 0.5; done
  [ ! -e "$attente" ] || echouer "$1 : $(arrivees "$attente") image(s) encore en attente"
  (cd "$lent/Captures" && shasum -c --quiet "$temporaire/sommes") || echouer "$1 : image perdue ou abîmée"
  [ "$(ls -A "$lent/Captures" | grep -vc '^\._\|^\.DS_Store$')" = "$total" ] || { ls -A "$lent/Captures"; echouer "$1 : doublon ou copie oubliée"; }
}
trap 'screencapture -x "$sortie/dossier-fin.png" || true; tail -5 "$HOME/Library/Logs/Captures.log" 2>/dev/null || true; [ -z "$app" ] || kill $app 2>/dev/null || true; hdiutil detach -force "$volume" >/dev/null 2>&1 || true; hdiutil detach -force "$lent" >/dev/null 2>&1 || true; rm -f "$attente"/essai*.png; rmdir "$attente" 2>/dev/null || true; defaults delete $domaine dossier 2>/dev/null || true' EXIT

lancer -dossier "$lent/Captures" -autorisationExpliquee YES
preparer; hdiutil attach -quiet "$temporaire/lent.sparseimage"
couper hdiutil detach -force -quiet "$lent"
hdiutil attach -quiet "$temporaire/lent.sparseimage"; completes "Disque débranché pendant la copie"
echo "Disque débranché pendant la copie : $total images intactes, sans doublon"
quitter; rm -rf "$lent/Captures"

preparer
build/Captures.app/Contents/MacOS/Captures -coin basDroite -dossier "$lent/Captures" -autorisationExpliquee YES & app=$!
couper kill -9 $app; wait $app 2>/dev/null || true
lancer -dossier "$lent/Captures" -autorisationExpliquee YES; completes "App arrêtée pendant la copie"
echo "App arrêtée pendant la copie : $total images intactes, sans doublon"
quitter; app=
