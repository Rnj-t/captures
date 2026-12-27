import AppKit
import CapturesCoeur
import SwiftUI

/// Carte au-dessus de la capsule, quand macOS a retiré l'accès à l'écran. Elle ne s'ouvre qu'à la demande
/// d'une capture, ne prend jamais le focus, et reste ouverte pendant le passage par les réglages.
@MainActor
final class AccesCoupeControleur {
    private let autorisation: Autorisation
    private let coin: () -> Coin
    private let cadres: (CGSize) -> (carte: NSRect, etendu: NSRect)
    private let termine: () -> Void
    private var ouverte: (panneau: PanneauVerre, passage: Passage)?
    private var finition: Task<Void, Never>?
    /// Faux tant que l'animation d'arrivée a besoin de toute la place.
    private var deployee = false
    var estOuverte: Bool { ouverte != nil }

    init(
        autorisation: Autorisation, coin: @escaping () -> Coin,
        cadres: @escaping (CGSize) -> (carte: NSRect, etendu: NSRect), termine: @escaping () -> Void
    ) {
        self.autorisation = autorisation
        self.coin = coin
        self.cadres = cadres
        self.termine = termine
    }

    func ouvrir() {
        guard !estOuverte else { return }
        autorisation.reprendreExplication()
        let passage = Passage()
        let panneau = PanneauVerre(contenu: vue(passage))
        ouverte = (panneau, passage)
        deployee = false
        replacer()
        panneau.orderFrontRegardless()
        finition = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Passage.Etape.visible.duree + 0.1))
            guard !Task.isCancelled, let self else { return }
            deployee = true
            replacer()
        }
        annoncerVoiceOver("La capture n'est plus autorisée", depuis: panneau)
    }

    func fermer() {
        guard let (panneau, passage) = ouverte else { return }
        panneau.placer(cadres(taille(passage)).etendu)
        ouverte = nil
        finition?.cancel()
        passage.quitter(.rangee, panneau: panneau, termine: termine)
    }

    func replacer() {
        guard let (panneau, passage) = ouverte else { return }
        let cadres = cadres(taille(passage))
        panneau.placer(deployee ? cadres.carte : cadres.etendu)
    }

    private func retablir() {
        autorisation.demander()
        guard let panneau = ouverte?.panneau else { return } // Accès rendu aussitôt : la carte s'est fermée.
        replacer() // Le texte a changé, et la hauteur avec lui.
        annoncerVoiceOver("Activez Captures dans la liste", depuis: panneau)
    }

    private func vue(_ passage: Passage) -> AccesCoupeVue {
        AccesCoupeVue(
            autorisation: autorisation, coin: coin(), passage: passage,
            retablir: { [weak self] in self?.retablir() },
            rouvrir: { [weak self] in self?.autorisation.rouvrir() },
            fermer: { [weak self] in self?.fermer() }
        )
    }

    private func taille(_ passage: Passage) -> CGSize {
        let mesure = NSHostingController(rootView: vue(passage).carte).sizeThatFits(in: CGSize(width: 340, height: 900))
        return CGSize(width: 340, height: mesure.height.rounded(.up))
    }
}

private struct AccesCoupeVue: View {
    let autorisation: Autorisation
    let coin: Coin
    let passage: Passage
    let retablir: () -> Void
    let rouvrir: () -> Void
    let fermer: () -> Void
    @Environment(\.colorScheme) private var apparence

    var body: some View {
        carte
            .glassEffect(.teinte(apparence), in: .rect(cornerRadius: 30))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Accès à l'écran")
            .passage(passage, capsule: UnitPoint(x: coin.estAGauche ? 0.2 : 0.8, y: coin.estEnHaut ? -0.2 : 1.2), enHaut: coin.estEnHaut)
            .padding(Mesures.ombre)
            // Pendant les animations, la fenêtre va jusqu'à la capsule : la carte reste du côté opposé.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Alignment(
                horizontal: coin.estAGauche ? .leading : .trailing, vertical: coin.estEnHaut ? .bottom : .top
            ))
    }

    var carte: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(autorisation.reglagesOuverts ? "Activez Captures dans la liste" : "La capture n'est plus autorisée")
                .font(.system(size: 18, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            Text(autorisation.reglagesOuverts
                ? "Si l'app reste bloquée après votre accord, rouvrez-la : macOS ne l'applique parfois qu'à ce moment."
                : "macOS a retiré l'accès à l'écran. Vos captures déjà enregistrées restent disponibles.")
                .font(.system(size: 14))
                .lineSpacing(3)
                .foregroundStyle(.secondary)
                .padding(.top, 8)
            HStack(spacing: 8) {
                if autorisation.reglagesOuverts {
                    bouton("Rouvrir Captures", accent: true, action: rouvrir)
                } else {
                    bouton("Rétablir l'accès", accent: true, action: retablir)
                }
                bouton("Fermer", accent: false, action: fermer).fixedSize()
            }
            .padding(.top, 18)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 22)
        .padding(.top, 22)
        .padding(.bottom, 18)
        .frame(width: 340)
    }

    private func bouton(_ titre: String, accent: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(titre)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(accent ? Color.white : Color.primary)
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(accent ? Color.accentColor : Color.primary.opacity(0.09), in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}
