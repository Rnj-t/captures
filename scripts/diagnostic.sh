#!/bin/bash
# Diagnostic jetable : pourquoi le Finder refuse-t-il de copier l'app (erreur -8058) ?
set -uo pipefail
cd "$(dirname "$0")/.."
sortie=build/rendu; mkdir -p "$sortie"; volume="/Volumes/Installer Captures"; bureau="$HOME/Desktop"
swiftc Tests/Rendu/souris.swift -o build/souris
cat > build/tirer.swift <<'S'
import CoreGraphics
import Foundation
let n = CommandLine.arguments.dropFirst().map { Double($0)! }
func envoyer(_ t: CGEventType, _ x: Double, _ y: Double) {
    CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: CGPoint(x: x, y: y), mouseButton: .left)?.post(tap: .cghidEventTap); usleep(40_000)
}
envoyer(.mouseMoved, n[0], n[1]); usleep(300_000); envoyer(.leftMouseDown, n[0], n[1]); usleep(300_000)
for i in 1...30 { envoyer(.leftMouseDragged, n[0] + (n[2] - n[0]) * Double(i) / 30, n[1] + (n[3] - n[1]) * Double(i) / 30) }
usleep(900_000); envoyer(.leftMouseUp, n[2], n[3])
S
swiftc build/tirer.swift -o build/tirer
scripts/image-disque.sh; open build/Captures.dmg; sleep 5
copier() { # nom, source, dossier
  echo "--- $1"; osascript - "$2" "$3" <<'F' 2>&1 | tail -1
on run a
  with timeout of 60 seconds
    tell application "Finder" to duplicate (POSIX file (item 1 of a) as alias) to (POSIX file (item 2 of a) as alias) with replacing
  end timeout
  return "réussi"
end run
F
}
echo essai > "$bureau/note.txt"
copier "Texte vers Applications" "$bureau/note.txt" /Applications
mkdir -p build/a "$bureau/b"
copier "App de l'image disque vers le Bureau" "$volume/Captures.app" "$bureau"
copier "App de build vers b" "$PWD/build/Captures.app" "$bureau/b"
copier "App de l'image disque vers Applications" "$volume/Captures.app" /Applications
copier "App d'Apple vers b" /System/Applications/Chess.app "$bureau/b"
ditto build/Captures.app build/a/Captures.app; codesign --remove-signature build/a/Captures.app 2>&1; rm -rf "$bureau/b/Captures.app"
copier "App sans signature vers b" "$PWD/build/a/Captures.app" "$bureau/b"
ls -la "$bureau" "$bureau/b" /Applications | grep -i "captures\|note\|chess"
echo "=== À la souris"
for passage in nouvelle remplacement; do
  [ $passage = nouvelle ] && rm -rf /Applications/Captures.app || { rm -rf /Applications/Captures.app; ditto build/Captures.app /Applications/Captures.app; touch /Applications/Captures.app/ancienne; }
  osascript -e 'tell application "Finder" to activate' -e 'tell application "Finder" to open disk "Installer Captures"'; sleep 2
  b=$(osascript -e 'tell application "Finder" to get bounds of front window'); echo "Fenêtre : $b"
  x=$(cut -d, -f1 <<< "$b" | tr -d ' '); y=$(cut -d, -f2 <<< "$b" | tr -d ' ')
  build/tirer $((x + 170)) $((y + 138)) $((x + 470)) $((y + 138)); sleep 4; screencapture -x "$sortie/tirer-$passage.png"
  swiftc Tests/Rendu/souris.swift -o build/souris 2>/dev/null
  if [ $passage = remplacement ]; then build/souris texte "$sortie/question.png" Remplacer || build/souris texte "$sortie/question.png" Replace; sleep 4; fi
  build/souris texte "$sortie/apres-$passage.png" zzz | cut -c1-900
  ls -la /Applications/Captures.app 2>&1; codesign --verify --strict /Applications/Captures.app && echo "signature bonne"
done
echo "=== Journal"
log show --last 4m --style compact --predicate 'process == "Finder" OR process == "DesktopServicesHelper" OR process == "tccd" OR process == "syspolicyd"' 2>/dev/null | grep -i "captures\|8058\|deny\|denied\|error" | cut -c1-300 | tail -50
