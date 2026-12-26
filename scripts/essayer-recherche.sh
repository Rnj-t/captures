#!/bin/bash
# Essaie la recherche : clavier pris au clic seulement, accents, résultat vide, Échap, index et oubli.
# Sur la machine de GitHub seulement : il prend la main sur la souris et le clavier.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "À lancer sur GitHub seulement." >&2; exit 1; fi
sortie=build/rendu; mkdir -p "$sortie"
swiftc Tests/Rendu/souris.swift -o build/souris
[ -x build/texte ] || swiftc Tests/Rendu/texte.swift -o build/texte
[ -x build/decor ] || swiftc Tests/Rendu/decor.swift -o build/decor
echouer() { echo "$1" >&2; exit 1; }
plateau() { build/souris taille "$app" | grep -q '^384x'; }
index="$HOME/Library/Application Support/Captures/textes.json"
app=; decor=

rm -f "$index"
dossier="$(mktemp -d)/Captures"; mkdir "$dossier"
# La capture cherchée est la plus ancienne : sans recherche, elle n'est pas la première du plateau.
build/texte "$dossier/ancienne.png" "Été à Paris"; sleep 1.1
build/texte "$dossier/milieu.png" "Hiver à Londres"; sleep 1.1
sips -s format png -z 600 800 build/images/1.png --out "$dossier/recente.png" >/dev/null
build/decor "$PWD/build/images/1.png" & decor=$!
sleep 2
trap 'screencapture -x "$sortie/recherche-fin.png" || true; tail -5 "$HOME/Library/Logs/Captures.log" 2>/dev/null || true; kill $app $decor 2>/dev/null || true' EXIT
build/Captures.app/Contents/MacOS/Captures -dossier "$dossier" -coin basDroite -autorisationExpliquee YES & app=$!; sleep 3
[ ! -e "$index" ] || echouer "Les images ont été lues sans ouvrir le plateau"

avant=$(lsappinfo front)
build/souris clic; sleep 1.5; plateau || echouer "Plateau absent"
for essai in $(seq 60); do [ -e "$index" ] && grep -q "Londres" "$index" && grep -q "Paris" "$index" && break; [ "$essai" -lt 60 ] || echouer "Index incomplet : $(cat "$index" 2>/dev/null)"; sleep 1; done
[ "$(stat -f %Lp "$index")" = 600 ] || echouer "L'index est lisible par d'autres utilisateurs"
echo "Index : images lues à l'ouverture du plateau, fichier privé"

build/souris plateau "$app" champ; sleep 0.5; clic=$(build/souris etat "$app" | head -2); build/souris ecrire "PARIS ete"; sleep 1
etat=$(build/souris etat "$app")
screencapture -x "$sortie/recherche.png"
[ "$(lsappinfo front)" = "$avant" ] || echouer "La recherche a activé l'app"
build/souris plateau "$app" ouvrir; sleep 1.5
build/souris nommer "$app" "Copier le texte" >/dev/null || echouer "Aucun résultat pour « PARIS ete ». Au clic dans le champ :
$clic
Après la saisie :
$etat
Après le clic :
$(build/souris etat "$app")
Index : $(cat "$index")"
sleep 0.6; pbpaste | grep -q "Paris" || echouer "Mauvais résultat : $(pbpaste | head -3)"
! build/souris nommer "$app" "Capture suivante" >/dev/null || echouer "La recherche garde trop de captures"
echo "Recherche : une seule capture, malgré les accents, les majuscules et l'ordre des mots"
build/souris echap; sleep 0.8; ! build/souris apercu "$app" || echouer "Aperçu toujours ouvert"

build/souris plateau "$app" champ; sleep 0.4; build/souris ecrire "zzz"; sleep 0.8
screencapture -x "$sortie/recherche-vide.png"
build/souris plateau "$app" ouvrir; sleep 1.2; ! build/souris apercu "$app" || echouer "Un résultat pour « zzz »"
echo "Sans résultat : plateau vide"
build/souris plateau "$app" champ; sleep 0.4
build/souris echap; sleep 0.6; plateau || echouer "Échap a fermé le plateau au lieu d'effacer la recherche"
build/souris echap; sleep 1; ! plateau || echouer "Le second Échap n'a pas fermé le plateau"
echo "Échap : recherche effacée, puis plateau fermé"

rm "$dossier/ancienne.png"; sleep 1
build/souris clic; sleep 3
! grep -q "Paris" "$index" || echouer "Le texte d'une image supprimée est resté dans l'index"
grep -q "Londres" "$index" || echouer "L'index a oublié une image présente"
echo "Image supprimée : son texte est oublié"
