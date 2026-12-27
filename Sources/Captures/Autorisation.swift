import AppKit
import Observation
import SwiftUI

/// Accord de macOS pour lire l'écran.
@MainActor
@Observable
final class Autorisation {
    private(set) var accordee = Autorisation.lire()
    /// Vrai une fois les réglages ouverts. macOS peut n'appliquer l'accord qu'à la réouverture de l'app :
    /// une réponse négative ne prouve alors plus rien, et on propose de rouvrir.
    private(set) var reglagesOuverts = false
    /// L'app a déjà eu l'accès : s'il manque, c'est qu'il a été retiré.
    private var dejaAccordee = UserDefaults.standard.bool(forKey: "autorisationAccordee")
    var estCoupee: Bool { !accordee && dejaAccordee }
    /// macOS a refusé une capture alors qu'il dit l'accès accordé : sa réponse n'est plus à jour dans ce processus.
    /// Elle le redevient à la réouverture de l'app.
    @ObservationIgnored private var refusee = false
    /// Appelé quand l'accès est rendu. Faux si une capture part aussitôt : un message la gênerait.
    @ObservationIgnored var retablie: (_ annoncer: Bool) -> Void = { _ in }

    init() {
        noter()
        // Au retour des réglages, une autre app devient active : pas besoin de minuteur.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.verifier() }
        }
    }

    /// L'explication ne s'ouvre d'elle-même qu'une fois ; ensuite, c'est le bouton de capture qui l'ouvre.
    var dejaExpliquee: Bool {
        get { UserDefaults.standard.bool(forKey: "autorisationExpliquee") }
        set { UserDefaults.standard.set(newValue, forKey: "autorisationExpliquee") }
    }

    func verifier(annoncer: Bool = true) {
        let lue = Self.lire()
        if !lue { refusee = false }
        let nouvelle = lue && !refusee
        guard nouvelle != accordee else { return }
        accordee = nouvelle
        noter()
        if nouvelle { retablie(annoncer) }
    }

    /// macOS vient de refuser une capture.
    func refuser() {
        refusee = true
        verifier()
    }

    /// Retient l'état d'un lancement à l'autre : l'accès peut être rendu pendant que l'app est fermée.
    private func noter() {
        if accordee {
            dejaAccordee = true
            UserDefaults.standard.set(true, forKey: "autorisationAccordee")
        } else if dejaAccordee {
            UserDefaults.standard.set(true, forKey: "accesCoupe")
        }
    }

    /// Vrai une seule fois après une coupure, quand l'accès est revenu.
    func confirmerRetour() -> Bool {
        guard accordee, UserDefaults.standard.bool(forKey: "accesCoupe") else { return false }
        UserDefaults.standard.removeObject(forKey: "accesCoupe")
        return true
    }

    /// La carte repart du début à chaque ouverture, pour toujours proposer les réglages.
    func reprendreExplication() { reglagesOuverts = false }

    /// `-essaiSansAutorisation YES` montre l'explication sur un Mac déjà autorisé, pour les essais.
    private static func lire() -> Bool {
        !UserDefaults.standard.bool(forKey: "essaiSansAutorisation") && CGPreflightScreenCaptureAccess()
    }

    func demander() {
        let dejaDemandee = UserDefaults.standard.bool(forKey: "autorisationDemandee")
        UserDefaults.standard.set(true, forKey: "autorisationDemandee")
        reglagesOuverts = true
        // Ajoute l'app à la liste des réglages. La première fois, macOS affiche aussi sa propre demande,
        // qui mène aux réglages ; ensuite, il ne montre plus rien.
        if CGRequestScreenCaptureAccess() { return verifier() }
        if dejaDemandee || estCoupee, let page = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
        ) { NSWorkspace.shared.open(page) }
    }

    /// Quitte l'app et la relance, pour que macOS lui applique l'accord.
    func rouvrir() {
        let relance = Process()
        relance.executableURL = URL(filePath: "/bin/sh")
        relance.arguments = [
            "-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; open \"$2\"", "rouvrir",
            String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath,
        ]
        do {
            try relance.run()
            NSApplication.shared.terminate(nil)
        } catch {
            Journal.ecrire("réouverture : \(error.localizedDescription)")
        }
    }
}

/// Fenêtre qui explique l'autorisation tant que l'app ne l'a jamais eue. Ensuite, `AccesCoupeControleur` prend le relais.
@MainActor
final class AutorisationControleur {
    private let autorisation: Autorisation
    private var panneau: PanneauVerre?
    var estOuvert: Bool { panneau != nil }

    init(autorisation: Autorisation) {
        self.autorisation = autorisation
    }

    func ouvrirAuPremierLancement() {
        guard !autorisation.accordee, !autorisation.estCoupee, !autorisation.dejaExpliquee else { return }
        ouvrir()
    }

    func ouvrir() {
        autorisation.dejaExpliquee = true
        if let panneau { return panneau.makeKeyAndOrderFront(nil) }
        let nouveau = PanneauVerre(contenu: vue, clavier: true)
        panneau = nouveau
        dimensionner()
        nouveau.makeKeyAndOrderFront(nil)
    }

    private var vue: AutorisationVue {
        AutorisationVue(
            autorisation: autorisation,
            ouvrirReglages: { [weak self] in
                self?.autorisation.demander()
                self?.dimensionner()
            },
            rouvrir: { [weak self] in self?.autorisation.rouvrir() },
            fermer: { [weak self] in self?.fermer() }
        )
    }

    func fermer() {
        panneau?.close()
        panneau = nil
    }

    /// Le texte change après l'ouverture des réglages : la fenêtre suit sa hauteur et reste centrée.
    private func dimensionner() {
        guard let panneau, let ecran = panneau.screen ?? NSScreen.main else { return }
        let taille = NSHostingController(rootView: vue).sizeThatFits(in: CGSize(width: 460, height: 900))
        let zone = ecran.visibleFrame
        panneau.setFrame(NSRect(
            x: (zone.midX - taille.width / 2).rounded(), y: (zone.midY - taille.height / 2).rounded(),
            width: taille.width, height: taille.height
        ), display: true)
    }
}

struct AutorisationVue: View {
    let autorisation: Autorisation
    let ouvrirReglages: () -> Void
    let rouvrir: () -> Void
    let fermer: () -> Void

    @Environment(\.colorScheme) private var apparence

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Image(systemName: "plus.viewfinder")
                .font(.system(size: 26, weight: .medium))
                .frame(width: 64, height: 64)
                .background(.quaternary, in: .circle)
                .accessibilityHidden(true)
            Text(autorisation.reglagesOuverts ? "Activez Captures dans la liste" : "Autorisez la capture d'écran")
                .font(.system(size: 26, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 22)
            Text(autorisation.reglagesOuverts
                ? "Si l'app reste bloquée après votre accord, rouvrez-la : macOS ne l'applique parfois qu'à ce moment."
                : "macOS demande votre accord avant qu'une app lise l'écran. L'image est prise seulement quand vous le demandez, puis enregistrée dans votre dossier de captures.")
                .foregroundStyle(.secondary)
                .padding(.top, 10)
            Text("Réglages Système, Confidentialité et sécurité, **Enregistrement de l'écran et des sons du système**")
                .font(.system(size: 14))
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 20))
                .padding(.top, 18)
            VStack(spacing: 8) {
                if autorisation.reglagesOuverts {
                    bouton("Rouvrir Captures", action: rouvrir)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                    bouton("Ouvrir les réglages", action: ouvrirReglages)
                        .buttonStyle(.bordered)
                } else {
                    bouton("Ouvrir les réglages", action: ouvrirReglages)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                }
                bouton("Plus tard", action: fermer)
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
