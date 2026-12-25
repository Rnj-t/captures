/// Teinte du verre. Sa dose est limitée, pour garder le texte lisible.
public enum Teinte: String, CaseIterable, Sendable {
    case aucune, graphite, bleu, vert, violet, rose, orange

    public var nom: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }

    /// Rouge, vert, bleu, de 0 à 255.
    public var couleur: (rouge: Double, vert: Double, bleu: Double)? {
        switch self {
        case .aucune: nil
        case .graphite: (98, 108, 118)
        case .bleu: (40, 120, 245)
        case .vert: (36, 165, 98)
        case .violet: (135, 88, 238)
        case .rose: (232, 80, 140)
        case .orange: (240, 135, 35)
        }
    }

    public static func dose(sombre: Bool) -> Double { sombre ? 0.26 : 0.30 }
}
