import CoreGraphics

/// Dimensions de la carte d'arrivée, en points. Reprend la maquette.
public struct Carte: Equatable, Sendable {
    public static let largeur: CGFloat = 276
    /// Bord de verre autour de l'image.
    public static let bord: CGFloat = 8
    /// Côté d'un bouton, et écart entre l'image et les boutons.
    public static let bouton: CGFloat = 44
    public static let ecart: CGFloat = 6

    /// Place de l'image dans la carte. Une image très haute ou très large y est recadrée.
    public let image: CGSize

    /// `pixels` : taille de la capture.
    public init(pixels: CGSize) {
        let largeur = Self.largeur - 2 * Self.bord
        let rapport = pixels.width > 0 ? pixels.height / pixels.width : 1
        image = CGSize(width: largeur, height: (largeur * min(1.1, max(0.4, rapport))).rounded())
    }

    public var taille: CGSize {
        CGSize(width: Self.largeur, height: Self.bord + image.height + Self.ecart + Self.bouton + Self.bord)
    }

    /// Plus grand côté de la vignette à décoder pour remplir l'image sur un écran Retina,
    /// sans jamais dépasser la capture.
    public func cote(pixels: CGSize) -> Int {
        guard pixels.width > 0, pixels.height > 0 else { return 1 }
        let echelle = 2 * max(image.width / pixels.width, image.height / pixels.height)
        return Int((max(pixels.width, pixels.height) * min(1, echelle)).rounded(.up))
    }
}
