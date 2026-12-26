import CoreGraphics

/// Façon dont le bouton + se développe pour montrer Écran et Fenêtre. Se choisit dans les réglages.
public enum Deploiement: String, CaseIterable, Sendable {
    case pastilles, ligne, colonne

    public var nom: String {
        switch self {
        case .pastilles: "Pastilles"
        case .ligne: "En ligne"
        case .colonne: "En colonne"
        }
    }

    public var description: String {
        switch self {
        case .pastilles: "Deux pastilles se détachent du bouton. Convient à la plupart des bureaux."
        case .ligne: "Le bouton s'allonge sur le côté. À choisir si vos fenêtres descendent bas : il ne les couvre pas."
        case .colonne: "Le bouton s'étire en hauteur. À choisir si le Dock ou des icônes sont à côté du bouton."
        }
    }

    /// Vrai si c'est le bouton lui-même qui grandit. Les pastilles, elles, s'en détachent.
    public var agranditLeBouton: Bool { self != .pastilles }

    /// Taille du bouton développé. Celle des pastilles dépend de leur texte.
    public var taille: CGSize? {
        switch self {
        case .pastilles: nil
        case .ligne: CGSize(width: 189, height: 56)
        case .colonne: CGSize(width: 56, height: 177)
        }
    }

    /// Cadre des options, depuis le bouton + et vers l'intérieur de l'écran. Le + développé reste à sa place.
    public func cadre(taille: CGSize, bouton: CGRect, coin: Coin, ecart: CGFloat) -> CGRect {
        let x = coin.estAGauche ? bouton.minX : bouton.maxX - taille.width
        let y = switch (agranditLeBouton, coin.estEnHaut) {
        case (true, true): bouton.maxY - taille.height
        case (true, false): bouton.minY
        case (false, true): bouton.minY - ecart - taille.height
        case (false, false): bouton.maxY + ecart
        }
        return CGRect(origin: CGPoint(x: x, y: y), size: taille)
    }
}
