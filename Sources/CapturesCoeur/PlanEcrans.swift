import CoreGraphics

/// Petit plan des moniteurs, pour choisir celui à capturer : une case par moniteur, à sa place réelle.
public struct PlanEcrans: Equatable, Sendable {
    public struct Case: Equatable, Sendable {
        /// Rang du moniteur dans la liste donnée au départ.
        public let rang: Int
        /// Dans le repère du plan, origine en haut à gauche.
        public let cadre: CGRect
        /// Taille de l'image, centrée en haut de la case.
        public let miniature: CGSize
    }

    /// De gauche à droite, puis de haut en bas.
    public let cases: [Case]
    public let taille: CGSize

    public static let marge: CGFloat = 8
    /// Nom sous la miniature, avec l'espace qui l'en sépare.
    public static let legende: CGFloat = 22
    static let ecart: CGFloat = 4
    /// Place minimale pour lire le nom, même sous un moniteur étroit.
    static let largeurNom: CGFloat = 92

    /// `ecrans` : cadres dans le repère d'AppKit (origine en bas à gauche).
    public init(_ ecrans: [CGRect]) {
        let tout = ecrans.reduce(CGRect.null) { $0.union($1) }
        guard !tout.isNull, tout.width > 0, tout.height > 0 else {
            (cases, taille) = ([], .zero)
            return
        }
        let plusLarge = ecrans.map(\.width).max() ?? tout.width
        let plusPetit = ecrans.map { max($0.width, $0.height) }.min() ?? plusLarge
        // Quatre moniteurs alignés, ou empilés, gardent des miniatures lisibles ; un portable aussi, à côté d'un écran très large.
        let echelle = min(480 / tout.width, 280 / tout.height, max(132 / plusLarge, 56 / plusPetit))
        let miniatures = ecrans.map { CGSize(width: ($0.width * echelle).rounded(), height: ($0.height * echelle).rounded()) }
        let tailles = miniatures.map {
            CGSize(width: max($0.width, Self.largeurNom) + 2 * Self.marge, height: $0.height + Self.legende + 2 * Self.marge)
        }
        // Chaque case part de sa place réelle, puis s'écarte de celles qui la précèdent : les noms demandent plus de place.
        let x = Self.ranger(
            debuts: ecrans.map { $0.minX - tout.minX }, fins: ecrans.map { $0.maxX - tout.minX },
            tailles: tailles.map(\.width), echelle: echelle
        )
        let y = Self.ranger(
            debuts: ecrans.map { tout.maxY - $0.maxY }, fins: ecrans.map { tout.maxY - $0.minY },
            tailles: tailles.map(\.height), echelle: echelle
        )
        cases = ecrans.indices.map {
            Case(rang: $0, cadre: CGRect(origin: CGPoint(x: x[$0], y: y[$0]), size: tailles[$0]), miniature: miniatures[$0])
        }.sorted { ($0.cadre.minX, $0.cadre.minY) < ($1.cadre.minX, $1.cadre.minY) }
        taille = CGSize(width: cases.map(\.cadre.maxX).max() ?? 0, height: cases.map(\.cadre.maxY).max() ?? 0)
    }

    private static func ranger(debuts: [CGFloat], fins: [CGFloat], tailles: [CGFloat], echelle: CGFloat) -> [CGFloat] {
        var places = [CGFloat](repeating: 0, count: debuts.count)
        for i in debuts.indices.sorted(by: { debuts[$0] < debuts[$1] }) {
            let precedents = debuts.indices.filter { $0 != i && fins[$0] <= debuts[i] }
            places[i] = precedents.map { places[$0] + tailles[$0] + ecart }.reduce((debuts[i] * echelle).rounded(), max)
        }
        return places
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
