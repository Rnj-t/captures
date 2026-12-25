import AppKit
import SwiftUI

/// Panneau transparent qui flotte au-dessus des fenêtres sans jamais prendre le focus.
final class PanneauVerre: NSPanel {
    init(contenu: some View) {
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
        contentView = vue
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    #if !VERRE_SYSTEME
    /// macOS ne dessine le vrai Liquid Glass que dans une fenêtre d'apparence active ;
    /// ailleurs, il le remplace par un simple flou. Ce panneau n'est jamais actif, donc on
    /// répond oui à la place d'AppKit. La méthode est privée : si Apple la retire, le verre
    /// redevient flou sans autre effet, et `PanneauVerreTests` le signale.
    @objc(_hasActiveAppearance)
    func aApparenceActive() -> Bool { true }
    #endif
}

/// Accepte le premier clic, même quand une autre app est active.
private final class VueHote: NSHostingView<AnyView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
