import AppKit

/// Signale l'arrivée et le départ du pointeur, même quand une autre app est active.
/// La marge réservée à l'ombre ne compte pas : un bouton voisin reste accessible.
@MainActor
final class Survol: NSResponder {
    private let action: (Bool) -> Void
    private var aire: NSTrackingArea?

    init(_ action: @escaping (Bool) -> Void) {
        self.action = action
        super.init()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Non utilisé") }

    func suivre(_ vue: NSView) {
        if let aire { vue.removeTrackingArea(aire) }
        let nouvelle = NSTrackingArea(
            rect: vue.bounds.insetBy(dx: Mesures.ombre, dy: Mesures.ombre),
            options: [.mouseEnteredAndExited, .activeAlways], owner: self
        )
        vue.addTrackingArea(nouvelle)
        aire = nouvelle
    }

    override func mouseEntered(with event: NSEvent) { action(true) }
    override func mouseExited(with event: NSEvent) { action(false) }
}
