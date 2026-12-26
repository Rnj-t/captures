// Mesure le contraste d'un texte de l'écran avec son fond. Usage : contraste <photo> <texte>
import AppKit
import Vision

let image = NSBitmapImageRep(data: try! Data(contentsOf: URL(filePath: CommandLine.arguments[1])))!
let demande = VNRecognizeTextRequest()
demande.recognitionLanguages = ["fr-FR"]
try VNImageRequestHandler(cgImage: image.cgImage!).perform([demande])
let textes = (demande.results ?? []).compactMap { lu in lu.topCandidates(1).first.map { ($0.string, lu.boundingBox) } }
guard let (_, cadre) = textes.first(where: { $0.0 == CommandLine.arguments[2] }) else {
    print("« \(CommandLine.arguments[2]) » absent : \(textes.map(\.0))"); exit(1)
}
func luminance(_ x: Int, _ y: Int) -> Double {
    let c = image.colorAt(x: x, y: y)!.usingColorSpace(.sRGB)!
    let v = [c.redComponent, c.greenComponent, c.blueComponent].map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
    return 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2]
}
let l = Double(image.pixelsWide), h = Double(image.pixelsHigh)
var valeurs: [Double] = []
for y in Int((1 - cadre.maxY) * h)..<Int((1 - cadre.minY) * h) {
    for x in Int(cadre.minX * l)..<Int(cadre.maxX * l) { valeurs.append(luminance(x, y)) }
}
valeurs.sort()
// Le fond occupe la plus grande part du cadre : c'est la médiane.
let fond = valeurs[valeurs.count / 2], sombre = valeurs.first!, clair = valeurs.last!
let encre = fond - sombre > clair - fond ? sombre : clair
let contraste = (max(fond, encre) + 0.05) / (min(fond, encre) + 0.05)
print(String(format: "Contraste de « %@ » : %.1f (texte %@)", CommandLine.arguments[2], contraste, encre < fond ? "foncé" : "clair"))
exit(contraste >= 4.5 ? 0 : 1)
