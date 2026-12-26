import AppKit
import SwiftUI

/// Bouton d'un message. Le message reste tant que le pointeur est dessus.
struct ActionMessage {
    let nom: String
    var duree = Duration.seconds(6)
    let faire: () -> Void
}

/// Court message à côté de la capsule : il confirme une action, et permet parfois de l'annuler.
@MainActor
final class MessageControleur {
    private let cadre: (CGSize) -> NSRect
    private let termine: () -> Void
    private var ouvert: (panneau: PanneauVerre, passage: Passage, taille: CGSize)?
    private var attente: Task<Void, Never>?
    var estOuvert: Bool { ouvert != nil }

    init(cadre: @escaping (CGSize) -> NSRect, termine: @escaping () -> Void) {
        self.cadre = cadre
        self.termine = termine
    }

    func dire(_ texte: String, annuler: (() -> Void)? = nil) {
        dire(texte, action: annuler.map { ActionMessage(nom: "Annuler", faire: $0) })
    }

    func dire(_ texte: String, action: ActionMessage?) {
        fermer()
        let passage = Passage()
        let vue = MessageVue(texte: texte, passage: passage, action: action.map { action in
            ActionMessage(nom: action.nom, duree: action.duree) { [weak self] in
                self?.fermer()
                action.faire()
            }
        })
        let marge = 2 * Mesures.ombre
        let mesure = NSHostingController(rootView: vue).sizeThatFits(in: CGSize(width: 600, height: 200))
        let taille = CGSize(width: mesure.width - marge, height: mesure.height - marge)
        let panneau = PanneauVerre(contenu: vue, survol: action.map { _ in
            Survol { [weak self] dessus in
                if dessus { self?.attente?.cancel() } else { self?.partir(apres: .seconds(3)) }
            }
        })
        ouvert = (panneau, passage, taille)
        panneau.placer(cadre(taille))
        panneau.orderFrontRegardless()
        annoncerVoiceOver(texte, depuis: panneau)
        partir(apres: action?.duree ?? .seconds(1.8))
    }

    private func partir(apres duree: Duration) {
        guard ouvert != nil else { return }
        attente?.cancel()
        attente = Task { [weak self] in
            try? await Task.sleep(for: duree)
            if !Task.isCancelled { self?.fermer() }
        }
    }

    func fermer() {
        attente?.cancel()
        guard let (panneau, passage, _) = ouvert else { return }
        ouvert = nil
        passage.quitter(.effacee, panneau: panneau, termine: termine)
    }

    func replacer(anime: Bool) {
        guard let ouvert else { return }
        let cible = cadre(ouvert.taille)
        guard anime, !Passage.sansMouvement else { return ouvert.panneau.placer(cible) }
        NSAnimationContext.runAnimationGroup { contexte in
            contexte.duration = 0.32
            contexte.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1)
            ouvert.panneau.animator().setFrame(cible.insetBy(dx: -Mesures.ombre, dy: -Mesures.ombre), display: true)
        }
    }
}

private struct MessageVue: View {
    let texte: String
    let passage: Passage
    let action: ActionMessage?
    @Environment(\.colorScheme) private var apparence

    var body: some View {
        HStack(spacing: 2) {
            Text(texte)
            if let action {
                Button(action: action.faire) { Text(action.nom).padding(.horizontal, 14) }
                    .foregroundStyle(.tint)
                    .buttonStyle(BoutonRond())
            }
        }
        .font(.system(size: 14, weight: .semibold))
        .padding(.leading, 20)
        .padding(.trailing, action == nil ? 20 : 8)
        .frame(height: 56)
        .fixedSize()
        .glassEffect(.teinte(apparence), in: .capsule)
        .passage(passage, capsule: .center, enHaut: false)
        .padding(Mesures.ombre)
    }
}
