import AppKit
import SwiftUI

/// Icône d'AirDrop fournie par macOS, sans modification. Elle ne désigne qu'AirDrop.
struct IconeAirDrop: View {
    let cote: CGFloat
    /// Lue une seule fois : le plateau la montre sur plusieurs vignettes.
    private static let image = NSSharingService(named: .sendViaAirDrop)?.image

    var body: some View {
        if let image = Self.image {
            Image(nsImage: image).resizable().scaledToFit().frame(width: cote, height: cote).accessibilityHidden(true)
        }
    }
}

/// Propose de recevoir les images de l'iPhone, une seule fois, au premier lancement.
@MainActor
final class ActivationControleur {
    private let reception: Reception
    private let suite: () -> Void
    private var panneau: PanneauVerre?
    var estOuvert: Bool { panneau != nil }

    /// `suite` est appelée après la réponse, ou tout de suite si la question a déjà été posée.
    init(reception: Reception, suite: @escaping () -> Void) {
        self.reception = reception
        self.suite = suite
    }

    /// `dejaUtilisee` : l'app a déjà servi. La réception s'active alors dans les réglages.
    func ouvrir(dejaUtilisee: Bool) {
        let reglages = UserDefaults.standard
        guard !dejaUtilisee, !reception.active, !reglages.bool(forKey: "airdropProposee") else { return suite() }
        reglages.set(true, forKey: "airdropProposee")
        let vue = ActivationVue(
            activer: { [weak self] in self?.repondre(true) }, plusTard: { [weak self] in self?.repondre(false) }
        )
        let nouveau = PanneauVerre(contenu: vue, clavier: true)
        panneau = nouveau
        if let zone = (nouveau.screen ?? NSScreen.main)?.visibleFrame {
            let taille = NSHostingController(rootView: vue).sizeThatFits(in: CGSize(width: 460, height: 900))
            nouveau.setFrame(NSRect(
                x: (zone.midX - taille.width / 2).rounded(), y: (zone.midY - taille.height / 2).rounded(),
                width: taille.width, height: taille.height
            ), display: true)
        }
        nouveau.makeKeyAndOrderFront(nil)
    }

    private func repondre(_ oui: Bool) {
        guard let panneau else { return }
        // Fermé d'abord : il cacherait la question de macOS.
        panneau.close()
        self.panneau = nil
        Task {
            if oui { await reception.activer() }
            suite()
        }
    }
}

private struct ActivationVue: View {
    let activer: () -> Void
    let plusTard: () -> Void

    @Environment(\.colorScheme) private var apparence

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            IconeAirDrop(cote: 64)
            Text("Recevez les images de votre iPhone")
                .font(.system(size: 26, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 22)
            Text("Envoyez-les par AirDrop : elles rejoignent vos captures dès leur arrivée sur ce Mac.")
                .foregroundStyle(.secondary)
                .padding(.top, 10)
            Text("macOS vous demandera l'accès au dossier **Téléchargements**. Seules les images reçues par AirDrop y sont prises.")
                .font(.system(size: 14))
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 20))
                .padding(.top, 18)
            VStack(spacing: 8) {
                bouton("Activer la réception", action: activer)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                bouton("Plus tard", action: plusTard)
                    .buttonStyle(.bordered)
                    .keyboardShortcut(.cancelAction)
            }
            .controlSize(.extraLarge)
            .buttonBorderShape(.capsule)
            .padding(.top, 24)
        }
        .font(.system(size: 15))
        .lineSpacing(3)
        .fixedSize(horizontal: false, vertical: true)
        .padding(30)
        .frame(width: 380)
        .glassEffect(.teinte(apparence), in: .rect(cornerRadius: 36))
        .padding(Mesures.ombre)
    }

    private func bouton(_ titre: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(titre).font(.system(size: 15, weight: .semibold)).frame(maxWidth: .infinity)
        }
    }
}
