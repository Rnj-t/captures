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

    /// Carte des images reçues par AirDrop. Seule, l'image est montrée en grand ; à plusieurs, en éventail.
    public static func recues(_ nombre: Int) -> (taille: CGSize, image: CGSize) {
        nombre == 1
            ? (CGSize(width: 316, height: 388), CGSize(width: 292, height: 236))
            : (CGSize(width: 316, height: 304), CGSize(width: 88, height: 118))
    }

    /// Plus grand côté de la vignette à décoder pour remplir l'image.
    public func cote(pixels: CGSize) -> Int { Vignette.cote(pixels: pixels, remplir: image) }
}
