import AppKit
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

    @Test func neVolePasLeFocus() {
        let panneau = PanneauVerre(contenu: Text("Essai"))
        #expect(!panneau.canBecomeKey)
        #expect(!panneau.canBecomeMain)
        #expect(panneau.styleMask.contains(.nonactivatingPanel))
    }
}
