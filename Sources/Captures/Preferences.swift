import AppKit
import CapturesCoeur
import Observation
import SwiftUI

enum Apparence: String, CaseIterable {
    case auto, clair, sombre

    var nom: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }

    @MainActor func appliquer() {
        NSApplication.shared.appearance = switch self {
        case .auto: nil // Suit le Mac.
        case .clair: NSAppearance(named: .aqua)
        case .sombre: NSAppearance(named: .darkAqua)
        }
    }
}

/// Choix faits dans les réglages, conservés d'un lancement à l'autre.
/// Une seule instance : la teinte concerne tous les éléments en verre.
@MainActor
@Observable
final class Preferences {
    static let partagees = Preferences()

    var copieAutomatique: Bool { didSet { UserDefaults.standard.set(copieAutomatique, forKey: "copieAutomatique") } }
    /// Disposition du bouton +.
    var deploiement: Deploiement { didSet { UserDefaults.standard.set(deploiement.rawValue, forKey: "deploiement") } }
    var teinte: Teinte { didSet { UserDefaults.standard.set(teinte.rawValue, forKey: "teinte") } }
    var apparence: Apparence {
        didSet {
            UserDefaults.standard.set(apparence.rawValue, forKey: "apparence")
            apparence.appliquer()
        }
    }
    var raccourci: Combinaison {
        didSet {
            UserDefaults.standard.set(raccourci.code, forKey: "raccourciTouche")
            UserDefaults.standard.set(raccourci.modificateurs, forKey: "raccourciModificateurs")
            UserDefaults.standard.set(raccourci.nom, forKey: "raccourciNom")
        }
    }

    private init() {
        let reglages = UserDefaults.standard
        copieAutomatique = reglages.bool(forKey: "copieAutomatique")
        deploiement = reglages.string(forKey: "deploiement").flatMap(Deploiement.init) ?? .pastilles
        teinte = reglages.string(forKey: "teinte").flatMap(Teinte.init) ?? .aucune
        apparence = reglages.string(forKey: "apparence").flatMap(Apparence.init) ?? .auto
        let garde = reglages.string(forKey: "raccourciNom").map {
            Combinaison(
                code: reglages.integer(forKey: "raccourciTouche"),
                modificateurs: reglages.integer(forKey: "raccourciModificateurs"), nom: $0
            )
        }
        raccourci = garde.flatMap { $0.refus == nil ? $0 : nil } ?? .depart
    }
}

extension Glass {
    /// Verre standard d'Apple, avec la teinte choisie.
    @MainActor static func teinte(_ apparence: ColorScheme) -> Glass {
        guard let couleur = Preferences.partagees.teinte.couleur else { return .regular }
        return .regular.tint(
            Color(red: couleur.rouge / 255, green: couleur.vert / 255, blue: couleur.bleu / 255)
                .opacity(Teinte.dose(sombre: apparence == .dark))
        )
    }
}
