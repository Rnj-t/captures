import AppKit
import CapturesCoeur
import Observation
import SwiftUI
import UniformTypeIdentifiers

/// Sélecteur de dossier de macOS, le même au premier lancement et dans les réglages.
@MainActor
func selecteurDossier(depuis dossier: URL) -> NSOpenPanel {
    let choix = NSOpenPanel()
    choix.canChooseFiles = false
    choix.canChooseDirectories = true
    choix.canCreateDirectories = true
    choix.directoryURL = dossier.deletingLastPathComponent()
    choix.prompt = "Choisir"
    choix.message = "Les captures iront dans un dossier « Captures », à l'endroit choisi."
    return choix
}

/// Demande où ranger les captures, une seule fois, avant la première.
@MainActor
final class PremierLancementControleur {
    private let modele: Modele
    private let suite: () -> Void
    private let choix: ChoixDossier
    private var panneau: PanneauVerre?
    var estOuvert: Bool { panneau != nil }

    /// `suite` est appelée quand le dossier est choisi, ou tout de suite s'il l'était déjà.
    init(modele: Modele, suite: @escaping () -> Void) {
        self.modele = modele
        self.suite = suite
        choix = ChoixDossier(dossier: modele.choisi)
    }

    /// `dejaUtilisee` : une version plus ancienne a déjà servi, avec Images/Captures.
    func ouvrir(dejaUtilisee: Bool) {
        guard !modele.dossierEnregistre, !dejaUtilisee else { return suite() }
        let nouveau = PanneauVerre(contenu: vue, clavier: true)
        panneau = nouveau
        dimensionner()
        nouveau.makeKeyAndOrderFront(nil)
    }

    private var vue: PremierLancementVue {
        PremierLancementVue(
            choix: choix, modifier: { [weak self] in self?.modifier() }, continuer: { [weak self] in self?.continuer() }
        )
    }

    private func modifier() {
        // Notre panneau flotte au-dessus des fenêtres : il cacherait le sélecteur.
        panneau?.orderOut(nil)
        NSApplication.shared.activate()
        Task {
            let selecteur = selecteurDossier(depuis: choix.dossier)
            if await selecteur.begin() == .OK, let url = selecteur.url { choix.dossier = Emplacement.dossier(choisi: url) }
            dimensionner()
            panneau?.makeKeyAndOrderFront(nil)
        }
    }

    private func continuer() {
        guard !choix.enCours else { return }
        choix.enCours = true
        Task {
            defer { choix.enCours = false }
            do {
                _ = try await modele.changer(dossier: choix.dossier, deplacer: false)
                panneau?.close()
                panneau = nil
                suite()
            } catch {
                journaliser("dossier", error)
                panneau?.orderOut(nil)
                let alerte = NSAlert()
                alerte.messageText = "Ce dossier ne peut pas être utilisé"
                alerte.informativeText = "Choisissez un autre emplacement."
                NSApplication.shared.activate()
                alerte.runModal()
                panneau?.makeKeyAndOrderFront(nil)
            }
        }
    }

    /// La note sous le dossier change de hauteur : la fenêtre suit et reste centrée.
    private func dimensionner() {
        guard let panneau, let ecran = panneau.screen ?? NSScreen.main else { return }
        let taille = NSHostingController(rootView: vue).sizeThatFits(in: CGSize(width: 500, height: 900))
        let zone = ecran.visibleFrame
        panneau.setFrame(NSRect(
            x: (zone.midX - taille.width / 2).rounded(), y: (zone.midY - taille.height / 2).rounded(),
            width: taille.width, height: taille.height
        ), display: true)
    }
}

@MainActor
@Observable
final class ChoixDossier {
    var dossier: URL
    var enCours = false

    init(dossier: URL) { self.dossier = dossier }

    var lieu: String {
        FileManager.default.displayName(atPath: dossier.deletingLastPathComponent().path(percentEncoded: false))
    }

    var note: String? {
        if Emplacement.volume(de: dossier) != nil {
            return "Disque débranché ? Les captures attendront dans Images, puis le rejoindront."
        }
        if Emplacement.dansICloud(dossier) { return "Synchronisé avec iCloud : vos captures le seront aussi." }
        return dossier.deletingLastPathComponent().standardizedFileURL.path == URL.picturesDirectory.standardizedFileURL.path
            ? "Emplacement conseillé." : nil
    }
}

private struct PremierLancementVue: View {
    let choix: ChoixDossier
    let modifier: () -> Void
    let continuer: () -> Void

    @Environment(\.colorScheme) private var apparence

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: 64, height: 64)
                .accessibilityHidden(true)
            Text("Où conserver vos captures ?")
                .font(.system(size: 26, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 20)
            Text("Chaque capture y est enregistrée en image. Vous pourrez changer de dossier dans les réglages.")
                .foregroundStyle(.secondary)
                .padding(.top, 10)
            HStack(spacing: 14) {
                Image(nsImage: NSWorkspace.shared.icon(for: .folder))
                    .resizable()
                    .frame(width: 48, height: 48)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(Emplacement.nom).fontWeight(.semibold)
                    Text("dans \(choix.lieu)").font(.system(size: 14)).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                Button("Modifier", action: modifier)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.extraLarge)
                    .accessibilityLabel("Modifier le dossier des captures")
            }
            .padding(14)
            .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 24))
            .padding(.top, 22)
            if let note = choix.note {
                Text(note)
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
                    .padding(.top, 14)
            }
            Button(action: continuer) {
                Text("Continuer").font(.system(size: 15, weight: .semibold)).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.extraLarge)
            .keyboardShortcut(.defaultAction)
            .disabled(choix.enCours)
            .padding(.top, 22)
        }
        .font(.system(size: 15))
        .lineSpacing(3)
        .fixedSize(horizontal: false, vertical: true)
        .padding(28)
        .frame(width: 420)
        .glassEffect(.teinte(apparence), in: .rect(cornerRadius: 36))
        .padding(Mesures.ombre)
    }
}
