#!/bin/bash
# Imite des envois AirDrop dans un dossier d'essai : marque de macOS, envoi groupé, arrivée lente, annulation, copie.
# Un vrai envoi depuis un iPhone, et la question de macOS sur Téléchargements, s'essaient sur un vrai Mac.
# Sur la machine de GitHub seulement : il prend la main sur la souris et le clavier.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "À lancer sur GitHub seulement." >&2; exit 1; fi
sortie=build/rendu; mkdir -p "$sortie"; temporaire=$(mktemp -d)
swiftc Tests/Rendu/souris.swift -o build/souris
domaine=io.github.rnj-t.captures
arrivees="$temporaire/Arrivees"; captures="$temporaire/Captures"; mkdir "$arrivees" "$captures"
echouer() { echo "$1" >&2; exit 1; }
nommer() { build/souris nommer "$app" "$1"; }
carte() { build/souris taille "$app" | grep -q '^316x'; }
contenu() { ls "$1" | sort | tr '\n' ' '; }
contient() { for _ in $(seq 20); do [ "$(contenu "$1")" = "$2" ] && return; sleep 0.5; done; echouer "$3 : attendu « $2 », trouvé « $(contenu "$1") »"; }
attendre_carte() { for _ in $(seq 20); do carte && { sleep 0.8; return; }; sleep 0.25; done; echouer "$1 : pas de carte, arrivées « $(contenu "$arrivees") », captures « $(contenu "$captures") » ($(build/souris taille "$app" | tr '\n' ' '))"; }
sans_carte() { sleep 0.8; if carte; then echouer "$1 : la carte est restée"; fi; }
marquer() { xattr -w com.apple.quarantine "0081;$(printf %x "$2");${3:-sharingd};$(uuidgen)" "$1"; }
image() { sips -s format "${2##*.}" -z 600 800 build/images/1.png --out "$1/$2" >/dev/null; }
app=
trap 'screencapture -x "$sortie/airdrop-fin.png" || true; tail -5 "$HOME/Library/Logs/Captures.log" 2>/dev/null || true; [ -z "$app" ] || kill $app 2>/dev/null || true; chmod 755 "$arrivees"; defaults delete $domaine airdropDepuis 2>/dev/null || true' EXIT
maintenant=$(date +%s); depuis=$((maintenant - 60))
lancer() { build/Captures.app/Contents/MacOS/Captures -dossier "$captures" -dossierAirDrop "$arrivees" -coin basDroite -autorisationExpliquee YES "$@" & app=$!; sleep 3; }
quitter() { kill $app; wait $app 2>/dev/null || true; app=; }

# Tout ce qui ne doit pas bouger, et une image reçue pendant que l'app était fermée.
image "$arrivees" web.png; marquer "$arrivees/web.png" "$maintenant" Safari
image "$arrivees" sans-marque.png
image "$arrivees" ancienne.png; marquer "$arrivees/ancienne.png" $((depuis - 100))
echo "%PDF-1.4" > "$arrivees/facture.pdf"; marquer "$arrivees/facture.pdf" "$maintenant"
echo video > "$arrivees/film.mov"; marquer "$arrivees/film.mov" "$maintenant"
autres="ancienne.png facture.pdf film.mov sans-marque.png web.png "
image "$arrivees" fermee.png; marquer "$arrivees/fermee.png" "$maintenant"

lancer; sleep 2; contient "$arrivees" "ancienne.png facture.pdf fermee.png film.mov sans-marque.png web.png " "Réception désactivée"
quitter; echo "Désactivée : rien ne bouge"
avant=$(lsappinfo front); lancer -airdropDepuis "$depuis"
contient "$captures" "fermee.png " "Ouverture"; contient "$arrivees" "$autres" "Autres fichiers"
quitter; echo "Ouverture : l'image reçue entre-temps est rangée ; PDF, vidéo, image du web et ancien envoi n'ont pas bougé"

lancer -airdropDepuis "$depuis"; printf vide | pbcopy
image "$temporaire" seule.png; marquer "$temporaire/seule.png" "$(date +%s)"; mv "$temporaire/seule.png" "$arrivees/"
attendre_carte "Une image"; screencapture -x "$sortie/airdrop-une.png"
[ "$(lsappinfo front)" = "$avant" ] || echouer "La carte a pris le focus"
contient "$captures" "fermee.png seule.png " "Une image"
[ "$(pbpaste)" = vide ] || echouer "Le presse-papiers a changé sans clic"
nommer "Annuler, remettre"; contient "$arrivees" "ancienne.png facture.pdf film.mov sans-marque.png seule.png web.png " "Annuler"
sans_carte "Annuler"; sleep 3; contient "$captures" "fermee.png " "Image rendue"
echo "Une image : rangée, puis remise à sa place par « Annuler », sans être reprise"
rm "$arrivees/seule.png"; build/souris eloigner

# Un envoi groupé, dont une photo HEIC et un nom déjà pris.
heure=$(date +%s); mkdir "$temporaire/envoi"
image "$temporaire/envoi" fermee.png; image "$temporaire/envoi" photo.heic; image "$temporaire/envoi" b.jpeg
for f in "$temporaire"/envoi/*; do marquer "$f" "$heure"; mv "$f" "$arrivees/"; sleep 0.3; done
attendre_carte "Envoi groupé"; screencapture -x "$sortie/airdrop-trois.png"
contient "$captures" "b.jpeg fermee 2.png fermee.png photo.heic " "Envoi groupé"; contient "$arrivees" "$autres" "Envoi groupé"
empreinte=$(shasum "$captures/photo.heic"); nommer "Copier"; sleep 1.5; screencapture -x "$sortie/airdrop-copiees.png"
recu="$temporaire/recu"; mkdir "$recu"
osascript - "$recu" <<'FINDER'
on run arguments
  tell application "Finder"
    activate
    open (POSIX file (item 1 of arguments) as alias)
  end tell
end run
FINDER
sleep 1.5; build/souris coller; contient "$recu" "b.jpeg fermee 2.png photo.jpg " "Copier trois images"
[ "$(sips -g format "$recu/photo.jpg" | awk '/format/ {print $2}')" = jpeg ] || echouer "La photo collée n'est pas en JPEG"
[ "$(shasum "$captures/photo.heic")" = "$empreinte" ] || echouer "La photo d'origine a changé"
osascript -e 'tell application "Finder" to close front window'
echo "Trois images : une seule carte, collées dans le Finder, la photo HEIC en JPEG et l'original intact"
build/souris eloigner; sleep 7; sans_carte "Après 6 s"

# Une image qui arrive lentement, par morceaux, et dont la marque est posée après la création du fichier.
image "$temporaire" lente.png; taille=$(stat -f %z "$temporaire/lente.png"); part=$((taille / 8 + 1))
morceau() { dd if="$temporaire/lente.png" bs="$part" skip="$1" count=1 2>/dev/null; }
morceau 0 > "$arrivees/lente.png"; sleep 0.5; marquer "$arrivees/lente.png" "$(date +%s)"
for rang in $(seq 1 7); do
  sleep 0.6; [ -f "$arrivees/lente.png" ] || echouer "Image déplacée avant la fin de sa réception"
  morceau "$rang" >> "$arrivees/lente.png"
done
attendre_carte "Arrivée lente"; cmp "$temporaire/lente.png" "$captures/lente.png" || echouer "Image incomplète"
build/souris echap; sans_carte "Échap"; [ -f "$captures/lente.png" ] || echouer "Échap a retiré l'image"
echo "Arrivée lente : déplacée une fois complète ; Échap ferme la carte et garde l'image"

# Le plateau et l'aperçu disent quelles images viennent d'AirDrop.
image "$captures" capture.png
build/souris clic; sleep 2; screencapture -x "$sortie/airdrop-reperes.png"
build/souris etat "$app" > "$temporaire/etat"
[ "$(grep -c "Ouvrir .*, reçue par AirDrop" "$temporaire/etat")" -ge 4 ] || { cat "$temporaire/etat"; echouer "Images AirDrop sans repère dans le plateau"; }
grep "Ouvrir capture" "$temporaire/etat" | { ! grep -q "AirDrop"; } || echouer "Une capture porte le repère AirDrop"
nommer "Ouvrir lente"; sleep 1.5; screencapture -x "$sortie/airdrop-apercu.png"
build/souris etat "$app" > "$temporaire/etat"; grep "reçue par AirDrop" "$temporaire/etat" | grep -qv "Ouvrir " || { cat "$temporaire/etat"; echouer "L'aperçu ne dit pas qu'elle vient d'AirDrop"; }
build/souris echap; sleep 1; rm "$captures/capture.png"
echo "Repère AirDrop : sur les images reçues seulement, dans le plateau et l'aperçu"

# Plateau encore ouvert : un message remplace la carte.
image "$temporaire" plateau.png; marquer "$temporaire/plateau.png" "$(date +%s)"; mv "$temporaire/plateau.png" "$arrivees/"
for _ in $(seq 20); do [ -f "$captures/plateau.png" ] && break; sleep 0.25; done; sleep 0.8
screencapture -x "$sortie/airdrop-plateau.png"; if carte; then echouer "La carte s'ouvre par-dessus le plateau"; fi
build/souris annuler "$app"; sleep 1; [ -f "$arrivees/plateau.png" ] || echouer "« Annuler » du message n'a pas rendu l'image"
rm "$arrivees/plateau.png"; quitter; echo "Plateau ouvert : message, et « Annuler » rend l'image"

# Accès refusé, puis réglage.
chmod 000 "$arrivees"; lancer
build/souris menu "$app" "$sortie/menu.png"; sleep 1.5; nommer "Recevoir les images"; sleep 1.5
screencapture -x "$sortie/airdrop-refus.png"; build/souris etat "$app" > "$temporaire/etat"
grep -q "bloque" "$temporaire/etat" || { cat "$temporaire/etat"; echouer "Le refus n'est pas expliqué"; }
kill -0 $app || echouer "Le refus a fermé l'app"
chmod 755 "$arrivees"; nommer "Recevoir les images"; sleep 0.8
if defaults read $domaine airdropDepuis >/dev/null 2>&1; then echouer "La réception ne se désactive pas"; fi
nommer "Recevoir les images"; sleep 1.2; defaults read $domaine airdropDepuis >/dev/null || echouer "La réception ne s'active pas"
image "$temporaire" reglee.png; marquer "$temporaire/reglee.png" "$(($(date +%s) + 1))"; mv "$temporaire/reglee.png" "$arrivees/"
attendre_carte "Activée dans les réglages"
contient "$arrivees" "$autres" "Activation"
echo "Réglages : refus expliqué, désactivation, puis activation sans reprendre les anciens envois"
