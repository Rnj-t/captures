import CoreGraphics
import Foundation

/// Fenêtre visible d'une autre app, en points, dans le repère d'AppKit (origine en bas à gauche).
public struct Fenetre: Equatable, Sendable {
    public let numero: CGWindowID
    public let cadre: CGRect

    public init(numero: CGWindowID, cadre: CGRect) {
        self.numero = numero
        self.cadre = cadre
    }

    /// Lit la liste de macOS, de l'avant vers l'arrière.
    /// `hauteur` : celle de l'écran principal, dont le haut sert d'origine à macOS.
    /// Écarte les fenêtres de l'app, le bureau, le Dock, la barre des menus et les fenêtres invisibles ou minuscules.
    public static func lire(_ liste: [[String: Any]], sauf app: Int32, hauteur: CGFloat) -> [Fenetre] {
        liste.compactMap { infos in
            guard let numero = infos[kCGWindowNumber as String] as? NSNumber,
                  let niveau = infos[kCGWindowLayer as String] as? NSNumber, (0..<20).contains(niveau.intValue),
                  let proprietaire = infos[kCGWindowOwnerPID as String] as? NSNumber, proprietaire.int32Value != app,
                  (infos[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1 > 0,
                  let bornes = infos[kCGWindowBounds as String] as? NSDictionary,
                  let cadre = CGRect(dictionaryRepresentation: bornes as CFDictionary),
                  cadre.width >= 40, cadre.height >= 40 else { return nil }
            return Fenetre(numero: numero.uint32Value, cadre: CGRect(
                x: cadre.minX, y: hauteur - cadre.maxY, width: cadre.width, height: cadre.height
            ))
        }
    }

    /// La fenêtre la plus en avant sous ce point.
    public static func sous(_ point: CGPoint, parmi fenetres: [Fenetre]) -> Fenetre? {
        fenetres.first { $0.cadre.contains(point) }
    }
}
