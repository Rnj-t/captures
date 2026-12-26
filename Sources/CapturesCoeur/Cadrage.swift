import Foundation

/// Dimensions de l'aperçu, en points. Reprend la maquette, qui montre un écran de 1 360 points de large.
public struct Cadrage: Equatable, Sendable {
    /// Bord de verre autour de l'image.
    public static let bord: CGFloat = 12

    public let image: CGSize
    /// Largeur de la carte de verre, assez grande pour les boutons même si l'image est petite.
    public let largeur: CGFloat

    /// `pixels` : taille de la capture. `echelle` : pixels par point de l'écran. `ecran` : place disponible.
    /// Une capture n'est jamais agrandie au-delà de sa taille réelle : elle deviendrait floue.
    public init(pixels: CGSize, echelle: CGFloat, ecran: CGSize) {
        if pixels.width > 0, pixels.height > 0 {
            let large = min(max(760, ecran.width * 0.56), ecran.width - 72)
            let k = min(1 / max(1, echelle), large / pixels.width, (ecran.height - 210) / pixels.height)
            image = CGSize(
                width: max(1, (pixels.width * k).rounded()), height: max(1, (pixels.height * k).rounded())
            )
        } else {
            image = CGSize(width: 420, height: 240) // Image illisible : la place d'un message.
        }
        largeur = max(image.width + 2 * Self.bord, min(540, ecran.width - 40))
    }
}
