import AppKit
import Observation
import ServiceManagement
import SwiftUI

/// Ouverture de l'app à la connexion. macOS garde ce choix, l'app ne fait que le lire.
@MainActor
@Observable
final class Connexion {
    private(set) var active = false
    /// L'utilisateur doit encore accepter dans Réglages Système.
    private(set) var aApprouver = false
    private(set) var echec = false

    func relire() {
        let etat = SMAppService.mainApp.status
        active = etat == .enabled || etat == .requiresApproval
        aApprouver = etat == .requiresApproval
    }

    func changer(_ voulue: Bool) {
        do {
            if voulue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            echec = false
        } catch {
            echec = true
            let detail = error as NSError
            Journal.ecrire("ouverture à la connexion : \(detail.domain) \(detail.code)")
        }
        relire()
        if aApprouver { echec = false }
    }
}

/// Fenêtre des réglages. C'est la seule de l'app à prendre le focus, parce qu'on l'a demandée.
@MainActor
final class ReglagesControleur: NSObject, NSWindowDelegate {
    private let miseAJour: MiseAJour
    private let connexion = Connexion()
    private(set) var fenetre: NSWindow?

    init(miseAJour: MiseAJour) {
        self.miseAJour = miseAJour
    }

    func ouvrir() {
        connexion.relire()
        if fenetre == nil {
            let nouvelle = FenetreReglages(contentViewController: NSHostingController(
                rootView: ReglagesVue(miseAJour: miseAJour, connexion: connexion)
            ))
            nouvelle.title = "Réglages de Captures"
            nouvelle.styleMask = [.titled, .closable]
            nouvelle.isReleasedWhenClosed = false
            nouvelle.collectionBehavior = [.moveToActiveSpace]
            nouvelle.delegate = self
            nouvelle.center()
            fenetre = nouvelle
        }
        NSApplication.shared.activate()
        fenetre?.makeKeyAndOrderFront(nil)
    }

    /// L'accord a pu être donné entre-temps dans Réglages Système.
    func windowDidBecomeKey(_ notification: Notification) { connexion.relire() }

    /// Fermée, la fenêtre n'occupe plus de mémoire.
    func windowWillClose(_ notification: Notification) { fenetre = nil }
}

/// L'app n'a pas de barre de menus : ⌘W est traité ici.
private final class FenetreReglages: NSWindow {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
           event.charactersIgnoringModifiers == "w" {
            performClose(nil)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

private struct ReglagesVue: View {
    let miseAJour: MiseAJour
    let connexion: Connexion

    var body: some View {
        Form {
            Section("Général") {
                Toggle("Ouvrir Captures à la connexion", isOn: Binding(
                    get: { connexion.active }, set: { connexion.changer($0) }
                ))
                if connexion.aApprouver {
                    LabeledContent("macOS attend votre accord.") {
                        Button("Ouvrir Réglages Système") { SMAppService.openSystemSettingsLoginItems() }
                    }
                } else if connexion.echec {
                    Text("macOS a refusé ce changement.").foregroundStyle(.secondary)
                }
            }
            Section {
                LabeledContent("Version", value: miseAJour.situation)
                if miseAJour.possible {
                    LabeledContent {
                        Button(miseAJour.commande) { miseAJour.chercher() }
                            .disabled(miseAJour.etat == .recherche)
                    } label: {
                        if let echec = miseAJour.echec { Text(echec) }
                    }
                }
            } header: {
                Text("Mise à jour")
            } footer: {
                Text(miseAJour.possible
                    ? "Une nouvelle version s'installe toute seule quand l'app ne sert pas, puis Captures se rouvre."
                    : "Cette app a été construite à la main : elle ne se met pas à jour.")
                    .foregroundStyle(.secondary)
            }
            Section {
                Button("Quitter Captures") { NSApplication.shared.terminate(nil) }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
    }
}
