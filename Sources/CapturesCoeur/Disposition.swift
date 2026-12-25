import Foundation

/// Place de chaque vignette dans le plateau : deux colonnes par jour, chaque image gardant ses proportions.
/// Tout est calculé d'avance, pour n'afficher ensuite que les vignettes visibles.
public struct Disposition: Sendable {
    public struct Titre: Identifiable, Sendable {
        public let nom: String
        public let y: CGFloat
        public var id: String { nom }
    }

    public struct Tuile: Identifiable, Sendable {
        public let fiche: Fiche
        public let cadre: CGRect
        public var id: URL { fiche.url }
    }

    public static let largeur: CGFloat = 356
    public static let ecart: CGFloat = 10
    public static let colonne = (largeur - ecart) / 2
    /// Hauteur réservée au nom du jour.
    public static let titre: CGFloat = 35
    /// Espace entre deux jours.
    static let entreJours: CGFloat = 14

    public private(set) var titres: [Titre] = []
    public private(set) var tuiles: [Tuile] = []
    public private(set) var hauteur: CGFloat = 0

    /// `fiches` : de la plus récente à la plus ancienne.
    public init(_ fiches: [Fiche], maintenant: Date = .now, calendrier: Calendar = .current) {
        var jour: Date?
        var bas: [CGFloat] = [0, 0]
        for fiche in fiches {
            let sien = calendrier.startOfDay(for: fiche.date)
            if sien != jour {
                let y = jour == nil ? 0 : max(bas[0], bas[1]) - Self.ecart + Self.entreJours
                titres.append(Titre(nom: nomDuJour(fiche.date, maintenant: maintenant, calendrier: calendrier), y: y))
                bas = [y + Self.titre, y + Self.titre]
                jour = sien
            }
            // Dans la colonne la moins remplie.
            let rang = bas[0] <= bas[1] ? 0 : 1
            let cadre = CGRect(
                x: CGFloat(rang) * (Self.colonne + Self.ecart), y: bas[rang],
                width: Self.colonne, height: Self.hauteur(fiche.pixels)
            )
            tuiles.append(Tuile(fiche: fiche, cadre: cadre))
            bas[rang] = cadre.maxY + Self.ecart
        }
        hauteur = tuiles.isEmpty ? 0 : max(bas[0], bas[1]) - Self.ecart
    }

    /// Une image très haute ou très large est recadrée.
    private static func hauteur(_ pixels: CGSize) -> CGFloat {
        let rapport = pixels.width > 0 ? pixels.height / pixels.width : 0.75
        return (colonne * min(1.4, max(0.46, rapport))).rounded()
    }

    /// Vignettes qui touchent la bande allant de `haut` à `bas`.
    public func tuiles(de haut: CGFloat, a bas: CGFloat) -> [Tuile] {
        tuiles.filter { $0.cadre.maxY >= haut && $0.cadre.minY <= bas }
    }
}
