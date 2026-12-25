import CoreGraphics

/// Dimensions de la capsule selon ce qu'elle montre, en points. Reprend la maquette.
public struct Gabarit: Equatable, Sendable {
    public static let ecart: CGFloat = 10

    public var hauteur: CGFloat
    /// Largeur du bouton de capture, nulle au repos.
    public var bouton: CGFloat
    /// Largeur de la capsule elle-même, sans le bouton de capture.
    public var capsule: CGFloat

    /// Le plus grand gabarit : la fenêtre le prend pendant les animations.
    public static let entier = Gabarit(nombre: 1, reduite: false)

    public init(nombre: Int, reduite: Bool) {
        hauteur = reduite ? 32 : 56
        bouton = reduite ? 0 : 56
        capsule = switch (nombre, reduite) {
        case (0, _): hauteur // Sans capture, un rond.
        case (100..., true): 78
        case (_, true): 64
        case (_, false): 142
        }
    }

    public var taille: CGSize {
        CGSize(width: bouton > 0 ? bouton + Self.ecart + capsule : capsule, height: hauteur)
    }
}
