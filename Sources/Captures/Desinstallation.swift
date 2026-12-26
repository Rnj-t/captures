import AppKit
import CapturesCoeur
import Observation
import ServiceManagement
import SwiftUI

/// Désinstalleur fourni dans l'image disque, pour une app déjà jetée à la corbeille : le même programme, dans une autre app.
/// Il garde l'identifiant de Captures, car macOS ne retire les autorisations que d'une app qu'il connaît encore.
@MainActor
final class DelegueDesinstalleur: NSObject, NSApplicationDelegate {
    static var estDemande: Bool { Bundle.main.object(forInfoDictionaryKey: "DesinstalleurSepare") as? Bool == true }

    private let modele = Modele()
    private lazy var desinstallation = DesinstallationControleur(modele: modele, separe: true)

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !Self.encoreInstallee else {
            let alerte = NSAlert()
            alerte.messageText = "Captures est encore installée"
            alerte.informativeText = "Pour tout retirer, passez par l'app : clic droit sur la capsule, « Réglages », puis « Désinstaller… »."
            alerte.addButton(withTitle: "Fermer")
            NSApplication.shared.activate()
            alerte.runModal()
            return NSApplication.shared.terminate(nil)
        }
        Preferences.partagees.apparence.appliquer()
        modele.actualiser()
        desinstallation.ouvrir()
    }

    func applicationShouldHandleReopen(_ application: NSApplication, hasVisibleWindows: Bool) -> Bool {
        desinstallation.ouvrir()
        return false
    }

    private static var encoreInstallee: Bool {
        let presente = [URL(filePath: "/Applications"), .homeDirectory.appending(path: "Applications")].contains {
            FileManager.default.fileExists(atPath: $0.appending(path: "Captures.app").path(percentEncoded: false))
        }
        let lancees = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
        return presente || lancees.contains { $0 != .current }
    }
}

/// Retire l'app et ce qu'elle a laissé sur le Mac, après confirmation.
@MainActor
final class DesinstallationControleur {
    private let modele: Modele
    private let separe: Bool
    /// Arrête le reste de l'app avant la première suppression.
    private let preparer: () -> Void
    private var suivi: SuiviDesinstallation?
    private var panneau: PanneauVerre?
    var estOuverte: Bool { panneau != nil }

    init(modele: Modele, separe: Bool = false, preparer: @escaping () -> Void = {}) {
        self.modele = modele
        self.separe = separe
        self.preparer = preparer
    }

    func ouvrir() {
        if let panneau { return panneau.makeKeyAndOrderFront(nil) }
        let suivi = SuiviDesinstallation(modele: modele, separe: separe)
        self.suivi = suivi
        let nouveau = PanneauVerre(contenu: vue(suivi), clavier: true)
        panneau = nouveau
        nouveau.touche = { [weak self] code in
            guard code == 53, suivi.etape == .choix else { return false }
            self?.annuler()
            return true
        }
        dimensionner()
        nouveau.makeKeyAndOrderFront(nil)
    }

    private func vue(_ suivi: SuiviDesinstallation) -> DesinstallationVue {
        DesinstallationVue(
            suivi: suivi, annuler: { [weak self] in self?.annuler() }, lancer: { [weak self] in self?.lancer() },
            fermer: { NSApplication.shared.terminate(nil) },
            change: { [weak self] in
                suivi.compter()
                self?.dimensionner()
            }
        )
    }

    private func annuler() {
        guard suivi?.etape == .choix else { return }
        if separe { return NSApplication.shared.terminate(nil) }
        panneau?.close()
        panneau = nil
        suivi = nil
    }

    private func lancer() {
        guard let suivi, suivi.etape == .choix, !modele.enDeplacement else { return }
        preparer()
        Task {
            await suivi.executer { [weak self] in self?.dimensionner() }
            dimensionner()
            if let panneau { annoncerVoiceOver(suivi.titre, depuis: panneau) }
        }
        dimensionner()
    }

    /// Le contenu change à chaque étape : la fenêtre suit sa hauteur et reste centrée.
    private func dimensionner() {
        guard let panneau, let suivi, let ecran = panneau.screen ?? NSScreen.main else { return }
        let taille = NSHostingController(rootView: vue(suivi)).sizeThatFits(in: CGSize(width: 500, height: 1100))
        let zone = ecran.visibleFrame
        panneau.setFrame(NSRect(
            x: (zone.midX - taille.width / 2).rounded(), y: (zone.midY - taille.height / 2).rounded(),
            width: taille.width, height: taille.height
        ), display: true)
    }
}

@MainActor
@Observable
final class SuiviDesinstallation {
    enum Etape { case choix, enCours, finie }
    enum Element: CaseIterable {
        case autorisations, connexion, index, reglages, app

        var nom: String {
            switch self {
            case .autorisations: "Autorisations accordées dans macOS"
            case .connexion: "Ouverture au démarrage"
            case .index: "Vignettes et index de recherche"
            case .reglages: "Réglages et raccourcis"
            case .app: "Application"
            }
        }
    }

    let modele: Modele
    /// Vrai dans le désinstalleur séparé : l'app est déjà partie.
    let separe: Bool
    var elements: [Element] { Element.allCases.filter { !separe || $0 != .app } }
    private(set) var etape = Etape.choix
    var garder = false
    /// Captures de l'app dans le dossier utilisé : celui d'attente si le disque est débranché.
    private(set) var captures: [URL] = []
    private(set) var disqueAbsent = false
    private(set) var dossier: URL
    private(set) var retires: Set<Element> = []
    private(set) var echecs: Set<Element> = []
    private var restees = 0

    init(modele: Modele, separe: Bool) {
        self.modele = modele
        self.separe = separe
        dossier = modele.dossier
        compter()
    }

    /// Le disque a pu être débranché ou rebranché pendant que la question est affichée.
    func compter() {
        guard etape == .choix else { return }
        dossier = modele.dossier
        disqueAbsent = modele.disqueAbsent
        captures = Desinstallation.captures(dans: dossier)
    }

    // MARK: Textes

    private var nombre: String { captures.count > 1 ? "\(captures.count) captures" : "capture" }
    private var lieu: String {
        "\(FileManager.default.displayName(atPath: dossier.deletingLastPathComponent().path(percentEncoded: false))), dossier \(dossier.lastPathComponent)"
    }

    var titre: String {
        switch etape {
        case .choix: "Désinstaller Captures"
        case .enCours: "Désinstallation…"
        case .finie: echecs.isEmpty ? "Captures est désinstallée" : "Désinstallation incomplète"
        }
    }

    var intro: String {
        switch etape {
        case .choix where separe: "L'app n'est plus là, mais ces éléments sont restés sur ce Mac :"
        case .choix: "Ces éléments seront supprimés de ce Mac :"
        case .enCours: "Suppression puis vérification de chaque élément."
        case .finie where echecs.isEmpty: "Chaque emplacement a été revérifié. Il ne reste rien de l'app."
        case .finie where echecs == [.app]: "Il reste l'application : mettez-la vous-même à la corbeille."
        case .finie: "Les éléments marqués d'une croix sont restés sur ce Mac."
        }
    }

    var question: String {
        disqueAbsent
            ? "Et \(captures.count > 1 ? "les \(nombre)" : "la capture") en attente dans Images ?"
            : "Et \(captures.count > 1 ? "vos \(nombre)" : "votre capture") ?"
    }

    var ouGarder: String { captures.count > 1 ? "Elles restent dans \(lieu)" : "Elle reste dans \(lieu)" }

    var bilan: String? {
        guard !captures.isEmpty else { return nil }
        let plusieurs = captures.count > 1
        let sujet = disqueAbsent
            ? (plusieurs ? "Les \(nombre) en attente" : "La capture en attente") : (plusieurs ? "Vos \(nombre)" : "Votre capture")
        if garder { return "\(sujet) \(plusieurs ? "sont" : "est") dans \(lieu)." }
        guard restees == 0 else {
            return "\(restees > 1 ? "\(restees) captures n'ont" : "Une capture n'a") pas pu être mise\(restees > 1 ? "s" : "") à la corbeille : voir \(lieu)."
        }
        return "\(sujet) \(plusieurs ? "sont" : "est") dans la corbeille. Videz-la pour \(plusieurs ? "les " : "l'")effacer définitivement."
    }

    // MARK: Suppression

    func executer(_ avance: () -> Void) async {
        guard etape == .choix else { return }
        compter()
        etape = .enCours
        let identifiant = Bundle.main.bundleIdentifier ?? "io.github.rnj-t.captures"
        let traces = Desinstallation.Traces(bibliotheque: .libraryDirectory, identifiant: identifiant)
        // macOS réécrit parfois les réglages quand l'app se ferme : un dernier passage a lieu après.
        Self.nettoyerApres(traces.toutes, identifiant: identifiant)

        if !garder { restees = await Self.jeter(captures) }
        // Seulement les dossiers que l'app a nommés elle-même.
        for vide in [dossier, Emplacement.attente(dans: .picturesDirectory)] where !disqueAbsent || vide == dossier {
            Desinstallation.retirerSiVide(vide)
        }
        Self.retirerConnexion()

        await noter(.autorisations, await Self.oublierAutorisations(identifiant), avance)
        let connexion = SMAppService.mainApp.status
        await noter(.connexion, connexion != .enabled && connexion != .requiresApproval, avance)
        await noter(.index, await Self.supprimer(traces.index), avance)
        UserDefaults.standard.removePersistentDomain(forName: identifiant)
        let oublies = UserDefaults.standard.persistentDomain(forName: identifiant)?.isEmpty ?? true
        await noter(.reglages, await Self.supprimer(traces.reglages) && oublies, avance)
        if !separe {
            // En dernier : l'app tourne encore, mais son fichier disparaît.
            let app = Bundle.main.bundleURL
            await noter(.app, app.pathExtension == "app" ? await Self.supprimer([app]) : false, avance)
        }
        etape = .finie
    }

    /// Échoue si l'ouverture à la connexion n'était pas active : c'est l'état lu ensuite qui compte.
    private static func retirerConnexion() { try? SMAppService.mainApp.unregister() }

    private func noter(_ element: Element, _ reussi: Bool, _ avance: () -> Void) async {
        if reussi { retires.insert(element) } else { echecs.insert(element) }
        avance()
        // Laisse le temps de voir chaque élément se cocher.
        try? await Task.sleep(for: .milliseconds(250))
    }

    @concurrent
    private nonisolated static func jeter(_ images: [URL]) async -> Int { Desinstallation.jeter(images) }

    @concurrent
    private nonisolated static func supprimer(_ elements: [URL]) async -> Bool { Desinstallation.supprimer(elements) }

    @concurrent
    private nonisolated static func oublierAutorisations(_ identifiant: String) async -> Bool {
        let outil = Process()
        outil.executableURL = URL(filePath: "/usr/bin/tccutil")
        outil.arguments = ["reset", "All", identifiant]
        outil.standardOutput = FileHandle.nullDevice
        outil.standardError = FileHandle.nullDevice
        do { try outil.run() } catch { return false }
        outil.waitUntilExit()
        return outil.terminationStatus == 0
    }

    /// Attend la fermeture de l'app, puis retire ce que macOS a pu réécrire. L'app elle-même n'est pas dans la liste.
    private static func nettoyerApres(_ elements: [URL], identifiant: String) {
        let bash = Process()
        bash.executableURL = URL(filePath: "/bin/bash")
        bash.arguments = [
            "-c", """
            pid=$1 domaine=$2; shift 2
            while kill -0 "$pid" 2>/dev/null; do sleep 0.3; done
            defaults delete "$domaine" 2>/dev/null
            rm -rf -- "$@"
            """, "nettoyer", String(ProcessInfo.processInfo.processIdentifier), identifiant,
        ] + elements.map { $0.path(percentEncoded: false) }
        bash.environment = ["HOME": NSHomeDirectory(), "PATH": "/usr/bin:/bin:/usr/sbin:/sbin"]
        bash.standardInput = FileHandle.nullDevice
        bash.standardOutput = FileHandle.nullDevice
        bash.standardError = FileHandle.nullDevice
        try? bash.run()
    }
}

private struct DesinstallationVue: View {
    let suivi: SuiviDesinstallation
    let annuler: () -> Void
    let lancer: () -> Void
    let fermer: () -> Void
    let change: () -> Void

    @Environment(\.colorScheme) private var apparence
    /// Le désinstalleur séparé a sa propre icône, mais montre celle de l'app qu'il retire.
    private static let icone = Bundle.main.image(forResource: "Captures") ?? NSApplication.shared.applicationIconImage!

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 16) {
                Image(nsImage: Self.icone)
                    .resizable()
                    .frame(width: 60, height: 60)
                    .accessibilityHidden(true)
                Text(suivi.titre)
                    .font(.system(size: 24, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
            }
            Text(suivi.intro).foregroundStyle(.secondary).padding(.top, 18)
            VStack(spacing: 0) {
                ForEach(suivi.elements, id: \.self) { element in
                    HStack {
                        Text(element.nom)
                        Spacer(minLength: 0)
                        if suivi.retires.contains(element) {
                            Image(systemName: "checkmark.circle.fill").accessibilityLabel("Supprimé")
                        } else if suivi.echecs.contains(element) {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.red).accessibilityLabel("Non supprimé")
                        }
                    }
                    .font(.system(size: 15))
                    .frame(minHeight: 44)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 4)
            .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 22))
            .padding(.top, 14)
            switch suivi.etape {
            case .choix: choix
            case .enCours: EmptyView()
            case .finie: fin
            }
        }
        .font(.system(size: 15))
        .lineSpacing(3)
        .fixedSize(horizontal: false, vertical: true)
        .padding(28)
        .frame(width: 420)
        .glassEffect(.teinte(apparence), in: .rect(cornerRadius: 36))
        .padding(Mesures.ombre)
        .onChange(of: suivi.modele.revision) { change() }
    }

    @ViewBuilder private var choix: some View {
        if suivi.disqueAbsent {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "externaldrive.badge.xmark").font(.system(size: 20)).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Votre disque externe est débranché").fontWeight(.semibold)
                    Text("Ses captures y resteront. Pour les supprimer aussi, branchez-le avant de désinstaller.")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 20))
            .accessibilityElement(children: .combine)
            .padding(.top, 16)
        }
        if !suivi.captures.isEmpty {
            Text(suivi.question).fontWeight(.semibold).padding(.top, 20)
            VStack(spacing: 6) {
                option(
                    suivi.captures.count > 1 ? "Les supprimer aussi" : "La supprimer aussi",
                    detail: "Corbeille, sans toucher aux autres fichiers", garder: false
                )
                option(suivi.captures.count > 1 ? "Les garder" : "La garder", detail: suivi.ouGarder, garder: true)
            }
            .padding(.top, 9)
        }
        HStack(spacing: 8) {
            Button(action: annuler) { Text("Annuler").fontWeight(.semibold).frame(maxWidth: .infinity) }
                .buttonStyle(.bordered)
            Button(action: lancer) { Text("Désinstaller").fontWeight(.semibold).frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent)
                .tint(.red)
        }
        .buttonBorderShape(.capsule)
        .controlSize(.extraLarge)
        .padding(.top, 22)
    }

    @ViewBuilder private var fin: some View {
        if let bilan = suivi.bilan { Text(bilan).foregroundStyle(.secondary).padding(.top, 18) }
        if suivi.disqueAbsent {
            Text("Celles du disque externe y sont toujours.").foregroundStyle(.secondary).padding(.top, 10)
        }
        if suivi.separe, suivi.echecs.isEmpty {
            Text("Éjectez l'image disque pour finir : ce désinstalleur n'a rien installé.")
                .foregroundStyle(.secondary)
                .padding(.top, 10)
        }
        Button(action: fermer) { Text("Fermer").fontWeight(.semibold).frame(maxWidth: .infinity) }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.extraLarge)
            .keyboardShortcut(.defaultAction)
            .padding(.top, 22)
    }

    private func option(_ nom: String, detail: String, garder: Bool) -> some View {
        let choisie = suivi.garder == garder
        return Button { suivi.garder = garder } label: {
            HStack(spacing: 13) {
                Image(systemName: choisie ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 18))
                    .foregroundStyle(choisie ? Color.accentColor : .secondary)
                VStack(alignment: .leading, spacing: 0) {
                    Text(nom).fontWeight(.semibold)
                    Text(detail).font(.system(size: 13)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 58)
            .background(choisie ? Color.accentColor.opacity(0.12) : .clear, in: .rect(cornerRadius: 20))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(nom). \(detail)")
        .accessibilityAddTraits(choisie ? .isSelected : [])
    }
}
