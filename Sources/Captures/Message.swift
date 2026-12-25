import AppKit
import SwiftUI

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
        fermer()
        let passage = Passage()
        let vue = MessageVue(texte: texte, passage: passage, annuler: annuler.map { action in
            { [weak self] in
                self?.fermer()
                action()
            }
        })
        let marge = 2 * Mesures.ombre
        let mesure = NSHostingController(rootView: vue).sizeThatFits(in: CGSize(width: 600, height: 200))
        let taille = CGSize(width: mesure.width - marge, height: mesure.height - marge)
        let panneau = PanneauVerre(contenu: vue)
        ouvert = (panneau, passage, taille)
        panneau.placer(cadre(taille))
        panneau.orderFrontRegardless()
        annoncerVoiceOver(texte, depuis: panneau)
        attente = Task { [weak self] in
            try? await Task.sleep(for: annuler == nil ? .seconds(1.8) : .seconds(6))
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
    let annuler: (() -> Void)?
    @Environment(\.colorScheme) private var apparence

    var body: some View {
        HStack(spacing: 2) {
            Text(texte)
            if let annuler {
                Button(action: annuler) { Text("Annuler").padding(.horizontal, 14) }
                    .foregroundStyle(.tint)
                    .buttonStyle(BoutonRond())
            }
        }
        .font(.system(size: 14, weight: .semibold))
        .padding(.leading, 20)
        .padding(.trailing, annuler == nil ? 20 : 8)
        .frame(height: 56)
        .fixedSize()
        .glassEffect(.teinte(apparence), in: .capsule)
        .passage(passage, capsule: .center, enHaut: false)
        .padding(Mesures.ombre)
    }
}
