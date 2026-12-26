import AppKit
import CapturesCoeur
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

/// Attend le nouveau raccourci. Pendant ce temps, l'ancien ne lance pas de capture.
@MainActor
@Observable
final class EcouteRaccourci {
    private(set) var active = false
    private(set) var refus: String?
    @ObservationIgnored private let raccourci: Raccourci
    @ObservationIgnored private var moniteur: Any?

    init(raccourci: Raccourci) { self.raccourci = raccourci }

    var aide: String { refus ?? (active ? "Appuyez sur les touches, ou Échap." : "Cliquez pour le modifier.") }

    func commencer() {
        guard !active else { return arreter() }
        refus = nil
        active = true
        raccourci.desactiver()
        moniteur = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] evenement in
            self?.recevoir(evenement)
            return nil
        }
    }

    func arreter() {
        guard active else { return }
        active = false
        refus = nil
        if let moniteur { NSEvent.removeMonitor(moniteur) }
        moniteur = nil
        raccourci.activer()
    }

    private func recevoir(_ evenement: NSEvent) {
        guard !evenement.isARepeat else { return }
        let code = Int(evenement.keyCode)
        if code == 53 { return arreter() } // Échap garde l'ancien.
        guard let nom = Combinaison.nom(code: code, caractere: evenement.characters(byApplyingModifiers: [])) else {
            refus = "Choisissez une lettre ou un chiffre."
            return
        }
        let touches: [(NSEvent.ModifierFlags, Int)] = [
            (.command, Combinaison.commande), (.shift, Combinaison.majuscule),
            (.option, Combinaison.option), (.control, Combinaison.controle),
        ]
        let modificateurs = touches.filter { evenement.modifierFlags.contains($0.0) }.reduce(0) { $0 | $1.1 }
        let nouvelle = Combinaison(code: code, modificateurs: modificateurs, nom: nom)
        if let raison = nouvelle.refus {
            refus = raison
        } else if Raccourci.reserve(nouvelle) {
            refus = "Déjà utilisé par macOS."
        } else if raccourci.changer(nouvelle) {
            Preferences.partagees.raccourci = nouvelle
            arreter()
        } else {
            raccourci.desactiver() // L'ancien a été rétabli, mais l'écoute continue.
            refus = "Déjà pris par une autre app."
        }
    }
}

/// Fenêtre des réglages. C'est la seule de l'app à prendre le focus, parce qu'on l'a demandée.
@MainActor
final class ReglagesControleur: NSObject, NSWindowDelegate {
    private let modele: Modele
    private let miseAJour: MiseAJour
    private let connexion = Connexion()
    private let ecoute: EcouteRaccourci
    private let reception: Reception
    private let montrerDeploiement: () -> Void
    private let desinstaller: () -> Void
    private let place = PlaceReglages()
    private(set) var fenetre: NSWindow?
    /// Vrai quand un redémarrage ferait perdre un choix en cours.
    var estOccupe: Bool { ecoute.active || fenetre?.attachedSheet != nil }

    init(
        modele: Modele, miseAJour: MiseAJour, raccourci: Raccourci, reception: Reception,
        montrerDeploiement: @escaping () -> Void, desinstaller: @escaping () -> Void
    ) {
        self.montrerDeploiement = montrerDeploiement
        self.reception = reception
        self.desinstaller = desinstaller
        self.modele = modele
        self.miseAJour = miseAJour
        ecoute = EcouteRaccourci(raccourci: raccourci)
    }

    func ouvrir() {
        connexion.relire()
        if fenetre == nil {
            let contenu = NSHostingController(rootView: ReglagesVue(
                place: place,
                modele: modele, miseAJour: miseAJour, connexion: connexion, ecoute: ecoute, reception: reception,
                changerDossier: { [weak self] in self?.changerDossier() },
                montrerDeploiement: montrerDeploiement,
                desinstaller: { [weak self] in
                    guard let self, !self.modele.enDeplacement else { return }
                    fenetre?.close()
                    self.desinstaller()
                }
            ))
            let nouvelle = FenetreReglages(contentViewController: contenu)
            nouvelle.title = "Réglages de Captures"
            nouvelle.styleMask = [.titled, .closable]
            nouvelle.isReleasedWhenClosed = false
            nouvelle.collectionBehavior = [.moveToActiveSpace]
            nouvelle.delegate = self
            fenetre = nouvelle
            mesurer()
            nouvelle.setContentSize(contenu.sizeThatFits(in: CGSize(width: 460, height: CGFloat.greatestFiniteMagnitude)))
            nouvelle.center()
        }
        mesurer()
        contenir()
        NSApplication.shared.activate()
        fenetre?.makeKeyAndOrderFront(nil)
    }

    /// Hauteur que le contenu peut prendre entre la barre des menus et le Dock.
    private func mesurer() {
        guard let fenetre, let ecran = fenetre.screen ?? NSScreen.main else { return }
        let titre = fenetre.frame.height - fenetre.contentRect(forFrameRect: fenetre.frame).height
        let hauteur = ecran.visibleFrame.height - titre
        if place.hauteur != hauteur { place.hauteur = hauteur }
    }

    /// Remonte la fenêtre si son bas passe sous le Dock.
    private func contenir() {
        guard let fenetre, let visible = (fenetre.screen ?? NSScreen.main)?.visibleFrame, fenetre.frame.minY < visible.minY else { return }
        fenetre.setFrameOrigin(NSPoint(x: fenetre.frame.minX, y: min(visible.minY, visible.maxY - fenetre.frame.height)))
    }

    func windowDidChangeScreen(_ notification: Notification) { mesurer() }
    /// Seul le contenu change la taille : un message ajoute une ligne, par exemple.
    func windowDidResize(_ notification: Notification) { contenir() }

    /// Ouvre les réglages, puis la feuille de mise à jour par-dessus.
    func ouvrir(_ feuille: MiseAJour.Feuille) {
        ouvrir()
        guard fenetre?.attachedSheet == nil else { return }
        Task { miseAJour.ouvrirFeuille(feuille) }
    }

    /// Une feuille ouverte empêche d'habitude l'app de se fermer.
    func laisserQuitter() { fenetre?.attachedSheet?.preventsApplicationTerminationWhenModal = false }

    /// L'accord a pu être donné entre-temps dans Réglages Système.
    func windowDidBecomeKey(_ notification: Notification) {
        connexion.relire()
        if reception.refusee { Task { await reception.demarrer() } }
    }

    /// Sans le clavier, l'écoute ne recevrait plus rien et l'ancien raccourci resterait coupé.
    func windowDidResignKey(_ notification: Notification) { ecoute.arreter() }

    /// Fermée, la fenêtre n'occupe plus de mémoire.
    func windowWillClose(_ notification: Notification) {
        ecoute.arreter()
        miseAJour.feuille = nil
        fenetre = nil
    }

    // MARK: Dossier

    private func changerDossier() {
        guard let fenetre, fenetre.attachedSheet == nil, !modele.enDeplacement else { return }
        Task {
            let choix = selecteurDossier(depuis: modele.choisi)
            guard await choix.beginSheetModal(for: fenetre) == .OK, let url = choix.url else { return }
            choix.orderOut(nil)
            let nouveau = Emplacement.dossier(choisi: url)
            guard nouveau.standardizedFileURL.path != modele.choisi.standardizedFileURL.path else { return }

            var deplacer = false
            // Celles qui attendent un disque suivent toujours.
            if modele.nombre > 0, !modele.disqueAbsent {
                let alerte = NSAlert()
                alerte.messageText = modele.nombre > 1
                    ? "Déplacer aussi vos \(modele.nombre) captures ?" : "Déplacer aussi votre capture ?"
                alerte.informativeText = "Laissées dans l'ancien dossier, elles restent sur le Mac mais n'apparaissent plus dans Captures."
                alerte.addButton(withTitle: "Déplacer")
                alerte.addButton(withTitle: "Laisser en place")
                alerte.addButton(withTitle: "Annuler")
                let reponse = await alerte.beginSheetModal(for: fenetre)
                guard reponse != .alertThirdButtonReturn else { return }
                deplacer = reponse == .alertFirstButtonReturn
            }
            do {
                let restees = try await modele.changer(dossier: nouveau, deplacer: deplacer)
                if restees > 0 {
                    signaler("Des captures n'ont pas pu être déplacées", restees > 1
                        ? "\(restees) images sont restées dans l'ancien dossier." : "Une image est restée dans l'ancien dossier.")
                }
            } catch {
                journaliser("dossier", error)
                signaler("Ce dossier ne peut pas être utilisé", "Captures garde l'emplacement précédent.")
            }
        }
    }

    private func signaler(_ titre: String, _ detail: String) {
        let alerte = NSAlert()
        alerte.messageText = titre
        alerte.informativeText = detail
        if let fenetre { alerte.beginSheetModal(for: fenetre) } else { alerte.runModal() }
    }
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

@MainActor
@Observable
private final class PlaceReglages {
    var hauteur = CGFloat.greatestFiniteMagnitude
}

/// Donne au formulaire la hauteur de son contenu, sans dépasser une limite. Au-delà, il défile.
private struct HauteurLimitee: Layout {
    let limite: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let contenu = subviews.first else { return .zero }
        let entiere = contenu.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: entiere.width, height: min(entiere.height, limite))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

private struct ReglagesVue: View {
    /// Rangée des boutons, toujours visible sous le formulaire.
    private static let pied: CGFloat = 52
    let place: PlaceReglages
    let modele: Modele
    let miseAJour: MiseAJour
    let connexion: Connexion
    let ecoute: EcouteRaccourci
    let reception: Reception
    let changerDossier: () -> Void
    let montrerDeploiement: () -> Void
    let desinstaller: () -> Void
    @Bindable var preferences = Preferences.partagees

    private var lieu: String {
        if modele.disqueAbsent { return "Disque débranché : elles attendent dans Images." }
        let parent = modele.dossier.deletingLastPathComponent().path(percentEncoded: false)
        let nom = "\(modele.dossier.lastPathComponent), dans \(FileManager.default.displayName(atPath: parent))"
        return Emplacement.dansICloud(modele.dossier) ? "\(nom), synchronisé avec iCloud" : nom
    }

    var body: some View {
        VStack(spacing: 0) {
            HauteurLimitee(limite: place.hauteur - Self.pied) { formulaire }

            HStack {
                Spacer()
                Button("Désinstaller…", action: desinstaller).disabled(modele.enDeplacement)
                Button("Quitter Captures") { NSApplication.shared.terminate(nil) }
            }
            .padding(.horizontal, 20)
            .frame(height: Self.pied, alignment: .top)
        }
        .frame(width: 460)
        .sheet(item: Bindable(miseAJour).feuille) { MiseAJourVue(miseAJour: miseAJour, feuille: $0) }
    }

    private var formulaire: some View {
        Form {
            Section {
                LabeledContent {
                    Button(ecoute.active ? "Touches…" : preferences.raccourci.texte) { ecoute.commencer() }
                        .accessibilityLabel(ecoute.active
                            ? "Appuyez sur le nouveau raccourci"
                            : "Modifier le raccourci, actuellement \(preferences.raccourci.texte)")
                } label: {
                    Text("Raccourci de capture")
                    Text(ecoute.aide)
                }
                Toggle(isOn: $preferences.copieAutomatique) {
                    Text("Copier automatiquement")
                    Text(preferences.copieAutomatique
                        ? "Chaque capture remplace le presse-papiers." : "Le presse-papiers n'est pas touché.")
                }
                .accessibilityLabel("Copier automatiquement")
                LabeledContent {
                    Button("Modifier…", action: changerDossier)
                        .disabled(modele.enDeplacement)
                        .accessibilityLabel("Modifier le dossier des captures")
                } label: {
                    Text("Dossier des captures")
                    Text(modele.enDeplacement ? "Déplacement en cours…" : lieu)
                }
            }
            Section { ChoixDeploiement(preferences: preferences, aGauche: modele.coin.estAGauche, montrer: montrerDeploiement) }
            Section {
                Toggle("Ouvrir Captures à la connexion", isOn: Binding(
                    get: { connexion.active }, set: { connexion.changer($0) }
                ))
                .accessibilityLabel("Ouvrir Captures à la connexion")
                if connexion.aApprouver {
                    LabeledContent("macOS attend votre accord.") {
                        Button("Ouvrir Réglages Système") { SMAppService.openSystemSettingsLoginItems() }
                    }
                } else if connexion.echec {
                    Text("macOS a refusé ce changement.").foregroundStyle(.secondary)
                }
                Toggle(isOn: Binding(
                    get: { reception.active },
                    set: { oui in if oui { Task { await reception.activer() } } else { reception.desactiver() } }
                )) {
                    Text("Recevoir les images de l'iPhone")
                    Text("Celles reçues par AirDrop rejoignent vos captures.")
                }
                .accessibilityLabel("Recevoir les images de l'iPhone")
                if reception.refusee {
                    LabeledContent("macOS bloque l'accès à Téléchargements.") {
                        Button("Ouvrir Réglages Système") { Reception.ouvrirReglagesSysteme() }
                    }
                }
            }
            Section {
                Picker("Apparence", selection: $preferences.apparence) {
                    ForEach(Apparence.allCases, id: \.self) { Text($0.nom) }
                }
                .pickerStyle(.segmented)
                LabeledContent {
                    HStack(spacing: 0) {
                        ForEach(Teinte.allCases, id: \.self) { teinte in
                            PastilleTeinte(teinte: teinte, choisie: preferences.teinte == teinte) {
                                preferences.teinte = teinte
                            }
                        }
                    }
                } label: {
                    Text("Teinte du verre")
                    Text(preferences.teinte.nom)
                }
            }
            Section { ligneMiseAJour }
        }
        .formStyle(.grouped)
        .scrollBounceBehavior(.basedOnSize)
    }

    /// L'état ne se clique pas ; le bouton dit toujours ce qu'il fait.
    private var ligneMiseAJour: some View {
        LabeledContent {
            if miseAJour.possible {
                let commande = miseAJour.commande
                Group {
                    if miseAJour.enAvant {
                        Button(commande.texte) { miseAJour.agir() }.buttonStyle(.borderedProminent)
                    } else {
                        Button(commande.texte) { miseAJour.agir() }
                    }
                }
                .disabled(miseAJour.etat == .recherche)
                .accessibilityLabel(commande.lu)
            }
        } label: {
            Text("Mise à jour")
            Text(miseAJour.situation)
        }
    }
}

private struct PastilleTeinte: View {
    let teinte: Teinte
    let choisie: Bool
    let choisir: () -> Void

    var body: some View {
        Button(action: choisir) {
            pastille
                .frame(width: 18, height: 18)
                .padding(3)
                .overlay { if choisie { Circle().strokeBorder(Color.accentColor, lineWidth: 2) } }
                .frame(width: 30, height: 30)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(teinte.nom)
        .accessibilityLabel(teinte.nom)
        .accessibilityAddTraits(choisie ? .isSelected : [])
    }

    @ViewBuilder private var pastille: some View {
        if let couleur = teinte.couleur {
            Circle().fill(Color(red: couleur.rouge / 255, green: couleur.vert / 255, blue: couleur.bleu / 255))
        } else {
            Image(systemName: "circle.slash").resizable().foregroundStyle(.secondary)
        }
    }
}
