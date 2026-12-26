import AppKit
import CapturesCoeur
import SwiftUI

/// Panneau transparent qui flotte au-dessus des fenêtres sans jamais activer l'app.
/// Il ne reçoit le clavier que si on le demande.
final class PanneauVerre: NSPanel {
    private let clavier: Bool
    /// Vrai pendant une saisie, dans un panneau qui ne prend pas le clavier d'habitude.
    private var saisie = false
    /// Reçoit le code de chaque touche ; renvoie vrai si elle est traitée.
    var touche: (UInt16) -> Bool = { _ in false }

    /// `tailleFixe` : le contenu garde cette taille quand la fenêtre change de cadre, ancré avec `ancrer`.
    /// Sans cela, SwiftUI anime aussi le changement de fenêtre, et le contenu part du mauvais endroit.
    init(contenu: some View, clavier: Bool = false, survol: Survol? = nil, tailleFixe: CGSize? = nil) {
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
        if let tailleFixe {
            contentView = Ancrage(vue, taille: tailleFixe, survol: survol)
        } else {
            vue.survol = survol
            contentView = vue
        }
    }

    /// Prend le clavier à la demande, pour une saisie. Une fois rendu, un clic ailleurs dans le panneau ne le reprend pas.
    func prendreClavier() {
        Journal.ecrire("DIAG prendre clavier, déjà clé=\(isKeyWindow)")
        guard !isKeyWindow else { return }
        saisie = true
        makeKey()
        if !isKeyWindow { makeKeyAndOrderFront(nil) }
        if !isKeyWindow { Journal.ecrire("clavier refusé par macOS") }
    }

    override func becomeKey() {
        super.becomeKey()
        Journal.ecrire("DIAG devient clé \(Int(frame.width))")
    }

    override func resignKey() {
        Journal.ecrire("DIAG perd la clé \(Int(frame.width))")
        super.resignKey()
        saisie = false
    }

    /// AppKit et SwiftUI peuvent garder un panneau fermé en mémoire : son contenu, lui, doit partir.
    override func close() {
        super.close()
        touche = { _ in false }
        // Après l'événement en cours, qui vient souvent d'un bouton du panneau.
        DispatchQueue.main.async { [self] in
            guard !isVisible, let vue = contentView as? VueHote else { return }
            vue.rootView = AnyView(EmptyView())
            vue.layoutSubtreeIfNeeded()
            contentView = nil
        }
    }

    /// Coin de la fenêtre où reste le contenu de taille fixe.
    func ancrer(_ coin: Coin) { (contentView as? Ancrage)?.coin = coin }

    /// `cadre` : celui du verre, sans le bord réservé à l'ombre.
    func placer(_ cadre: NSRect) {
        setFrame(cadre.insetBy(dx: -Mesures.ombre, dy: -Mesures.ombre), display: true)
    }

    override func sendEvent(_ evenement: NSEvent) {
        if [.leftMouseDown, .leftMouseUp, .keyDown].contains(evenement.type) {
            let cible = contentView?.superview?.hitTest(evenement.locationInWindow)
            Journal.ecrire("DIAG \(Int(frame.width))x\(Int(frame.height)) type \(evenement.type.rawValue) en \(evenement.locationInWindow) cle=\(isKeyWindow) cible=\(cible.map { String(describing: type(of: $0)) } ?? "rien") premier=\(firstResponder.map { String(describing: type(of: $0)) } ?? "rien")")
        }
        if evenement.type == .keyDown, touche(evenement.keyCode) { return }
        // Un champ déjà en saisie reçoit le clic par son éditeur de texte, sans passer par le champ lui-même.
        if evenement.type == .leftMouseDown, !isKeyWindow,
           contentView?.superview?.hitTest(evenement.locationInWindow) is NSText { prendreClavier() }
        super.sendEvent(evenement)
    }

    override var canBecomeKey: Bool { clavier || saisie }
    override var canBecomeMain: Bool { false }

    /// macOS ne dessine le vrai Liquid Glass que dans une fenêtre d'apparence active ;
    /// ailleurs, il le remplace par un simple flou. Ce panneau n'est jamais actif, donc on
    /// répond oui à la place d'AppKit. La méthode est privée : si Apple la retire, le verre
    /// redevient flou sans autre effet, et `PanneauVerreTests` le signale.
    @objc(_hasActiveAppearance)
    func aApparenceActive() -> Bool { true }
}

/// Tient une vue de taille fixe dans un coin. Une fenêtre plus petite n'en montre qu'une partie.
final class Ancrage: NSView {
    private let vue: NSView
    private let taille: CGSize
    private let survol: Survol?
    var coin = Coin.basDroite {
        didSet {
            guard coin != oldValue else { return }
            ranger()
            vue.layoutSubtreeIfNeeded()
        }
    }

    init(_ vue: NSView, taille: CGSize, survol: Survol?) {
        self.vue = vue
        self.taille = taille
        self.survol = survol
        super.init(frame: .zero)
        addSubview(vue)
        ranger()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Non utilisé") }

    override func resizeSubviews(withOldSize ancienne: NSSize) { ranger() }

    private func ranger() {
        vue.frame = CGRect(
            x: coin.estAGauche ? 0 : bounds.width - taille.width, y: coin.estEnHaut ? bounds.height - taille.height : 0,
            width: taille.width, height: taille.height
        )
    }

    /// Le survol suit la fenêtre, et non la vue, plus grande qu'elle.
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        survol?.suivre(self)
    }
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
