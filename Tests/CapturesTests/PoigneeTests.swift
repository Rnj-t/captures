import AppKit
@testable import Captures
import Testing

@MainActor
struct PoigneeTests {
    private func vue(_ survoler: @escaping (Bool) -> Void = { _ in }) -> VuePoignee {
        VuePoignee(PoigneeImage(url: URL(filePath: "/essai.png"), apercu: nil, nom: "Essai", ouvrir: {}, survoler: survoler))
    }

    /// Recréer la zone suivie pendant que l'image bouge fait croire à macOS que le pointeur est sorti : les boutons clignotent.
    @Test func gardeLaMemeZoneDeSuivi() throws {
        let vue = vue()
        let zone = try #require(vue.trackingAreas.first)
        vue.setFrameSize(NSSize(width: 173, height: 130))
        vue.updateTrackingAreas()
        vue.updateTrackingAreas()
        #expect(vue.trackingAreas.count == 1)
        #expect(vue.trackingAreas.first === zone)
    }

    @Test func signaleChaqueChangementUneSeuleFois() throws {
        var recus: [Bool] = []
        let vue = vue { recus.append($0) }
        let evenement = try #require(NSEvent.enterExitEvent(
            with: .mouseEntered, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
            context: nil, eventNumber: 0, trackingNumber: 0, userData: nil
        ))
        vue.mouseEntered(with: evenement)
        vue.mouseEntered(with: evenement)
        vue.mouseExited(with: evenement)
        vue.mouseExited(with: evenement)
        #expect(recus == [true, false])
    }
}
