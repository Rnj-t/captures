#!/bin/bash
# Vérifie les gabarits de la capsule : entière, au repos, réveillée, avec et sans capture.
# Sur la machine de GitHub seulement : il prend la main sur la souris.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ]; then echo "À lancer sur GitHub seulement." >&2; exit 1; fi
sortie=build/rendu; mkdir -p "$sortie"
[ -x build/souris ] || swiftc Tests/Rendu/souris.swift -o build/souris
vide="$(mktemp -d)/Captures"; mkdir "$vide"
app=""; trap 'screencapture -x "$sortie/repos-fin.png" || true; [ -z "$app" ] || kill $app 2>/dev/null || true' EXIT

verifier() { # <étape> <taille attendue>
  local vue; vue=$(build/souris taille "$app")
  screencapture -x "$sortie/$1.png"
  [ "$vue" = "$2" ] || { echo "$1 : attendu $2, trouvé $vue" >&2; exit 1; }
  echo "$1 : $vue"
}
lancer() { build/Captures.app/Contents/MacOS/Captures -dossier "$1" -coin basDroite -autorisationExpliquee YES "${@:2}" & app=$!; sleep 2.5; }

build/souris eloigner
lancer "$PWD/build/images"
verifier pleine 208x56
sleep 5; verifier pleine-au-repos 64x32
build/souris approcher; sleep 1.2; verifier pleine-reveillee 208x56
sleep 5; verifier pleine-survolee 208x56
# Sans attendre les 4 secondes : le pointeur vient de partir.
build/souris eloigner; sleep 1.5; verifier pleine-au-repos-encore 64x32
kill $app; wait $app 2>/dev/null || true

lancer "$vide"
verifier vide 122x56
sleep 5; verifier vide-au-repos 32x32
cp "$(ls build/images/*.png | head -1)" "$vide/essai.png"; sleep 1.5
verifier premiere-capture 208x56
kill $app; wait $app 2>/dev/null || true

# Filme le réveil et la mise au repos : le contenu doit rester près du bord, sans saut.
[ -x build/decor ] || swiftc Tests/Rendu/decor.swift -o build/decor
swiftc Tests/Rendu/film.swift -o build/film
python3 -c 'import struct,sys,zlib
def bloc(t,d): return struct.pack(">I",len(d))+t+d+struct.pack(">I",zlib.crc32(t+d))
sys.stdout.buffer.write(b"\x89PNG\r\n\x1a\n"+bloc(b"IHDR",struct.pack(">IIBBBBB",8,8,8,0,0,0,0))+bloc(b"IDAT",zlib.compress((b"\0"+b"\xff"*8)*8))+bloc(b"IEND",b""))' > build/blanc.png
build/decor "$PWD/build/blanc.png" & decor=$!; sleep 2
trap '[ -z "$app" ] || kill $app 2>/dev/null || true; kill $decor 2>/dev/null || true' EXIT
build/souris eloigner; lancer "$PWD/build/images"; sleep 5
rm -f build/capsule.mov
screencapture -x -v -V 4 build/capsule.mov & film=$!
sleep 1.5; build/souris approcher; sleep 1; build/souris eloigner; wait $film || true
if [ -s build/capsule.mov ]; then
  build/film build/capsule.mov 70 || { [ $? -eq 2 ] && echo "::warning::Le film n'a pas pu être mesuré" || { echo "La capsule saute pendant son animation" >&2; exit 1; }; }
else echo "::warning::macOS n'a pas filmé l'écran"; fi
kill $app; wait $app 2>/dev/null || true

# Dix fois plus lente : le bouton doit sortir de la capsule comme il y rentre, et non apparaître à sa place.
build/souris eloigner; lancer "$PWD/build/images" -essaiLenteur 10; sleep 12
photographier() { # <nom> : la capsule, pendant l'animation
  local x y; read -r x y < <(osascript -l JavaScript -e 'ObjC.import("AppKit"); const z = $.NSScreen.mainScreen.visibleFrame, e = $.NSScreen.mainScreen.frame; `${z.origin.x + z.size.width - 260} ${e.size.height - z.origin.y - 110}`')
  for rang in $(seq -w 12); do screencapture -x -R "$x,$y,260,110" "$sortie/$1-$rang.png"; sleep 0.2; done
}
rm -f build/lente.mov
screencapture -x -v -V 16 build/lente.mov & film=$!
sleep 1.5; build/souris approcher; sleep 7; build/souris eloigner; wait $film || true
if [ -s build/lente.mov ]; then
  build/film build/lente.mov 70 bouton || { [ $? -eq 2 ] && echo "::warning::Le film ralenti n'a pas pu être mesuré" || { echo "Le bouton de capture ne sort pas de la capsule" >&2; exit 1; }; }
else echo "::warning::macOS n'a pas filmé l'écran"; fi
kill $decor 2>/dev/null || true; build/decor "$PWD/build/images/1.png" & decor=$!; sleep 7
build/souris approcher; photographier ouverture; sleep 5
build/souris eloigner; photographier fermeture
