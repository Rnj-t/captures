import CoreGraphics

/// Coin de l'écran où se range la capsule. Coordonnées AppKit : l'origine est en bas à gauche.
public enum Coin: String, CaseIterable, Sendable {
    case hautGauche, hautDroite, basGauche, basDroite

    public var estEnHaut: Bool { self == .hautGauche || self == .hautDroite }
    public var estAGauche: Bool { self == .hautGauche || self == .basGauche }

    public static func plusProche(de point: CGPoint, dans zone: CGRect) -> Coin {
        switch (point.y >= zone.midY, point.x < zone.midX) {
        case (true, true): .hautGauche
        case (true, false): .hautDroite
        case (false, true): .basGauche
        case (false, false): .basDroite
        }
    }

    /// Cadre d'un élément rangé dans ce coin.
    public func cadre(taille: CGSize, dans zone: CGRect, marge: CGFloat) -> CGRect {
        CGRect(
            x: estAGauche ? zone.minX + marge : zone.maxX - marge - taille.width,
            y: estEnHaut ? zone.maxY - marge - taille.height : zone.minY + marge,
            width: taille.width,
            height: taille.height
        )
    }

    /// Cadre du plateau : aligné sur la capsule, ouvert vers l'intérieur de l'écran,
    /// et raccourci s'il ne tient pas.
    public func cadrePlateau(
        taille: CGSize, capsule: CGRect, dans zone: CGRect, ecart: CGFloat, marge: CGFloat
    ) -> CGRect {
        let place = estEnHaut
            ? capsule.minY - ecart - zone.minY - marge
            : zone.maxY - marge - capsule.maxY - ecart
        let hauteur = max(0, min(taille.height, place))
        return CGRect(
            x: estAGauche ? capsule.minX : capsule.maxX - taille.width,
            y: estEnHaut ? capsule.minY - ecart - hauteur : capsule.maxY + ecart,
            width: taille.width,
            height: hauteur
        )
    }

    /// Cadre du bouton +, du côté de la capsule tourné vers l'intérieur de l'écran.
    public func cadreBouton(largeur: CGFloat, capsule: CGRect) -> CGRect {
        CGRect(x: estAGauche ? capsule.maxX - largeur : capsule.minX, y: capsule.minY, width: largeur, height: capsule.height)
    }

    /// Cadre d'un message : à côté de la capsule, vers l'intérieur de l'écran.
    public func cadreMessage(taille: CGSize, capsule: CGRect, ecart: CGFloat) -> CGRect {
        CGRect(
            x: estAGauche ? capsule.maxX + ecart : capsule.minX - ecart - taille.width,
            y: capsule.midY - taille.height / 2,
            width: taille.width,
            height: taille.height
        )
    }
}
