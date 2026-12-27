import CoreGraphics

/// Moniteurs proposés pour une capture : une rangée de miniatures de même hauteur, de gauche à droite.
public struct RangeeEcrans: Equatable, Sendable {
    public struct Case: Equatable, Sendable {
        /// Rang du moniteur dans la liste donnée au départ.
        public let rang: Int
        public let largeur: CGFloat
        /// Taille de l'image, centrée en haut de la case.
        public let miniature: CGSize
    }

    public let cases: [Case]
    public let taille: CGSize

    public static let marge: CGFloat = 8
    /// Nom sous la miniature, avec l'espace qui l'en sépare.
    public static let legende: CGFloat = 22
    public static let ecart: CGFloat = 4
    /// Place minimale pour lire le nom, même sous un moniteur debout.
    static let largeurNom: CGFloat = 92
    static let hauteur: CGFloat = 72
    /// Place de toutes les miniatures réunies : quatre moniteurs tiennent sur l'écran d'un portable.
    static let largeurMax: CGFloat = 480

    /// `ecrans` : cadres dans le repère d'AppKit. Leur position ne donne que l'ordre.
    public init(_ ecrans: [CGRect]) {
        let valides = ecrans.indices.filter { ecrans[$0].width > 0 && ecrans[$0].height > 0 }
            // À la même abscisse, le plus haut d'abord.
            .sorted { (ecrans[$0].minX, -ecrans[$0].maxY) < (ecrans[$1].minX, -ecrans[$1].maxY) }
        guard !valides.isEmpty else {
            (cases, taille) = ([], .zero)
            return
        }
        let proportions = valides.map { ecrans[$0].width / ecrans[$0].height }
        let hauteur = min(Self.hauteur, Self.largeurMax / proportions.reduce(0, +)).rounded()
        cases = zip(valides, proportions).map { rang, proportion in
            let miniature = CGSize(width: (hauteur * proportion).rounded(), height: hauteur)
            return Case(rang: rang, largeur: max(miniature.width, Self.largeurNom) + 2 * Self.marge, miniature: miniature)
        }
        taille = CGSize(
            width: cases.map(\.largeur).reduce(0, +) + Self.ecart * CGFloat(cases.count - 1),
            height: hauteur + Self.legende + 2 * Self.marge
        )
    }

    /// Numérote les moniteurs du même nom, dans l'ordre donné.
    public static func distinguer(_ noms: [String]) -> [String] {
        var vus: [String: Int] = [:]
        return noms.map { nom in
            guard noms.count(where: { $0 == nom }) > 1 else { return nom }
            vus[nom, default: 0] += 1
            return "\(nom) (\(vus[nom]!))"
        }
    }
}
