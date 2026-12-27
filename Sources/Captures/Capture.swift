import AppKit
import CapturesCoeur
import ImageIO
@preconcurrency import ScreenCaptureKit
import UniformTypeIdentifiers

enum TypeCapture {
    /// L'écran entier, tout de suite.
    case ecran(NSScreen)
    case fenetre, zone
}

/// De la visée au fichier enregistré.
@MainActor
final class Capture {
    private let dossier: () -> URL
    private let autorisation: Autorisation
    private let expliquer: () -> Void
    private let enregistree: @MainActor (URL) async -> Void
    private let visee = Visee()
    private var enregistrements = 0 {
        didSet { if enregistrements == 0 { fermeture?() } }
    }
    /// Présente quand l'app attend la fin de l'enregistrement pour se fermer.
    private var fermeture: (() -> Void)?
    var seFerme: Bool { fermeture != nil }
    var enVisee: Bool { visee.estActive }
    var estAuRepos: Bool { !visee.estActive && enregistrements == 0 }

    init(
        dossier: @escaping () -> URL, autorisation: Autorisation, expliquer: @escaping () -> Void,
        enregistree: @escaping @MainActor (URL) async -> Void
    ) {
        self.dossier = dossier
        self.autorisation = autorisation
        self.expliquer = expliquer
        self.enregistree = enregistree
    }

    /// Le bouton et le raccourci lancent la visée ; un second appui l'abandonne.
    func capturer(_ type: TypeCapture) {
        if visee.estActive { return visee.abandonner() }
        autorisation.verifier(annoncer: false)
        guard autorisation.accordee else { return expliquer() }
        let mode: Visee.Mode
        switch type {
        case .ecran(let ecran): return enregistrer(nil, de: ecran)
        case .fenetre: mode = .fenetre
        case .zone: mode = .zone
        }
        visee.commencer(mode) { [weak self] choix in
            switch choix {
            case .zone(let zone, let ecran): self?.enregistrer(zone, de: ecran)
            case .ecran(let ecran): self?.enregistrer(nil, de: ecran)
            case .fenetre(let numero): self?.enregistrer(.fenetre(numero))
            case nil: break
            }
        }
    }

    /// Ce que l'image doit montrer.
    private enum Source: Sendable {
        /// `zone` : en points, dans le repère d'AppKit. `nil` pour l'écran entier.
        case ecran(CGDirectDisplayID, cadre: CGRect, zone: CGRect?)
        case fenetre(CGWindowID)
    }

    /// `zone` : `nil` pour l'écran entier.
    private func enregistrer(_ zone: NSRect?, de ecran: NSScreen) {
        guard let numero = ecran.numero else {
            return signaler("L'écran n'a pas été reconnu.")
        }
        enregistrer(.ecran(numero, cadre: ecran.frame, zone: zone))
    }

    private func enregistrer(_ source: Source) {
        enregistrements += 1
        Task {
            defer { enregistrements -= 1 }
            do {
                await enregistree(try await Self.capturer(source, vers: dossier()))
            } catch let erreur as SCStreamError where erreur.code == .userDeclined {
                Journal.ecrire("capture : accès à l'écran refusé")
                autorisation.refuser()
                expliquer()
            } catch {
                Journal.ecrire("capture : \(error.localizedDescription)")
                signaler(error.localizedDescription)
            }
        }
    }

    /// Faux si rien n'est en cours d'enregistrement. Sinon, `fermer` est appelé une fois l'image écrite, ou l'échec signalé.
    func finirAvant(_ fermer: @escaping () -> Void) -> Bool {
        guard enregistrements > 0 else { return false }
        fermeture = fermer
        return true
    }

    private func signaler(_ detail: String) {
        let alerte = NSAlert()
        alerte.messageText = "La capture n'a pas été enregistrée"
        alerte.informativeText = detail
        NSApplication.shared.activate()
        alerte.runModal()
    }

    private struct Echec: LocalizedError {
        let errorDescription: String?
    }

    @concurrent
    private nonisolated static func capturer(_ source: Source, vers dossier: URL) async throws -> URL {
        let contenu = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        let reglages = SCStreamConfiguration()
        let filtre: SCContentFilter
        let taille: CGSize
        switch source {
        case .ecran(let numero, let cadre, let zone):
            guard let affichage = contenu.displays.first(where: { $0.displayID == numero }) else {
                throw Echec(errorDescription: "Cet écran n'est plus disponible.")
            }
            filtre = sansCaptures(affichage, contenu)
            let locale = Zone.locale(zone ?? cadre, dans: cadre, echelle: CGFloat(filtre.pointPixelScale))
            reglages.sourceRect = locale
            taille = locale.size
        case .fenetre(let numero):
            guard let fenetre = contenu.windows.first(where: { $0.windowID == numero }) else {
                throw Echec(errorDescription: "Cette fenêtre n'est plus ouverte.")
            }
            // La fenêtre seule et entière, même si une autre la recouvre en partie.
            filtre = SCContentFilter(desktopIndependentWindow: fenetre)
            reglages.ignoreShadowsSingleWindow = true
            taille = fenetre.frame.size
        }
        let echelle = CGFloat(filtre.pointPixelScale)
        reglages.width = Int((taille.width * echelle).rounded())
        reglages.height = Int((taille.height * echelle).rounded())
        reglages.captureResolution = .best
        reglages.showsCursor = false
        let image = try await SCScreenshotManager.captureImage(contentFilter: filtre, configuration: reglages)
        // Laisse aux essais le temps de quitter l'app avant l'écriture.
        let lenteur = UserDefaults.standard.double(forKey: "essaiEnregistrementLent")
        if lenteur > 0 { try await Task.sleep(for: .seconds(lenteur)) }
        // Le disque a pu partir depuis le début de la capture.
        return try Emplacement.enregistrer(dans: dossier, attente: Emplacement.attente(dans: .picturesDirectory)) {
            try ecrire(image, echelle: echelle, dans: $0)
        }
    }

    /// La capsule, le plateau, le voile et le choix du moniteur appartiennent à l'app : ils n'apparaissent pas dans l'image.
    private nonisolated static func sansCaptures(_ affichage: SCDisplay, _ contenu: SCShareableContent) -> SCContentFilter {
        let moi = ProcessInfo.processInfo.processIdentifier
        let filtre = SCContentFilter(
            display: affichage, excludingApplications: contenu.applications.filter { $0.processID == moi },
            exceptingWindows: []
        )
        filtre.includeMenuBar = true
        return filtre
    }

    /// Images réduites des moniteurs, à la taille demandée en pixels. Rien n'est enregistré.
    /// Un moniteur illisible manque simplement : son nom suffit pour le choisir.
    @concurrent
    nonisolated static func miniatures(_ tailles: [CGDirectDisplayID: CGSize]) async -> [CGDirectDisplayID: CGImage] {
        guard let contenu = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true) else { return [:] }
        var images: [CGDirectDisplayID: CGImage] = [:]
        for affichage in contenu.displays {
            guard let taille = tailles[affichage.displayID] else { continue }
            let reglages = SCStreamConfiguration()
            reglages.width = Int(taille.width)
            reglages.height = Int(taille.height)
            reglages.showsCursor = false
            images[affichage.displayID] = try? await SCScreenshotManager.captureImage(
                contentFilter: sansCaptures(affichage, contenu), configuration: reglages
            )
        }
        return images
    }

    private nonisolated static func ecrire(_ image: CGImage, echelle: CGFloat, dans dossier: URL) throws -> URL {
        let donnees = NSMutableData()
        // La densité indique la taille réelle d'une image prise sur un écran Retina.
        let proprietes = [
            kCGImagePropertyDPIWidth: 72 * echelle, kCGImagePropertyDPIHeight: 72 * echelle,
        ] as CFDictionary
        guard let sortie = CGImageDestinationCreateWithData(donnees, UTType.png.identifier as CFString, 1, nil) else {
            throw Echec(errorDescription: "L'image n'a pas pu être préparée.")
        }
        CGImageDestinationAddImage(sortie, image, proprietes)
        guard CGImageDestinationFinalize(sortie) else {
            throw Echec(errorDescription: "L'image n'a pas pu être préparée.")
        }
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        // Écriture en une fois : le compteur ne voit jamais un fichier incomplet.
        let url = NomCapture.libre(dans: dossier)
        try (donnees as Data).write(to: url, options: .atomic)
        return url
    }
}
