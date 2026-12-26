// Mesure, dans un film de l'écran, la distance entre le bord droit de la capsule et son contenu le plus à droite.
// Avec « bouton », vérifie aussi que le bouton de capture sort de la capsule comme il y rentre.
// La capsule est en bas à droite, sur un fond blanc. Usage : film <fichier> <distance permise, en points>
import AppKit
import AVFoundation

let ecran = NSScreen.main!, zone = ecran.visibleFrame
let film = AVURLAsset(url: URL(filePath: CommandLine.arguments[1]))
let piste = try await film.loadTracks(withMediaType: .video)[0]
let lecteur = try AVAssetReader(asset: film)
let sortie = AVAssetReaderTrackOutput(track: piste, outputSettings: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
])
lecteur.add(sortie)
lecteur.startReading()
var distances: [Int] = []
/// Pour chaque image, distance entre le bord droit et le contenu le plus à gauche.
var gauches: [Int] = []
while let extrait = sortie.copyNextSampleBuffer() {
    guard let image = CMSampleBufferGetImageBuffer(extrait) else { continue }
    CVPixelBufferLockBaseAddress(image, .readOnly)
    defer { CVPixelBufferUnlockBaseAddress(image, .readOnly) }
    let pas = CVPixelBufferGetBytesPerRow(image)
    let echelle = CGFloat(CVPixelBufferGetWidth(image)) / ecran.frame.width
    let octets = CVPixelBufferGetBaseAddress(image)!.assumingMemoryBound(to: UInt8.self)
    let bord = Int((zone.maxX - 20) * echelle), gauche = Int((zone.maxX - 228) * echelle)
    let haut = Int((ecran.frame.height - zone.minY - 76) * echelle), bas = Int((ecran.frame.height - zone.minY - 20) * echelle)
    let colonne = stride(from: bord - 1, through: gauche, by: -1).first { x in
        (haut..<bas).contains { y in
            let p = y * pas + x * 4
            return Int(octets[p]) + Int(octets[p + 1]) + Int(octets[p + 2]) < 270
        }
    }
    let premiere = (gauche..<bord).first { x in
        (haut..<bas).contains { y in
            let p = y * pas + x * 4
            return Int(octets[p]) + Int(octets[p + 1]) + Int(octets[p + 2]) < 480
        }
    }
    if let premiere { gauches.append(Int(CGFloat(bord - premiere) / echelle)) }
    if let colonne { distances.append(Int(CGFloat(bord - colonne) / echelle)) }
}
guard let maximum = distances.max() else { print("Film illisible : \(distances.count) images"); exit(2) }
print("Contenu entre \(distances.min()!) et \(maximum) points du bord, sur \(distances.count) images, \(Set(distances).count) positions")
print("Contenu le plus à gauche : \(gauches)")
// Entière, la capsule a son bouton à 190 points du bord et ses vignettes à moins de 135.
if let ouverte = gauches.firstIndex(where: { $0 >= 186 }), let fermeture = gauches.lastIndex(where: { $0 >= 186 }) {
    func passages(_ images: ArraySlice<Int>) -> Int { images.count { (136..<186).contains($0) } }
    let sortie = passages(gauches[..<ouverte]), rentree = passages(gauches[fermeture...])
    print("Bouton en chemin : \(sortie) images à l'ouverture, \(rentree) à la fermeture")
    if CommandLine.arguments.contains("bouton"), sortie < 3 || rentree < 3 { exit(1) }
} else {
    print("Bouton jamais vu en place")
    if CommandLine.arguments.contains("bouton") { exit(2) }
}
exit(maximum <= Int(CommandLine.arguments[2])! ? 0 : 1)
