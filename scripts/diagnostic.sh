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
malloc_history $app -allBySize 2>&1 | grep -E "calls? for [0-9]{7,}|bytes:" | sed -n 1,6p | cut -c1-5000
bloc=$(vmmap $app | grep "MALLOC_LARGE  .*DefaultPurg" | sed -n 2p | sed -E 's/.* ([0-9a-f]+)-[0-9a-f]+ .*/\1/'); echo "bloc $bloc"; malloc_history $app 0x$bloc 2>&1 | tail -n +14 | cut -c1-5000 | head -30
leaks --referenceTree --groupByType $app 2>/dev/null | grep -n "5.0\|5.1M\|4.9M\|CGImage" | sed -n 1,25p | cut -c1-300
kill $app
cat > build/essai.swift <<'S'
import AppKit
import ImageIO
func mo() -> Int { var i = task_vm_info_data_t(); var n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / 4)
  _ = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
  return Int(i.phys_footprint) / 1_048_576 }
let url = URL(filePath: CommandLine.arguments[1])
func lire(_ immediat: Bool) -> CGImage {
  let s = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary)!
  return CGImageSourceCreateThumbnailAtIndex(s, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceShouldCacheImmediately: immediat, kCGImageSourceShouldCache: immediat, kCGImageSourceThumbnailMaxPixelSize: 1300] as CFDictionary)! }
func copier(_ i: CGImage) -> CGImage { let c = CGContext(data: nil, width: i.width, height: i.height, bitsPerComponent: 8, bytesPerRow: 0, space: i.colorSpace!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
  c.draw(i, in: CGRect(x: 0, y: 0, width: i.width, height: i.height)); return c.makeImage()! }
func afficher(_ i: CGImage) { let l = CALayer(); l.contents = i; let f = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400), styleMask: .borderless, backing: .buffered, defer: false)
  f.isReleasedWhenClosed = false; let v = NSView(); v.layer = l; v.wantsLayer = true; f.contentView = v; f.orderFrontRegardless(); RunLoop.main.run(until: .now + 0.4); f.contentView = nil; f.close(); RunLoop.main.run(until: .now + 0.2) }
let _ = NSApplication.shared
for (nom, f) in [("décoder", { _ = lire(true) }), ("décoder sans cache", { _ = lire(false) }), ("afficher", { afficher(lire(true)) }), ("afficher sans cache", { afficher(lire(false)) }), ("afficher une copie", { afficher(copier(lire(false))) })] as [(String, () -> Void)] {
  let avant = mo(); for _ in 0..<8 { autoreleasepool { f() } }; print("\(nom) : \(avant) puis \(mo()) Mo") }
S
swiftc build/essai.swift -o build/essai && build/essai "$d/g.png"
