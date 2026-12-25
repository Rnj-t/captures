import AppKit
import SwiftUI

/// Panneau transparent qui flotte au-dessus des fenêtres sans jamais activer l'app.
/// Il ne reçoit le clavier que si on le demande.
final class PanneauVerre: NSPanel {
    private let clavier: Bool

    init(contenu: some View, clavier: Bool = false, survol: Survol? = nil) {
        self.clavier = clavier
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: true
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false // Le verre dessine sa propre ombre.
        level = .floating
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        let vue = VueHote(rootView: AnyView(contenu))
        vue.sizingOptions = []
        vue.survol = survol
        contentView = vue
    }

    /// `cadre` : celui du verre, sans le bord réservé à l'ombre.
    func placer(_ cadre: NSRect) {
        setFrame(cadre.insetBy(dx: -Mesures.ombre, dy: -Mesures.ombre), display: true)
    }

    override var canBecomeKey: Bool { clavier }
    override var canBecomeMain: Bool { false }

    /// macOS ne dessine le vrai Liquid Glass que dans une fenêtre d'apparence active ;
    /// ailleurs, il le remplace par un simple flou. Ce panneau n'est jamais actif, donc on
    /// répond oui à la place d'AppKit. La méthode est privée : si Apple la retire, le verre
    /// redevient flou sans autre effet, et `PanneauVerreTests` le signale.
    @objc(_hasActiveAppearance)
    func aApparenceActive() -> Bool { true }
}

/// Accepte le premier clic, même quand une autre app est active.
private final class VueHote: NSHostingView<AnyView> {
    var survol: Survol?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        survol?.suivre(self)
    }
}
