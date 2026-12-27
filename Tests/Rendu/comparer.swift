// Compare deux images de même taille. Affiche la part de pixels nettement différents, en pour mille.
// Usage : comparer <image> <référence> [x y largeur hauteur], pour ne garder qu'une partie de la référence, en pixels.
import AppKit

func pixels(_ chemin: String, partie: CGRect? = nil) -> (Int, Int, [UInt8]) {
    guard let source = CGImageSourceCreateWithURL(URL(filePath: chemin) as CFURL, nil),
          let entiere = CGImageSourceCreateImageAtIndex(source, 0, nil),
          let image = partie == nil ? entiere : entiere.cropping(to: partie!) else { print("illisible : \(chemin)"); exit(2) }
    var octets = [UInt8](repeating: 0, count: image.width * image.height * 4)
    let contexte = CGContext(
        data: &octets, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    contexte.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    return (image.width, image.height, octets)
}
let n = CommandLine.arguments.dropFirst(3).compactMap { Double($0) }
let partie = n.count == 4 ? CGRect(x: n[0], y: n[1], width: n[2], height: n[3]) : nil
let a = pixels(CommandLine.arguments[1]), b = pixels(CommandLine.arguments[2], partie: partie)
guard a.0 == b.0, a.1 == b.1 else { print("tailles différentes : \(a.0)x\(a.1) et \(b.0)x\(b.1)"); exit(1) }
var differents = 0
for i in stride(from: 0, to: a.2.count, by: 4)
where (0..<3).contains(where: { abs(Int(a.2[i + $0]) - Int(b.2[i + $0])) > 16 }) { differents += 1 }
let pourMille = differents * 1000 / (a.0 * a.1)
print("\(a.0)x\(a.1), pixels différents : \(pourMille) ‰")
exit(pourMille <= 5 ? 0 : 1)
