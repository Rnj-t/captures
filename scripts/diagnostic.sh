#!/bin/bash
cd "$(dirname "$0")/.."; ls build/images 2>/dev/null | head -3; mkdir -p build/rendu
swiftc Tests/Rendu/souris.swift -o build/souris; swiftc Tests/Rendu/texte.swift -o build/texte; swiftc Tests/Rendu/decor.swift -o build/decor
journal="$HOME/Library/Logs/Captures.log"
d="$(mktemp -d)/Captures"; mkdir "$d"; build/texte "$d/a.png" "Été à Paris"; build/texte "$d/b.png" "Hiver"
build/decor "$d/b.png" & decor=$!; sleep 2
build/Captures.app/Contents/MacOS/Captures -dossier "$d" -coin basDroite -autorisationExpliquee YES & app=$!; sleep 3
build/souris clic; sleep 5; build/souris taille $app
echo "== clic dans le champ"; : > "$journal"; build/souris plateau $app champ; sleep 1; build/souris ecrire "Pa"; sleep 1; cat "$journal"; build/souris etat $app | head -3
echo "== second clic"; : > "$journal"; build/souris plateau $app champ; sleep 1; build/souris ecrire "ri"; sleep 1; cat "$journal"; build/souris etat $app | head -3
kill $app $decor
echo "== mémoire"
d="$(mktemp -d)/Captures"; mkdir "$d"; build/texte "$d/p.png" "Bonjour"; sips -s format png -z 3840 5120 "$d/p.png" --out "$d/g.png" >/dev/null; rm "$d/p.png"
MallocStackLogging=1 build/Captures.app/Contents/MacOS/Captures -dossier "$d" -coin basDroite -autorisationExpliquee YES -essaiSansTexte YES 2>/dev/null & app=$!; sleep 5
build/souris clic; sleep 4
for i in $(seq 8); do build/souris plateau $app ouvrir; sleep 2.5; build/souris echap; sleep 1.5; done
footprint $app | grep -E "MALLOC_LARGE|TOTAL"
vmmap $app | grep MALLOC_LARGE | head -20
malloc_history $app -allBySize 2>&1 | grep -v "^$" | head -12 | cut -c1-6000
leaks $app 2>&1 | grep -E "leaks for|ROOT|<" | head -20
kill $app
