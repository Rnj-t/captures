import AppKit
import CapturesCoeur
@testable import Captures
import SwiftUI
import Testing

@MainActor
struct PanneauVerreTests {
    /// Échoue si Apple retire la méthode privée dont dépend le verre net.
    @Test func appKitDemandeToujoursLApparenceActive() {
        #expect(NSWindow.instancesRespond(to: NSSelectorFromString("_hasActiveAppearance")))
    }

    @Test func recoitLeClavierSurDemande() {
        let panneau = PanneauVerre(contenu: Text("Essai"), clavier: true)
        #expect(panneau.canBecomeKey)
        #expect(!panneau.canBecomeMain)
    }

    /// Agrandir la fenêtre ne doit ni redimensionner le contenu, ni le déplacer à l'écran.
    @Test(arguments: Coin.allCases)
    func garderLeContenuDansSonCoin(coin: Coin) throws {
        let taille = CGSize(width: 256, height: 104), zone = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let panneau = PanneauVerre(contenu: Text("Essai"), tailleFixe: taille)
        panneau.ancrer(coin)
        func contenu(_ fenetre: CGSize) throws -> CGRect {
            panneau.setFrame(coin.cadre(taille: fenetre, dans: zone, marge: 20), display: true)
            let vue = try #require(panneau.contentView?.subviews.first)
            return panneau.convertToScreen(vue.convert(vue.bounds, to: nil))
        }
        let attendu = coin.cadre(taille: taille, dans: zone, marge: 20)
        #expect(try contenu(CGSize(width: 112, height: 80)) == attendu)
        #expect(try contenu(taille) == attendu)
        #expect(try contenu(CGSize(width: 80, height: 80)) == attendu)
    }

    @Test func neVolePasLeFocus() {
        let panneau = PanneauVerre(contenu: Text("Essai"))
        #expect(!panneau.canBecomeKey)
        #expect(!panneau.canBecomeMain)
        #expect(panneau.styleMask.contains(.nonactivatingPanel))
    }
}
