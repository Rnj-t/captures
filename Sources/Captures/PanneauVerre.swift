import AppKit
import SwiftUI

/// Panneau transparent qui flotte au-dessus des fenêtres sans jamais activer l'app.
/// Il ne reçoit le clavier que si on le demande.
final class PanneauVerre: NSPanel {
    private var clavier: Bool
    /// Reçoit le code de chaque touche ; renvoie vrai si elle est traitée.
    var touche: (UInt16) -> Bool = { _ in false }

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

    /// Prend le clavier à la demande, pour une saisie. Un clic ailleurs dans le panneau ne le reprend pas.
    func prendreClavier() {
        clavier = true
        becomesKeyOnlyIfNeeded = true
        makeKey()
    }

    /// `cadre` : celui du verre, sans le bord réservé à l'ombre.
    func placer(_ cadre: NSRect) {
        setFrame(cadre.insetBy(dx: -Mesures.ombre, dy: -Mesures.ombre), display: true)
    }

    override func sendEvent(_ evenement: NSEvent) {
        if evenement.type == .keyDown, touche(evenement.keyCode) { return }
        super.sendEvent(evenement)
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
