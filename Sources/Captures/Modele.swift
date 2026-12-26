import AppKit
import CapturesCoeur
import Observation

/// État affiché par la capsule. Le dossier est suivi par événements, sans minuteur.
@MainActor
@Observable
final class Modele {
    private(set) var nombre = 0
    private(set) var vignettes: [Vignette] = []
    var plateauOuvert = false
    /// Augmente à chaque changement du dossier.
    private(set) var revision = 0
    /// Vrai quand la capsule n'est plus qu'une pastille.
    var reduite = false
    /// Vrai quand le bouton + développé se dessine dans son propre panneau, à la place du bouton.
    var boutonAgrandi = false
    var gabarit: Gabarit { Gabarit(nombre: nombre, reduite: reduite) }
    /// Entoure un changement de nombre : la capsule prépare sa fenêtre et l'anime.
    @ObservationIgnored var transition: @MainActor (@MainActor () -> Void) -> Void = { $0() }
    var coin: Coin {
        didSet { UserDefaults.standard.set(coin.rawValue, forKey: "coin") }
    }

    /// Dossier voulu par l'utilisateur, même si son disque est débranché.
    private(set) var choisi: URL
    /// Dossier utilisé en ce moment : celui choisi, ou celui d'attente.
    private(set) var dossier: URL
    var disqueAbsent: Bool { dossier == Self.attente }
    /// Vrai si un choix a déjà été enregistré.
    var dossierEnregistre: Bool { UserDefaults.standard.string(forKey: "dossier") != nil }
    private static let attente = Emplacement.attente(dans: .picturesDirectory)
    /// Appelé juste avant que l'app passe à un autre dossier.
    @ObservationIgnored var avantChangement: () -> Void = {}
    /// Appelé quand le disque des captures vient d'être débranché.
    @ObservationIgnored var disqueParti: () -> Void = {}
    /// Vrai pendant que les captures changent de dossier : l'app ne doit pas redémarrer.
    private(set) var enDeplacement = false
    @ObservationIgnored private var source: (any DispatchSourceFileSystemObject)?
    @ObservationIgnored private var lecture: Task<Void, Never>?

    init() {
        let reglages = UserDefaults.standard
        coin = reglages.string(forKey: "coin").flatMap(Coin.init) ?? .basDroite
        // Au départ : Images/Captures.
        let voulu = reglages.string(forKey: "dossier").map { URL(filePath: $0, directoryHint: .isDirectory) }
            ?? .picturesDirectory.appending(path: "Captures", directoryHint: .isDirectory)
        choisi = voulu
        dossier = voulu
        for nom in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: nom, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.actualiser() }
            }
        }
    }

    /// Choisit entre le dossier voulu et celui d'attente, selon que le disque est branché.
    /// De retour, le disque reçoit les captures qui l'attendaient.
    func actualiser() {
        guard !enDeplacement else { return }
        let branche = Emplacement.estBranche(choisi)
        let voulu = branche ? choisi : Self.attente
        if voulu != dossier {
            avantChangement()
            dossier = voulu
            if !branche { disqueParti() }
        }
        guard branche, FileManager.default.fileExists(atPath: Self.attente.path(percentEncoded: false)) else {
            return surveiller()
        }
        enDeplacement = true
        Task {
            let restees = await Self.rejoindre(choisi, depuis: Self.attente)
            if restees > 0 { Journal.ecrire("captures en attente : \(restees) non déplacées") }
            enDeplacement = false
            // Le disque a pu repartir pendant ce temps.
            if Emplacement.estBranche(choisi) { surveiller() } else { actualiser() }
        }
    }

    @concurrent
    private nonisolated static func rejoindre(_ dossier: URL, depuis attente: URL) async -> Int {
        Emplacement.rejoindre(dossier, depuis: attente)
    }

    /// Les prochaines captures vont dans ce dossier. Renvoie le nombre d'images qui n'ont pas pu être déplacées.
    func changer(dossier nouveau: URL, deplacer: Bool) async throws -> Int {
        guard !enDeplacement else { return 0 }
        try FileManager.default.createDirectory(at: nouveau, withIntermediateDirectories: true)
        guard FileManager.default.isWritableFile(atPath: nouveau.path(percentEncoded: false)) else {
            throw CocoaError(.fileWriteNoPermission)
        }
        let ancien = dossier
        avantChangement()
        choisi = nouveau
        dossier = nouveau
        UserDefaults.standard.set(nouveau.path(percentEncoded: false), forKey: "dossier")
        enDeplacement = true
        let restees = deplacer ? await Self.deplacer(de: ancien, vers: nouveau) : 0
        enDeplacement = false
        actualiser()
        return restees
    }

    @concurrent
    private nonisolated static func deplacer(de ancien: URL, vers nouveau: URL) async -> Int {
        Emplacement.deplacer(de: ancien, vers: nouveau)
    }

    func surveiller() {
        // Le compte est refait une seule fois, quand toutes les images sont arrivées.
        guard !enDeplacement else { return }
        source?.cancel()
        source = nil
        // Tant que le dossier n'existe pas, on attend sa création dans le dossier parent.
        var descripteur = open(dossier.path(percentEncoded: false), O_EVTONLY)
        if descripteur < 0 {
            descripteur = open(dossier.deletingLastPathComponent().path(percentEncoded: false), O_EVTONLY)
        }
        if descripteur >= 0 {
            let fichier = descripteur
            let nouvelle = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: fichier, eventMask: [.write, .delete, .rename], queue: .main
            )
            nouvelle.setEventHandler { [weak self] in
                MainActor.assumeIsolated { self?.surveiller() }
            }
            nouvelle.setCancelHandler { close(fichier) }
            nouvelle.resume()
            source = nouvelle
        }
        relire()
    }

    private func relire() {
        revision += 1
        lecture?.cancel()
        lecture = Task { [dossier] in
            let (inventaire, vignettes) = await Self.charger(dossier)
            guard !Task.isCancelled else { return }
            guard inventaire.nombre != nombre else { return self.vignettes = vignettes }
            transition {
                self.nombre = inventaire.nombre
                self.vignettes = vignettes
            }
        }
    }

    @concurrent
    private nonisolated static func charger(_ dossier: URL) async -> (Inventaire, [Vignette]) {
        let inventaire = Inventaire.lire(dossier)
        return (inventaire, inventaire.recentes.compactMap { Vignette($0, cote: 96) })
    }
}
