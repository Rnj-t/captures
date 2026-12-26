#!/bin/bash
cd "$(dirname "$0")/.."; swiftc Tests/Rendu/texte.swift -o build/texte
d=$(mktemp -d); build/texte "$d/p.png" "Bonjour"; sips -s format png -z 3840 5120 "$d/p.png" --out "$d/g.png" >/dev/null; sips -s format jpeg "$d/g.png" --out "$d/g.jpg" >/dev/null; sips -s format heic "$d/g.png" --out "$d/g.heic" >/dev/null
cat > build/essai.swift <<'S'
import AppKit
import Accelerate
import ImageIO
func mo() -> (Int, Int) { var i = task_vm_info_data_t(); var n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / 4)
  _ = withUnsafeMutablePointer(to: &i) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
  return (Int(i.phys_footprint) / 1_048_576, Int(i.ledger_phys_footprint_peak) / 1_048_576) }
let url = URL(filePath: CommandLine.arguments[1]), mode = CommandLine.arguments[2], cote = Int(CommandLine.arguments[3])!
func source() -> CGImageSource { CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary)! }
func vignette(_ plus: [CFString: Any] = [:]) -> CGImage { CGImageSourceCreateThumbnailAtIndex(source(), 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: cote].merging(plus) { $1 } as CFDictionary)! }
func entiere(_ facteur: Int) -> CGImage { CGImageSourceCreateImageAtIndex(source(), 0, [kCGImageSourceShouldCache: false, kCGImageSourceSubsampleFactor: facteur] as CFDictionary)! }
func reduire(_ i: CGImage) -> CGImage {
  var f = vImage_CGImageFormat(bitsPerComponent: 8, bitsPerPixel: 32, colorSpace: i.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue))!
  var a = try! vImage_Buffer(cgImage: i, format: f); defer { a.free() }
  let r = min(1, Double(cote) / Double(max(i.width, i.height)))
  var b = try! vImage_Buffer(width: Int((Double(i.width) * r).rounded()), height: Int((Double(i.height) * r).rounded()), bitsPerPixel: 32); defer { b.free() }
  vImageScale_ARGB8888(&a, &b, nil, vImage_Flags(kvImageHighQualityResampling)); _ = f; f.renderingIntent = .defaultIntent
  return try! b.createCGImage(format: f) }
let facteur: Int = { let p = CGImageSourceCopyPropertiesAtIndex(source(), 0, nil) as! [CFString: Any]; let m = max(p[kCGImagePropertyPixelWidth] as! Int, p[kCGImagePropertyPixelHeight] as! Int); return [8, 4, 2].first { m / $0 >= cote } ?? 1 }()
let essais: [String: () -> CGImage] = [
  "vignette": { vignette([kCGImageSourceShouldCacheImmediately: true]) },
  "vignette+purge": { let v = vignette([kCGImageSourceShouldCacheImmediately: true]); malloc_zone_pressure_relief(nil, 0); return v },
  "vignette-differee": { vignette() },
  "vignette-sans-cache": { vignette([kCGImageSourceShouldCache: false, kCGImageSourceShouldCacheImmediately: false]) },
  "vignette-facteur": { vignette([kCGImageSourceSubsampleFactor: facteur]) },
  "entiere-vimage": { reduire(entiere(1)) },
  "facteur-vimage": { reduire(entiere(facteur)) },
  "facteur-vimage+purge": { let v = autoreleasepool { reduire(entiere(facteur)) }; malloc_zone_pressure_relief(nil, 0); return v }]
let tours = Int(CommandLine.arguments[4])!
var taille = ""; let avant = mo().0; let debut = Date()
for _ in 0..<tours { autoreleasepool { let v = essais[mode]!(); taille = "\(v.width)x\(v.height)" } }
let duree = Date().timeIntervalSince(debut) / Double(tours)
print("\(url.pathExtension) \(cote) \(mode) x\(tours) : \(avant) puis \(mo().0) Mo, pic \(mo().1), \(taille), \(Int(duree * 1000)) ms")
S
swiftc -O build/essai.swift -o build/essai || exit 1
for f in png jpg heic; do for m in vignette facteur-vimage facteur-vimage+purge; do for n in 1 12 60; do build/essai "$d/g.$f" $m 1300 $n; done; done; done
for m in vignette facteur-vimage+purge; do for n in 12 200; do build/essai "$d/g.png" $m 350 $n; done; done
exit 0
