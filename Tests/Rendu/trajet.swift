// Vérifie, sur des photos prises pendant l'animation ralentie, que le bouton de capture sort de la capsule en glissant.
// Compare chaque photo à la capsule au repos : tout ce qui change à gauche vient du bouton, de son verre ou de son ombre.
// Usage : trajet <photo au repos> <photos d'un sens, dans l'ordre>
import AppKit

struct Photo {
    let largeur: Int, hauteur: Int, octets: [UInt8]
    init?(_ chemin: String) {
        guard let image = NSImage(contentsOfFile: chemin)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let l = image.width, h = image.height
        var lus = [UInt8](repeating: 0, count: l * h * 4)
        guard let contexte = CGContext(
            data: &lus, width: l, height: h, bitsPerComponent: 8, bytesPerRow: l * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        contexte.draw(image, in: CGRect(x: 0, y: 0, width: l, height: h))
        (largeur, hauteur, octets) = (l, h, lus)
    }
}

let chemins = Array(CommandLine.arguments.dropFirst())
guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { print("Animations désactivées sur cette machine"); exit(2) }
guard let repos = Photo(chemins[0]) else { print("Photo au repos illisible"); exit(2) }
/// Avancée du changement, depuis le bord droit de la photo, en pour cent de sa largeur.
let avancees = chemins.dropFirst().map { chemin -> Int in
    guard let photo = Photo(chemin), photo.largeur == repos.largeur, photo.hauteur == repos.hauteur else { return -1 }
    let colonne = (0..<photo.largeur).first { x in
        // Plusieurs points, pour ne pas compter un parasite.
        (0..<photo.hauteur).count { y in
            let p = (y * photo.largeur + x) * 4
            return (0..<3).reduce(0) { $0 + abs(Int(photo.octets[p + $1]) - Int(repos.octets[p + $1])) } > 30
        } >= 3
    }
    return colonne.map { 100 * (photo.largeur - $0) / photo.largeur } ?? 0
}
let complet = avancees.max() ?? 0
print("Avancée du bouton : \(avancees)")
guard complet >= 60 else { print("Capsule jamais ouverte sur ces photos"); exit(1) }
// Au repos, la capsule occupe déjà un tiers de la photo : elle masque le début du trajet.
let etapes = Set(avancees.filter { $0 > 34 && $0 < complet - 2 })
print("Positions différentes en chemin : \(etapes.count)")
exit(etapes.count >= 2 ? 0 : 1)
